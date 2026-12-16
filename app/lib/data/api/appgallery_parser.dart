import '../models/app_collection.dart';
import '../models/app_details.dart';
import '../models/market_app.dart';
import 'parse_utils.dart';

class AppGalleryException implements Exception {
  const AppGalleryException(this.message);

  final String message;

  @override
  String toString() => message;
}

class AppGalleryParser {
  const AppGalleryParser();

  static bool _looksLikeApp(Map<String, dynamic> item) {
    return parseStringValue(item['package']) != null &&
        parseStringValue(item['name']) != null &&
        (parseStringValue(item['detailId']) != null ||
            parseStringValue(item['appid']) != null);
  }

  static void _collectApps(
    dynamic node,
    List<MarketApp> out,
    Set<String> seen,
  ) {
    if (node is List) {
      for (final item in node) {
        _collectApps(item, out, seen);
      }
      return;
    }
    if (node is! Map) return;
    final map = Map<String, dynamic>.from(node);
    if (_looksLikeApp(map)) {
      try {
        final app = MarketApp.fromJson(map);
        if (app.packageName.isNotEmpty && seen.add(app.appId)) {
          out.add(app);
        }
      } on FormatException {
        // Пропускаем элементы без корректного appId.
      }
    }
    for (final key in const ['dataList', 'list', 'apps', 'appList', 'items']) {
      final value = map[key];
      if (value is List) {
        _collectApps(value, out, seen);
      }
    }
  }

  List<MarketApp> parseAppList(Map<String, dynamic> json) {
    final apps = <MarketApp>[];
    final seen = <String>{};
    _collectApps(json['layoutData'], apps, seen);
    return apps;
  }

  List<AppCollection> parseHomeSections(Map<String, dynamic> json) {
    final sections = <AppCollection>[];
    final layouts = json['layoutData'];
    if (layouts is! List) return sections;
    for (final rawLayout in layouts) {
      if (rawLayout is! Map) continue;
      final layout = Map<String, dynamic>.from(rawLayout);
      final apps = <MarketApp>[];
      final seen = <String>{};
      _collectApps(layout['dataList'], apps, seen);
      if (apps.isEmpty) continue;
      final title =
          parseStringValue(layout['name']) ??
          parseStringValue(layout['subTitle']) ??
          'Рекомендуем';
      sections.add(
        AppCollection(
          title: title,
          apps: apps,
          hasMore: _asBool(layout['hasNextPage']),
        ),
      );
    }
    return sections;
  }

  AppCollection parseTabPage(
    Map<String, dynamic> json, {
    String? fallbackTitle,
  }) {
    final apps = parseAppList(json);
    String? title = parseStringValue(json['name']);
    final layouts = json['layoutData'];
    if (title == null && layouts is List) {
      for (final raw in layouts) {
        if (raw is! Map) continue;
        title = parseStringValue(raw['name']);
        if (title != null) break;
      }
    }
    return AppCollection(
      title: title ?? fallbackTitle ?? 'Приложения',
      apps: apps,
      hasMore: _asBool(json['hasNextPage']),
    );
  }

  List<HomeTab> parseTabs(Map<String, dynamic> json) {
    final result = <HomeTab>[];
    final tabs = json['tabInfo'];
    if (tabs is! List) return result;
    for (final raw in tabs) {
      if (raw is! Map) continue;
      final id =
          parseStringValue(raw['tabId']) ??
          parseStringValue(raw['returnTabId']);
      if (id == null) continue;
      result.add(
        HomeTab(
          id: id,
          name: parseStringValue(raw['tabName']) ?? 'AppGallery',
          englishName: parseStringValue(raw['tabEnName']) ?? '',
          type: parseStringValue(raw['titleType']) ?? '',
        ),
      );
    }
    return result;
  }

