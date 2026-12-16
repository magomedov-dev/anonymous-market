import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:http/http.dart' as http;
import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../data/api/appgallery_client.dart';
import '../data/api/appgallery_parser.dart';
import '../data/models/app_collection.dart';
import '../data/models/app_details.dart';
import '../data/models/installed_app.dart';
import '../data/models/market_app.dart';
import '../data/repositories/catalog_repository.dart';
import '../data/services/install_service.dart';

class AppUpdate {
  const AppUpdate({required this.installed, required this.latest});

  final InstalledApp installed;
  final MarketApp latest;
}

class _DownloadCanceled implements Exception {
  const _DownloadCanceled();
}

class AppController extends ChangeNotifier {
  AppController();

  static const _themeKey = 'theme_mode_v1';
  static const _dynamicColorKey = 'dynamic_color_v1';
  static const _historyKey = 'search_history_v1';
  static const _appMapKey = 'app_id_map_v1';
  static const _latestCacheKey = 'latest_cache_v1';

  final InstallService _installService = InstallService();
  final http.Client _downloadClient = http.Client();
  final Map<String, DownloadTask> downloads = {};
  final Map<String, bool> _cancelFlags = {};
  final ValueNotifier<int> downloadRevision = ValueNotifier<int>(0);
  final Map<String, Future<Uint8List?>> _iconFutures = {};

  SharedPreferences? _prefs;
  CatalogRepository? _catalog;
  bool ready = false;

  ThemeMode themeMode = ThemeMode.system;
  bool dynamicColor = true;
  List<String> searchHistory = const [];

  bool homeLoading = false;
  String? homeError;
  List<MarketApp> curatedApps = const [];
  List<AppCollection> homeSections = const [];

  bool categoriesLoading = false;
  String? categoriesError;
  List<CategoryGroup> categoryGroups = const [];

  Map<String, InstalledApp> _installedByPackage = {};
  Map<String, String> _appIdByPackage = {};
  final Map<String, MarketApp> _latestByPackage = {};
  bool _mappingDirty = false;
  Timer? _mappingTimer;
  final List<Timer> _refreshTimers = [];

  bool updatesChecking = false;
  int updatesChecked = 0;
  int updatesTotal = 0;

  String? message;
  int messageSeq = 0;

  CatalogRepository get catalog => _catalog!;

  Future<void> init() async {
    final prefs = await SharedPreferences.getInstance();
    _prefs = prefs;
    _catalog = CatalogRepository(AppGalleryClient(), prefs);
    _loadSettings();
    await _loadMapping(prefs);
    _loadLatestCache(prefs);
    await refreshInstalled();
    ready = true;
    notifyListeners();
    unawaited(loadHome());
  }

  void _loadSettings() {
    final prefs = _prefs!;
    final theme = prefs.getString(_themeKey);
    themeMode = switch (theme) {
      'light' => ThemeMode.light,
      'dark' => ThemeMode.dark,
      _ => ThemeMode.system,
    };
    dynamicColor = prefs.getBool(_dynamicColorKey) ?? true;
    searchHistory = prefs.getStringList(_historyKey) ?? const [];
  }

  Future<void> _loadMapping(SharedPreferences prefs) async {
    final raw = prefs.getString(_appMapKey);
    if (raw != null) {
      try {
        final decoded = jsonDecode(raw);
        if (decoded is Map) {
          _appIdByPackage = decoded.map(
            (key, value) => MapEntry(key.toString(), value.toString()),
          );
        }
      } catch (_) {
        _appIdByPackage = {};
      }
    }
  }

