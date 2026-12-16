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
  static const _categoriesCacheKey = 'categories_cache_v1';
  static const _featuredCacheKey = 'featured_sections_cache_v1';
  static const _tabsCacheKey = 'tabs_cache_v1';

  static const _curatedTtl = Duration(hours: 24);
  static const _categoriesTtl = Duration(hours: 24);
  static const _featuredTtl = Duration(hours: 12);
  static const _tabsTtl = Duration(days: 7);
  static const _detailsTtl = Duration(minutes: 30);
  static const _searchTtl = Duration(minutes: 10);

  final AppGalleryClient _client;
  final SharedPreferences _prefs;
  final AppGalleryParser _parser = const AppGalleryParser();

  List<HomeTab>? _tabs;
  List<CategoryGroup>? _categories;
  List<AppCollection>? _featuredSections;
  final Map<String, _CacheEntry<List<MarketApp>>> _searchCache = {};
  final Map<String, _CacheEntry<AppDetails>> _detailsCache = {};
  final Map<String, Future<List<MarketApp>>> _searchInFlight = {};
  final Map<String, Future<AppDetails>> _detailsInFlight = {};

  Future<List<HomeTab>> _getTabs({bool force = false}) async {
    if (!force && _tabs != null) return _tabs!;
    if (!force) {
      final cached = _readTabsCache();
      if (cached != null) {
        _tabs = cached;
        return cached;
      }
    }
    final json = await _client.getTemplate();
    final tabs = _parser.parseTabs(json);
    _tabs = tabs;
    await _saveTabsCache(tabs);
    return tabs;
  }

  HomeTab? _findTab(
    List<HomeTab> tabs,
    List<String> englishNames,
    List<String> names,
  ) {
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
    if (!force && cached != null && cached.isFresh(_searchTtl)) {
      return cached.value;
    }
    final inFlight = _searchInFlight[key];
    if (!force && inFlight != null) return inFlight;
    final future = _fetchSearch(normalized, key, maxResults);
    _searchInFlight[key] = future;
    try {
      return await future;
    } finally {
      if (identical(_searchInFlight[key], future)) {
        _searchInFlight.remove(key);
      }
    }
  }

  Future<List<MarketApp>> _fetchSearch(
    String query,
    String key,
    int maxResults,
  ) async {
    final json = await _client.searchPage(query, maxResults: maxResults);
    final apps = _parser.parseAppList(json);
    _searchCache[key] = _CacheEntry(apps);
    return apps;
  }

  Future<List<AppCollection>> getFeaturedSections({bool force = false}) async {
    if (!force && _featuredSections != null) return _featuredSections!;
    if (!force) {
      final cached = _readFeaturedCache();
      if (cached != null) {
        _featuredSections = cached;
        return cached;
      }
    }
    final tabs = await _getTabs();
    final tab =
        _findTab(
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
    final sections = _parser.parseHomeSections(json);
    _featuredSections = sections;
    await _saveFeaturedCache(sections);
    return sections;
  }

  Future<List<CategoryGroup>> getCategories({bool force = false}) async {
    if (!force && _categories != null) return _categories!;
    if (!force) {
      final cached = _readCategoriesCache();
      if (cached != null) {
        _categories = cached;
        return cached;
      }
    }
    final tabs = await _getTabs(force: force);
    final tab =
        _findTab(tabs, const ['categories'], const ['категор']) ??
        (tabs.length > 1 ? tabs[1] : null);
    if (tab == null) return const [];
    final json = await _client.getTabDetail(
      uri: tab.id,
      page: 1,
      maxResults: 25,
    );
    final groups = _parser.parseCategories(json);
    _categories = groups;
    await _saveCategoriesCache(groups);
    return groups;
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
    if (!force && cached != null && cached.isFresh(_detailsTtl)) {
      return cached.value;
    }
    final inFlight = _detailsInFlight[appId];
    if (!force && inFlight != null) return inFlight;
    final future = _fetchDetails(appId);
    _detailsInFlight[appId] = future;
    try {
      return await future;
    } finally {
      if (identical(_detailsInFlight[appId], future)) {
        _detailsInFlight.remove(appId);
      }
    }
  }

  Future<AppDetails> _fetchDetails(String appId) async {
    final json = await _client.appDetailsPage(appId);
    final details = _parser.parseAppDetails(json, appId);
    _detailsCache[appId] = _CacheEntry(details);
    return details;
  }

  Future<List<MarketApp>> loadCurated({bool force = false}) async {
    final cached = _readCuratedCache();
    if (!force &&
        cached != null &&
        DateTime.now().difference(cached.$1) < _curatedTtl) {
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

    await Future.wait(List.generate(2, (_) => worker()));
    return results.whereType<MarketApp>().toList();
  }

  Map<String, dynamic>? _readMapWithTime(String key) {
    final raw = _prefs.getString(key);
    if (raw == null) return null;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map) return Map<String, dynamic>.from(decoded);
    } catch (_) {
      return null;
    }
    return null;
  }

  DateTime _timeFrom(Map<String, dynamic> map) =>
      DateTime.fromMillisecondsSinceEpoch((map['time'] as num?)?.toInt() ?? 0);

  Future<void> _saveJson(String key, Map<String, dynamic> value) async {
    await _prefs.setString(key, jsonEncode(value));
  }

  List<HomeTab>? _readTabsCache() {
    final map = _readMapWithTime(_tabsCacheKey);
    if (map == null) return null;
    if (DateTime.now().difference(_timeFrom(map)) >= _tabsTtl) return null;
    final list = map['tabs'];
    if (list is! List) return null;
    try {
      return [
        for (final raw in list)
          if (raw is Map)
            HomeTab(
              id: raw['id'].toString(),
              name: raw['name'].toString(),
              englishName: raw['englishName']?.toString() ?? '',
              type: raw['type']?.toString() ?? '',
            ),
      ];
    } catch (_) {
      return null;
    }
  }

  Future<void> _saveTabsCache(List<HomeTab> tabs) {
    return _saveJson(_tabsCacheKey, {
      'time': DateTime.now().millisecondsSinceEpoch,
      'tabs': [
        for (final tab in tabs)
          {
            'id': tab.id,
            'name': tab.name,
            'englishName': tab.englishName,
            'type': tab.type,
          },
      ],
    });
  }

  List<AppCollection>? _readFeaturedCache() {
    final map = _readMapWithTime(_featuredCacheKey);
    if (map == null) return null;
    if (DateTime.now().difference(_timeFrom(map)) >= _featuredTtl) return null;
    final rawSections = map['sections'];
    if (rawSections is! List) return null;
    try {
      final sections = <AppCollection>[];
      for (final rawSection in rawSections) {
        if (rawSection is! Map) continue;
        final rawApps = rawSection['apps'];
        if (rawApps is! List) continue;
        final apps = <MarketApp>[];
        for (final rawApp in rawApps) {
          if (rawApp is Map) {
            try {
              final app = MarketApp.fromJson(Map<String, dynamic>.from(rawApp));
              if (app.packageName.isNotEmpty) apps.add(app);
            } on FormatException {
              continue;
            }
          }
        }
        if (apps.isEmpty) continue;
        sections.add(
          AppCollection(
            title: rawSection['title']?.toString() ?? 'Рекомендуем',
            apps: apps,
            hasMore: rawSection['hasMore'] == true,
          ),
        );
      }
      return sections.isEmpty ? null : sections;
    } on FormatException {
      return null;
    }
  }

  Future<void> _saveFeaturedCache(List<AppCollection> sections) {
    return _saveJson(_featuredCacheKey, {
      'time': DateTime.now().millisecondsSinceEpoch,
      'sections': [
        for (final section in sections)
          {
            'title': section.title,
            'hasMore': section.hasMore,
            'apps': section.apps.map((app) => app.toJson()).toList(),
          },
      ],
    });
  }

  List<CategoryGroup>? _readCategoriesCache() {
    final map = _readMapWithTime(_categoriesCacheKey);
    if (map == null) return null;
    if (DateTime.now().difference(_timeFrom(map)) >= _categoriesTtl) {
      return null;
    }
    final rawGroups = map['groups'];
    if (rawGroups is! List) return null;
    try {
      return [
        for (final rawGroup in rawGroups)
          if (rawGroup is Map)
            CategoryGroup(
              title: rawGroup['title']?.toString() ?? 'Категории',
              categories: [
                for (final rawItem in (rawGroup['items'] as List? ?? const []))
                  if (rawItem is Map)
                    CategoryItem(
                      id: rawItem['id'].toString(),
                      name: rawItem['name'].toString(),
                    ),
              ],
            ),
      ];
    } catch (_) {
      return null;
    }
  }

  Future<void> _saveCategoriesCache(List<CategoryGroup> groups) {
    return _saveJson(_categoriesCacheKey, {
      'time': DateTime.now().millisecondsSinceEpoch,
      'groups': [
        for (final group in groups)
          {
            'title': group.title,
            'items': [
              for (final item in group.categories)
                {'id': item.id, 'name': item.name},
            ],
          },
      ],
    });
  }

  (DateTime, List<MarketApp>)? _readCuratedCache() {
    final map = _readMapWithTime(_curatedCacheKey);
    if (map == null) return null;
    final list = map['apps'];
    if (list is! List) return null;
    final apps = <MarketApp>[];
    for (final item in list) {
      if (item is Map) {
        try {
          final app = MarketApp.fromJson(Map<String, dynamic>.from(item));
          if (app.packageName.isNotEmpty) apps.add(app);
        } on FormatException {
          continue;
        }
      }
    }
    if (apps.isEmpty) return null;
    return (_timeFrom(map), apps);
  }

  Future<void> _saveCuratedCache(List<MarketApp> apps) {
    return _saveJson(_curatedCacheKey, {
      'time': DateTime.now().millisecondsSinceEpoch,
      'apps': apps.map((app) => app.toJson()).toList(),
    });
  }

  Future<void> clearCache() async {
    await _prefs.remove(_curatedCacheKey);
    await _prefs.remove(_categoriesCacheKey);
    await _prefs.remove(_featuredCacheKey);
    await _prefs.remove(_tabsCacheKey);
    _searchCache.clear();
    _detailsCache.clear();
    _categories = null;
    _featuredSections = null;
    _tabs = null;
  }
}