  List<CategoryGroup> parseCategories(Map<String, dynamic> json) {
    final groups = <CategoryGroup>[];
    final tabs = json['tabInfo'];
    if (tabs is! List) return groups;
    final looseCategories = <CategoryItem>[];
    for (final raw in tabs) {
      if (raw is! Map) continue;
      final title = parseStringValue(raw['tabName']) ?? 'Категории';
      final children = raw['tabInfo'];
      final items = <CategoryItem>[];
      if (children is List) {
        for (final rawChild in children) {
          if (rawChild is! Map) continue;
          final id =
              parseStringValue(rawChild['tabId']) ??
              parseStringValue(rawChild['returnTabId']);
          final name = parseStringValue(rawChild['tabName']);
          if (id != null && name != null) {
            items.add(CategoryItem(id: id, name: name));
          }
        }
      }
      if (items.isNotEmpty) {
        groups.add(CategoryGroup(title: title, categories: items));
      } else {
        final id = parseStringValue(raw['tabId']);
        if (id != null) {
          looseCategories.add(CategoryItem(id: id, name: title));
        }
      }
    }
    if (looseCategories.isNotEmpty) {
      groups.insert(
        0,
        CategoryGroup(title: 'Категории', categories: looseCategories),
      );
    }
    return groups;
  }