  void _loadLatestCache(SharedPreferences prefs) {
    final raw = prefs.getString(_latestCacheKey);
    if (raw == null) return;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map) return;
      for (final entry in decoded.entries) {
        if (entry.value is! Map) continue;
        try {
          final app = MarketApp.fromJson(
            Map<String, dynamic>.from(entry.value as Map),
          );
          if (app.packageName.isNotEmpty) {
            _latestByPackage[app.packageName] = app;
            _appIdByPackage[app.packageName] = app.appId;
          }
        } on FormatException {
          continue;
        }
      }
    } catch (_) {
      // Повреждённый кэш просто игнорируем.
    }
  }

  Future<void> setThemeMode(ThemeMode mode) async {
    if (themeMode == mode) return;
    themeMode = mode;
    notifyListeners();
    await _prefs?.setString(_themeKey, switch (mode) {
      ThemeMode.light => 'light',
      ThemeMode.dark => 'dark',
      ThemeMode.system => 'system',
    });
  }

  Future<void> setDynamicColor(bool enabled) async {
    if (dynamicColor == enabled) return;
    dynamicColor = enabled;
    notifyListeners();
    await _prefs?.setBool(_dynamicColorKey, enabled);
  }

  void notifyUser(String text) => _emitMessage(text);

  void _emitMessage(String text) {
    message = text;
    messageSeq++;
    notifyListeners();
  }

  Future<void> addSearchHistory(String query) async {
    final normalized = query.trim();
    if (normalized.isEmpty) return;
    final next = [
      normalized,
      ...searchHistory.where(
        (item) => item.toLowerCase() != normalized.toLowerCase(),
      ),
    ].take(12).toList();
    final changed =
        next.length != searchHistory.length ||
        (next.isNotEmpty &&
            searchHistory.isNotEmpty &&
            next.first != searchHistory.first);
    searchHistory = next;
    if (changed) notifyListeners();
    await _prefs?.setStringList(_historyKey, searchHistory);
  }

  Future<void> clearSearchHistory() async {
    searchHistory = const [];
    notifyListeners();
    await _prefs?.remove(_historyKey);
  }

  void _rememberLatest(Iterable<MarketApp> apps) {
    for (final app in apps) {
      if (app.packageName.isEmpty) continue;
      final existing = _latestByPackage[app.packageName];
      if (existing == null ||
          existing.appId != app.appId ||
          existing.versionName != app.versionName ||
          existing.versionCode != app.versionCode) {
        _latestByPackage[app.packageName] = app;
        _mappingDirty = true;
      }
      if (_appIdByPackage[app.packageName] != app.appId) {
        _appIdByPackage[app.packageName] = app.appId;
        _mappingDirty = true;
      }
    }
    if (_mappingDirty) _scheduleMappingSave();
  }

  void _scheduleMappingSave() {
    final prefs = _prefs;
    if (prefs == null) return;
    _mappingTimer?.cancel();
    _mappingTimer = Timer(const Duration(milliseconds: 300), () {
      if (!_mappingDirty) return;
      _mappingDirty = false;
      unawaited(prefs.setString(_appMapKey, jsonEncode(_appIdByPackage)));
      unawaited(
        prefs.setString(
          _latestCacheKey,
          jsonEncode({
            for (final entry in _latestByPackage.entries)
              entry.key: entry.value.toJson(),
          }),
        ),
      );
    });
  }

  Future<void> loadHome({bool force = false}) async {
    if (homeLoading) return;
    homeLoading = true;
    homeError = null;
    notifyListeners();
    Object? firstError;
    await Future.wait([
      () async {
        try {
          final apps = await _catalog!.loadCurated(force: force);
          curatedApps = apps;
          _rememberLatest(apps);
        } catch (error) {
          firstError ??= error;
        }
      }(),
      () async {
        try {
          final sections = await _catalog!.getFeaturedSections();
          homeSections = sections;
          for (final section in sections) {
            _rememberLatest(section.apps);
          }
        } catch (error) {
          firstError ??= error;
        }
      }(),
    ]);
    if (curatedApps.isEmpty && homeSections.isEmpty && firstError != null) {
      homeError = firstError is AppGalleryException
          ? firstError.toString()
          : 'Не удалось загрузить каталог. Проверьте подключение к интернету.';
    }
    homeLoading = false;
    notifyListeners();
  }

  Future<void> loadCategories({bool force = false}) async {
    if (categoriesLoading) return;
    if (!force && categoryGroups.isNotEmpty) return;
    categoriesLoading = true;
    categoriesError = null;
    notifyListeners();
    try {
      categoryGroups = await _catalog!.getCategories(force: force);
      if (categoryGroups.isEmpty) {
        categoriesError = 'Категории временно недоступны';
      }
    } catch (error) {
      categoriesError = error is AppGalleryException
          ? error.message
          : 'Не удалось загрузить категории';
    }
    categoriesLoading = false;
    notifyListeners();
  }

  Future<List<MarketApp>> searchApps(String query, {bool force = false}) async {
    final apps = await _catalog!.searchApps(query, force: force);
    _rememberLatest(apps);
    await addSearchHistory(query);
    notifyListeners();
    return apps;
  }

  Future<AppCollection> loadCategoryPage(
    String tabId, {
    int page = 1,
    String? title,
  }) async {
    final collection = await _catalog!.getCategoryPage(
      tabId,
      page: page,
      title: title,
    );
    _rememberLatest(collection.apps);
    notifyListeners();
    return collection;
  }

  Future<AppDetails> fetchAppDetails(String appId, {bool force = false}) async {
    final details = await _catalog!.getAppDetails(appId, force: force);
    _rememberLatest([details.app]);
    notifyListeners();
    return details;
  }

  Future<void> refreshInstalled() async {
    try {
      final list = await _installService.getInstalledApps();
      _installedByPackage = {
        for (final app in list)
          if (app.packageName.isNotEmpty) app.packageName: app,
      };
      notifyListeners();
    } catch (_) {
      // Нативные вызовы недоступны (например, в тестах) — оставляем прежний список.
    }
  }

  Future<Uint8List?> appIconFuture(String packageName) {
    final existing = _iconFutures[packageName];
    if (existing != null) return existing;
    final future = _loadAppIcon(packageName);
    _iconFutures[packageName] = future;
    return future;
  }

  Future<Uint8List?> _loadAppIcon(String packageName) async {
    try {
      return await _installService.getAppIcon(packageName);
    } catch (_) {
      return null;
    }
  }

  List<InstalledApp> get installedApps {
    final apps = _installedByPackage.values
        .where((app) => !app.isSystem)
        .toList();
    apps.sort((a, b) => a.label.toLowerCase().compareTo(b.label.toLowerCase()));
    return apps;
  }

  InstalledApp? installedForPackage(String packageName) =>
      _installedByPackage[packageName];

  MarketApp? latestForPackage(String packageName) =>
      _latestByPackage[packageName];

  bool isNewerVersion(InstalledApp installed, MarketApp latest) {
    final latestCode = latest.versionCode;
    if (latestCode != null && latestCode > 0 && installed.versionCode > 0) {
      return latestCode > installed.versionCode;
    }
    final latestName = latest.versionName;
    if (latestName == null || latestName.isEmpty) return false;
    if (installed.versionName.isEmpty) return false;
    return latestName != installed.versionName;
  }

  bool hasUpdateFor(MarketApp app) {
    final installed = _installedByPackage[app.packageName];
    if (installed == null) return false;
    return isNewerVersion(installed, app);
  }

  List<AppUpdate> get availableUpdates {
    final updates = <AppUpdate>[];
    for (final installed in installedApps) {
      final latest = _latestByPackage[installed.packageName];
      if (latest != null && isNewerVersion(installed, latest)) {
        updates.add(AppUpdate(installed: installed, latest: latest));
      }
    }
    return updates;
  }

  Future<MarketApp?> resolveAppForInstalled(
    InstalledApp installed, {
    bool useSearchFallback = true,
    bool refresh = false,
  }) async {
    final cached = _latestByPackage[installed.packageName];
    if (!refresh && cached != null) return cached;
    final mappedId = _appIdByPackage[installed.packageName];
    try {
      if (mappedId != null && mappedId.isNotEmpty) {
        final details = await _catalog!.getAppDetails(mappedId);
        _rememberLatest([details.app]);
        return details.app;
      }
    } catch (_) {
      if (cached != null) return cached;
    }
    if (!useSearchFallback) return cached;
    try {
      final results = await _catalog!.searchApps(installed.label);
      for (final app in results) {
        if (app.packageName == installed.packageName) {
          _rememberLatest([app]);
          return app;
        }
      }
    } catch (_) {
      return cached;
    }
    return cached;
  }

  Future<void> checkUpdates() async {
    if (updatesChecking) return;
    final catalogApps = installedApps.where((installed) {
      final mapped = _appIdByPackage[installed.packageName];
      return _latestByPackage.containsKey(installed.packageName) ||
          (mapped != null && mapped.isNotEmpty);
    }).toList();
    if (catalogApps.isEmpty) {
      _emitMessage('Нет установленных приложений из каталога');
      return;
    }
    updatesChecking = true;
    updatesTotal = catalogApps.length;
    updatesChecked = 0;
    notifyListeners();
    var index = 0;
    var lastProgressNotify = DateTime.now();
    Future<void> worker() async {
      while (true) {
        final current = index++;
        if (current >= catalogApps.length) return;
        final installed = catalogApps[current];
        try {
          await resolveAppForInstalled(installed, refresh: true);
        } catch (_) {
          // Пропускаем приложение, если каталог не ответил.
        }
        updatesChecked++;
        final now = DateTime.now();
        if (now.difference(lastProgressNotify) >
            const Duration(milliseconds: 250)) {
          lastProgressNotify = now;
          notifyListeners();
        }
      }
    }

    await Future.wait(List.generate(6, (_) => worker()));
    updatesChecking = false;
    updatesChecked = catalogApps.length;
    notifyListeners();
    final count = availableUpdates.length;
    _emitMessage(
      count == 0 ? 'Обновлений не найдено' : 'Доступно обновлений: $count',
    );
  }

  Future<void> startInstall(MarketApp app) async {
    final existing = downloads[app.appId];
    if (existing != null) {
      if (existing.isActive) return;
      if (existing.status == DownloadStatus.completed &&
          existing.filePath != null &&
          existing.versionName == app.versionName &&
          File(existing.filePath!).existsSync()) {
        await installDownloaded(app.appId);
        return;
      }
    }
    _rememberLatest([app]);
    final task = DownloadTask(
      appId: app.appId,
      packageName: app.packageName,
      appName: app.name,
      url: app.downloadUrl,
      status: DownloadStatus.queued,
      versionName: app.versionName,
      sha256: app.sha256,
      expectedSize: app.sizeBytes,
    );
    downloads[app.appId] = task;
    _cancelFlags[app.appId] = false;
    _notifyDownloads();
    unawaited(_runDownload(task, autoInstall: true));
  }

  void _notifyDownloads() {
    downloadRevision.value++;
  }

  void cancelDownload(String appId) {
    final task = downloads[appId];
    if (task == null) return;
    if (task.status == DownloadStatus.queued) {
      task.status = DownloadStatus.canceled;
      _notifyDownloads();
      return;
    }
    _cancelFlags[appId] = true;
  }

  Future<void> installDownloaded(String appId) async {
    final task = downloads[appId];
    final path = task?.filePath;
    if (task == null || path == null || !File(path).existsSync()) {
      if (task != null) {
        task.status = DownloadStatus.failed;
        task.error = 'Файл не найден';
        _notifyDownloads();
      }
      return;
    }
    try {
      final result = await _installService.installApk(path);
      switch (result) {
        case 'permission_required':
          _emitMessage(
            'Разрешите установку неизвестных приложений для Anonymous Market',
          );
        case 'started':
          final installed = _installedByPackage[task.packageName];
          _emitMessage(
            installed != null
                ? 'Подтвердите обновление «${task.appName}»'
                : 'Подтвердите установку «${task.appName}»',
          );
          _scheduleInstalledRefresh();
        case 'missing_file':
          task.status = DownloadStatus.failed;
          task.error = 'Файл не найден';
          _notifyDownloads();
        default:
          _emitMessage('Не удалось запустить установку');
      }
    } catch (_) {
      _emitMessage('Не удалось запустить установку');
    }
  }

  void _scheduleInstalledRefresh() {
    for (final delay in const [2, 6, 12]) {
      final timer = Timer(Duration(seconds: delay), () {
        unawaited(refreshInstalled());
      });
      _refreshTimers.add(timer);
    }
  }

  Future<void> openApp(String packageName) async {
    try {
      final opened = await _installService.openApp(packageName);
      if (!opened) _emitMessage('Не удалось открыть приложение');
    } catch (_) {
      _emitMessage('Не удалось открыть приложение');
    }
  }

  Future<void> uninstallApp(String packageName) async {
    try {
      await _installService.uninstallApp(packageName);
      _emitMessage('Подтвердите удаление приложения');
      _scheduleInstalledRefresh();
    } catch (_) {
      _emitMessage('Не удалось запустить удаление');
    }
  }

  Future<void> openInstallSettings() async {
    try {
      await _installService.openInstallSettings();
    } catch (_) {
      // Настройки откроются через системный диалог при установке.
    }
  }

  Future<Directory> _downloadsDirectory() async {
    final base = await getApplicationSupportDirectory();
    final dir = Directory('${base.path}/apks');
    if (!await dir.exists()) {
      await dir.create(recursive: true);
    }
    return dir;
  }

  Future<void> _runDownload(
    DownloadTask task, {
    required bool autoInstall,
  }) async {
    File? partFile;
    File? targetFile;
    IOSink? sink;
    try {
      task.status = DownloadStatus.downloading;
      task.error = null;
      task.progress = 0;
      task.receivedBytes = 0;
      _notifyDownloads();

      final dir = await _downloadsDirectory();
      final safeVersion = (task.versionName ?? 'latest').replaceAll(
        RegExp(r'[^A-Za-z0-9._-]'),
        '_',
      );
      targetFile = File('${dir.path}/${task.packageName}_$safeVersion.apk');
      partFile = File('${targetFile.path}.part');
      if (await partFile.exists()) await partFile.delete();

      final request = http.Request('GET', Uri.parse(task.url));
      request.headers['User-Agent'] = AppGalleryClient.userAgent;
      final response = await _downloadClient
          .send(request)
          .timeout(const Duration(seconds: 40));
      if (response.statusCode != 200 && response.statusCode != 206) {
        await response.stream.drain<void>();
        throw AppGalleryException(
          'Сервер загрузки вернул код ${response.statusCode}',
        );
      }
      final total =
          (response.contentLength != null && response.contentLength! > 0)
          ? response.contentLength!
          : task.expectedSize;
      task.totalBytes = total;
      sink = partFile.openWrite();
      var received = 0;
      var lastNotify = DateTime.fromMillisecondsSinceEpoch(0);
      await for (final chunk in response.stream) {
        if (_cancelFlags[task.appId] == true) {
          throw const _DownloadCanceled();
        }
        sink.add(chunk);
        received += chunk.length;
        task.receivedBytes = received;
        if (total != null && total > 0) {
          task.progress = (received / total).clamp(0.0, 1.0);
        }
        final now = DateTime.now();
        if (now.difference(lastNotify) > const Duration(milliseconds: 200)) {
          lastNotify = now;
          _notifyDownloads();
        }
      }
      await sink.flush();
      await sink.close();
      sink = null;
      if (_cancelFlags[task.appId] == true) {
        throw const _DownloadCanceled();
      }
      if (await targetFile.exists()) await targetFile.delete();
      await partFile.rename(targetFile.path);
      partFile = null;
      task.filePath = targetFile.path;
      task.progress = 1;

      final expectedHash = task.sha256;
      if (expectedHash != null && expectedHash.isNotEmpty) {
        task.status = DownloadStatus.verifying;
        _notifyDownloads();
        final actualHash = await _fileSha256(targetFile.path);
        if (actualHash.toLowerCase() != expectedHash.toLowerCase()) {
          await targetFile.delete();
          task.filePath = null;
          throw const AppGalleryException(
            'Скачанный файл не прошёл проверку целостности',
          );
        }
      }

      task.status = DownloadStatus.completed;
      task.receivedBytes = await targetFile.length();
      task.progress = 1;
      _notifyDownloads();
      if (autoInstall) {
        await installDownloaded(task.appId);
      }
    } on _DownloadCanceled {
      task.status = DownloadStatus.canceled;
      task.error = null;
      _notifyDownloads();
    } catch (error) {
      task.status = DownloadStatus.failed;
      task.error = error is AppGalleryException
          ? error.message
          : 'Не удалось скачать файл';
      _notifyDownloads();
      _emitMessage('Ошибка загрузки «${task.appName}»: ${task.error}');
      try {
        if (partFile != null && await partFile.exists()) {
          await partFile.delete();
        }
      } catch (_) {}
      try {
        if (targetFile != null && await targetFile.exists()) {
          await targetFile.delete();
        }
      } catch (_) {}
    } finally {
      try {
        await sink?.close();
      } catch (_) {}
      _cancelFlags.remove(task.appId);
    }
  }

  Future<int> clearDownloadedFiles() async {
    var removed = 0;
    try {
      final dir = await _downloadsDirectory();
      if (await dir.exists()) {
        await for (final entity in dir.list()) {
          if (entity is File) {
            await entity.delete();
            removed++;
          }
        }
      }
    } catch (_) {}
    downloads.removeWhere((_, task) => !task.isActive);
    _notifyDownloads();
    notifyListeners();
    return removed;
  }

  Future<void> clearCatalogCache() async {
    await _catalog?.clearCache();
    _emitMessage('Кэш каталога очищен');
  }

  @override
  void dispose() {
    _mappingTimer?.cancel();
    for (final timer in _refreshTimers) {
      timer.cancel();
    }
    _downloadClient.close();
    downloadRevision.dispose();
    super.dispose();
  }
}

Future<String> _fileSha256(String path) {
  return Isolate.run(() async {
    final digest = await sha256.bind(File(path).openRead()).first;
    return digest.toString();
  });
}
