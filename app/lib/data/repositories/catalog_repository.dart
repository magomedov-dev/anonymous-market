import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../api/appgallery_client.dart';
import '../api/appgallery_parser.dart';
import '../models/app_collection.dart';
import '../models/app_details.dart';
import '../models/market_app.dart';

class _CacheEntry<T> {
  _CacheEntry(this.value) : time = DateTime.now();

  final T value;
  final DateTime time;

  bool isFresh(Duration ttl) => DateTime.now().difference(time) < ttl;
}

class CatalogRepository {
  CatalogRepository(this._client, this._prefs);

  static const _curatedCacheKey = 'curated_catalog_v1';
  static const _curatedTtl = Duration(hours: 6);

  final AppGalleryClient _client;
  final SharedPreferences _prefs;
  final AppGalleryParser _parser = const AppGalleryParser();

  List<HomeTab>? _tabs;
  List<CategoryGroup>? _categories;
  final Map<String, _CacheEntry<List<MarketApp>>> _searchCache = {};
  final Map<String, _CacheEntry<AppDetails>> _detailsCache = {};

  Future<List<HomeTab>> _getTabs({bool force = false}) async {
    if (!force && _tabs != null) return _tabs!;
    final json = await _client.getTemplate();
    _tabs = _parser.parseTabs(json);
    return _tabs!;
  }

  HomeTab? _findTab(List<HomeTab> tabs, List<String> englishNames, List<String> names) {
    for (final tab in tabs) {
      final english = tab.englishName.toLowerCase();
      if (englishNames.any((name) => english == name.toLowerCase())) return tab;
    }
    for (final tab in tabs) {
      final name = tab.name.toLowerCase();
      if (names.any((candidate) => name.contains(candidate.toLowerCase()))) {
        return tab;
      }
    }
    return null;
  }

  Future<List<MarketApp>> searchApps(
    String query, {
    bool force = false,
    int maxResults = 25,
  }) async {
    final normalized = query.trim();
    if (normalized.isEmpty) return const [];
    final key = normalized.toLowerCase();
    final cached = _searchCache[key];
    if (!force && cached != null && cached.isFresh(const Duration(minutes: 10))) {
      return cached.value;
    }
    final json = await _client.searchPage(normalized, maxResults: maxResults);
    final apps = _parser.parseAppList(json);
    _searchCache[key] = _CacheEntry(apps);
    return apps;
  }

  Future<List<AppCollection>> getFeaturedSections() async {
    final tabs = await _getTabs();
    final tab = _findTab(
          tabs,
          const ['featured', 'firstpagefora'],
          const ['избранное', 'рекомендуем', 'featured'],
        ) ??
        (tabs.isEmpty ? null : tabs.first);
    if (tab == null) return const [];
    final json = await _client.getTabDetail(
      uri: tab.id,
      page: 1,
      maxResults: 25,
    );
    return _parser.parseHomeSections(json);
  }

  Future<List<CategoryGroup>> getCategories({bool force = false}) async {
    if (!force && _categories != null) return _categories!;
    final tabs = await _getTabs(force: force);
    final tab = _findTab(
          tabs,
          const ['categories'],
          const ['категор'],
        ) ??
        (tabs.length > 1 ? tabs[1] : null);
    if (tab == null) return const [];
    final json = await _client.getTabDetail(
      uri: tab.id,
      page: 1,
      maxResults: 25,
    );
    _categories = _parser.parseCategories(json);
    return _categories!;
  }

  Future<AppCollection> getCategoryPage(
    String tabId, {
    int page = 1,
    String? title,
  }) async {
    final json = await _client.getTabDetail(
      uri: tabId,
      page: page,
      maxResults: 25,
    );
    return _parser.parseTabPage(json, fallbackTitle: title);
  }

  Future<AppDetails> getAppDetails(String appId, {bool force = false}) async {
    final cached = _detailsCache[appId];
    if (!force && cached != null && cached.isFresh(const Duration(minutes: 15))) {
      return cached.value;
    }
    final json = await _client.appDetailsPage(appId);
    final details = _parser.parseAppDetails(json, appId);
    _detailsCache[appId] = _CacheEntry(details);
    return details;
  }

  Future<List<MarketApp>> loadCurated({bool force = false}) async {
    final cached = _readCuratedCache();
    if (!force && cached != null && DateTime.now().difference(cached.$1) < _curatedTtl) {
      return cached.$2;
    }
    try {
      final fetched = await _fetchCurated();
      if (fetched.isNotEmpty) {
        await _saveCuratedCache(fetched);
        return fetched;
      }
    } catch (_) {
      if (cached != null) return cached.$2;
      rethrow;
    }
    return cached?.$2 ?? const [];
  }

  Future<List<MarketApp>> _fetchCurated() async {
    final results = List<MarketApp?>.filled(curatedRussianApps.length, null);
    var index = 0;
    Future<void> worker() async {
      while (true) {
        final current = index++;
        if (current >= curatedRussianApps.length) return;
        final item = curatedRussianApps[current];
        try {
          final apps = await searchApps(item.query);
          for (final app in apps) {
            if (app.packageName == item.packageName) {
              results[current] = app;
              break;
            }
          }
        } catch (_) {
          // Пропускаем недоступное приложение и продолжаем подборку.
        }
      }
    }

    await Future.wait(List.generate(4, (_) => worker()));
    return results.whereType<MarketApp>().toList();
  }

  (DateTime, List<MarketApp>)? _readCuratedCache() {
    final raw = _prefs.getString(_curatedCacheKey);
    if (raw == null) return null;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map) return null;
      final map = Map<String, dynamic>.from(decoded);
      final time = DateTime.fromMillisecondsSinceEpoch(
        (map['time'] as num?)?.toInt() ?? 0,
      );
      final list = map['apps'];
      if (list is! List) return null;
      final apps = <MarketApp>[];
      for (final item in list) {
        if (item is Map) {
          try {
            apps.add(MarketApp.fromJson(Map<String, dynamic>.from(item)));
          } on FormatException {
            continue;
          }
        }
      }
      return (time, apps);
    } catch (_) {
      return null;
    }
  }

  Future<void> _saveCuratedCache(List<MarketApp> apps) async {
    await _prefs.setString(
      _curatedCacheKey,
      jsonEncode({
        'time': DateTime.now().millisecondsSinceEpoch,
        'apps': apps.map((app) => app.toJson()).toList(),
      }),
    );
  }

  Future<void> clearCache() async {
    await _prefs.remove(_curatedCacheKey);
    _searchCache.clear();
    _detailsCache.clear();
    _categories = null;
    _tabs = null;
  }
}