  AppDetails parseAppDetails(Map<String, dynamic> json, String requestedAppId) {
    final raw = <String, dynamic>{'appid': requestedAppId};
    var description = '';
    String? whatsNew;
    String? website;
    String? releaseDate;
    String? privacyPolicy;
    final screenshots = <String>[];
    final reviews = <AppReview>[];
    final permissions = <String>[];

    final layouts = json['layoutData'];
    if (layouts is List) {
      for (final rawLayout in layouts) {
        if (rawLayout is! Map) continue;
        final layout = Map<String, dynamic>.from(rawLayout);
        final name = parseStringValue(layout['layoutName']) ?? '';
        final dataList = layout['dataList'];
        if (dataList is! List || dataList.isEmpty) continue;
        final first = dataList.first;
        if (first is! Map) continue;
        final data = Map<String, dynamic>.from(first);
        switch (name) {
          case 'detailheadcard':
            raw['name'] = data['name'] ?? raw['name'];
            raw['icon'] = data['icoUri'] ?? data['icon'] ?? raw['icon'];
            raw['stars'] = data['stars'] ?? raw['stars'];
            raw['gradeDesc'] = data['gradeDesc'] ?? raw['gradeDesc'];
            raw['minAge'] = data['minAge'] ?? raw['minAge'];
            raw['downCountDesc'] = data['intro'] ?? raw['downCountDesc'];
            break;
          case 'detailhiddencard':
            for (final key in const [
              'package',
              'size',
              'sizeDesc',
              'fullSize',
              'minAge',
              'sha256',
              'detailId',
              'md5',
              'shortDescription',
            ]) {
              if (data[key] != null) raw[key] = data[key];
            }
            raw['appVersionName'] =
                data['versionName'] ?? raw['appVersionName'];
            raw['versionCode'] = data['versionCode'] ?? raw['versionCode'];
            raw['editorDescribe'] =
                data['editorDescribe'] ?? raw['editorDescribe'];
            raw['name'] = data['name'] ?? raw['name'];
            raw['icon'] = data['icon'] ?? raw['icon'];
            raw['minAge'] = data['minAge'] ?? raw['minAge'];
            if (parseStringValue(raw['appid']) == null) {
              raw['appid'] = data['appid'] ?? requestedAppId;
            }
            break;
          case 'detailscreencard':
            final images = data['images'];
            if (images is List) {
              for (final image in images) {
                final url = parseStringValue(image);
                if (url != null) screenshots.add(url);
              }
            }
            break;
          case 'detailappinfocard':
            raw['developer'] = data['developer'] ?? raw['developer'];
            raw['version'] = data['version'] ?? raw['version'];
            raw['package'] = data['package'] ?? raw['package'];
            raw['sizeDesc'] = data['sizeDesc'] ?? raw['sizeDesc'];
            raw['size'] = data['size'] ?? raw['size'];
            raw['releaseDate'] = data['releaseDate'] ?? releaseDate;
            releaseDate = parseStringValue(data['releaseDate']) ?? releaseDate;
            raw['gradeDesc'] = data['gradeDesc'] ?? raw['gradeDesc'];
            break;
          case 'pcappinfocard':
            website = parseStringValue(data['webSite']) ?? website;
            raw['developer'] = data['developer'] ?? raw['developer'];
            releaseDate = parseStringValue(data['releaseDate']) ?? releaseDate;
            raw['version'] = data['version'] ?? raw['version'];
            final conceal = data['conceal'];
            if (conceal is Map) {
              final text = parseStringValue(conceal['text']);
              if (text != null && text.startsWith('http')) {
                privacyPolicy = text;
              }
            }
            final appPermission = data['appPermission'];
            if (appPermission is Map) {
              final groupList = appPermission['groupList'];
              if (groupList is List) {
                for (final rawGroup in groupList) {
                  if (rawGroup is Map) {
                    final group =
                        parseStringValue(rawGroup['group']) ??
                        parseStringValue(rawGroup['name']);
                    if (group != null && !permissions.contains(group)) {
                      permissions.add(group);
                    }
                  }
                }
              }
            }
            break;
          case 'detailappintrocard':
            description = parseStringValue(data['appIntro']) ?? description;
            break;
          case 'detailprizecard':
            final title = parseStringValue(data['title']) ?? '';
            final body = parseStringValue(data['body']);
            if (body != null &&
                (title.toLowerCase().contains('обновл') ||
                    title.toLowerCase().contains("what"))) {
              whatsNew = body;
            }
            break;
          case 'appdetaildatacard':
            raw['score'] = data['score'] ?? raw['score'];
            raw['stars'] = data['stars'] ?? raw['stars'];
            raw['minAge'] = data['minAge'] ?? raw['minAge'];
            final downloads = parseStringValue(data['downloads']);
            if (downloads != null && raw['downCountDesc'] == null) {
              final unit = parseStringValue(data['downloadUnit']);
              if (unit != null && unit.contains('%1\$s')) {
                raw['downCountDesc'] = unit.replaceFirst('%1\$s', downloads);
              } else {
                raw['downCountDesc'] = downloads;
              }
            }
            break;
          case 'detaileditorrecommendcard':
            if (raw['editorDescribe'] == null) {
              raw['editorDescribe'] = parseStringValue(data['body']);
            }
            break;
          case 'pcscorecommentlistcard':
            final groups = data['list'];
            if (groups is List) {
              for (final rawGroup in groups) {
                if (rawGroup is! Map) continue;
                final comments = rawGroup['commentList'];
                if (comments is! List) continue;
                for (final rawComment in comments) {
                  if (rawComment is Map) {
                    reviews.add(
                      AppReview.fromJson(Map<String, dynamic>.from(rawComment)),
                    );
                  }
                }
              }
            }
            break;
        }
      }
    }

    if (raw['score'] == null && raw['stars'] != null) {
      // Рейтинг из appdetaildatacard имеет приоритет, stars используется как запасной вариант.
    }
    raw['appid'] = requestedAppId;

    final app = MarketApp.fromJson(raw);
    return AppDetails(
      app: app,
      description: description,
      screenshots: screenshots,
      reviews: reviews,
      whatsNew: whatsNew,
      releaseDate: releaseDate ?? parseStringValue(raw['releaseDate']),
      website: website,
      permissions: permissions,
      privacyPolicy: privacyPolicy,
    );
  }

  static bool _asBool(dynamic value) {
    if (value is bool) return value;
    if (value is num) return value != 0;
    if (value is String) {
      final lower = value.toLowerCase();
      return lower == 'true' || lower == '1';
    }
    return false;
  }
}
