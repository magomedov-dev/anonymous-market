import 'package:anonymous_market/data/api/appgallery_parser.dart';
import 'package:anonymous_market/data/models/market_app.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const parser = AppGalleryParser();

  test('разбирает элемент поиска с appid из detailId', () {
    final app = MarketApp.fromJson({
      'name': 'WILDBERRIES',
      'package': 'com.wildberries.ru',
      'icon': 'https://example.com/icon.png',
      'detailId': 'app|C101183325__autoList_search__wildberries__15__1',
      'appVersionName': '7.9.3001-huawei',
      'versionCode': 61105,
      'size': 394365822,
      'sizeDesc': '376,1 МБ',
      'score': '3,9',
      'stars': 4.0,
      'sha256': 'abc123',
      'tagName': 'Шопинг',
      'downCountDesc': '396 млн установок',
    });

    expect(app.appId, 'C101183325');
    expect(app.packageName, 'com.wildberries.ru');
    expect(app.name, 'WILDBERRIES');
    expect(app.versionName, '7.9.3001-huawei');
    expect(app.versionCode, 61105);
    expect(app.sizeBytes, 394365822);
    expect(app.rating, 3.9);
    expect(app.category, 'Шопинг');
    expect(
      app.downloadUrl,
      'https://appgallery.cloud.huawei.com/appdl/C101183325',
    );
  });

  test('сохраняет и восстанавливает приложение из кэша', () {
    final original = MarketApp.fromJson({
      'appid': 'C1',
      'name': 'Приложение',
      'package': 'ru.example.app',
      'icon': 'https://example.com/icon.png',
      'appVersionName': '1.2.3',
      'versionCode': 123,
      'size': 1000,
      'sizeDesc': '1 КБ',
      'score': '4,6',
      'tagName': 'Инструменты',
      'memo': 'Описание',
      'downCountDesc': '1 млн установок',
      'sha256': 'hash',
      'detailId': 'app|C1',
    });
    final restored = MarketApp.fromJson(original.toJson());
    expect(restored.appId, original.appId);
    expect(restored.packageName, original.packageName);
    expect(restored.iconUrl, original.iconUrl);
    expect(restored.rating, original.rating);
    expect(restored.category, original.category);
    expect(restored.shortDescription, original.shortDescription);
    expect(restored.sizeBytes, original.sizeBytes);
    expect(restored.versionName, original.versionName);
    expect(restored.versionCode, original.versionCode);
    expect(restored.installsText, original.installsText);
  });

  test('собирает приложения из вложенных списков и убирает дубликаты', () {
    final apps = parser.parseAppList({
      'layoutData': [
        {
          'layoutName': 'horizonhomecard',
          'name': 'Любимые приложения',
          'dataList': [
            {
              'list': [
                {
                  'appid': 'C1',
                  'name': 'Первое',
                  'package': 'ru.first',
                  'appVersionName': '1.0',
                },
                {
                  'appid': 'C2',
                  'name': 'Второе',
                  'package': 'ru.second',
                  'appVersionName': '2.0',
                },
              ],
            },
          ],
        },
        {
          'layoutName': 'normalcard',
          'dataList': [
            {
              'appid': 'C1',
              'name': 'Первое',
              'package': 'ru.first',
              'appVersionName': '1.0',
            },
          ],
        },
      ],
    });

    expect(apps.map((app) => app.appId), ['C1', 'C2']);
  });

  test('разбирает карточку приложения', () {
    final details = parser.parseAppDetails({
      'layoutData': [
        {
          'layoutName': 'detailheadcard',
          'dataList': [
            {
              'name': 'WILDBERRIES',
              'icoUri': 'https://example.com/icon.png',
              'stars': 4.0,
              'gradeDesc': 'Рейтинг 16+',
              'minAge': 16,
              'intro': '396 млн установок',
            },
          ],
        },
        {
          'layoutName': 'detailhiddencard',
          'dataList': [
            {
              'appid': 'C101183325',
              'package': 'com.wildberries.ru',
              'versionName': '7.9.3001-huawei',
              'versionCode': '61105',
              'size': 394365822,
              'sizeDesc': '376,1 МБ',
              'fullSize': 394365822,
              'sha256': 'abc123',
              'minAge': 16,
              'editorDescribe': 'Скидки каждый день',
            },
          ],
        },
        {
          'layoutName': 'detailscreencard',
          'dataList': [
            {
              'images': [
                'https://example.com/1.jpg',
                'https://example.com/2.jpg',
              ],
            },
          ],
        },
        {
          'layoutName': 'detailappinfocard',
          'dataList': [
            {
              'developer': 'ООО «Вайлдберриз»',
              'version': '7.9.3001-huawei',
              'releaseDate': '16.12.2026',
            },
          ],
        },
        {
          'layoutName': 'detailappintrocard',
          'dataList': [
            {'appIntro': 'Описание приложения'},
          ],
        },
        {
          'layoutName': 'detailprizecard',
          'dataList': [
            {'title': 'Обновления', 'body': 'Что нового'},
          ],
        },
        {
          'layoutName': 'appdetaildatacard',
          'dataList': [
            {'score': '3.9', 'scoredBy': 8, 'downloads': '396'},
          ],
        },
        {
          'layoutName': 'pcscorecommentlistcard',
          'dataList': [
            {
              'list': [
                {
                  'commentList': [
                    {
                      'nickName': 'Иван',
                      'commentInfo': 'Удобно',
                      'commentTime': '14.06.2026, 5:17',
                      'stars': '5',
                    },
                  ],
                },
              ],
            },
          ],
        },
        {
          'layoutName': 'pcappinfocard',
          'dataList': [
            {
              'webSite': 'https://www.wildberries.ru',
              'appPermission': {
                'groupList': [
                  {'group': 'Контакты'},
                  {'group': 'Камера'},
                ],
              },
            },
          ],
        },
      ],
    }, 'C101183325');

    expect(details.app.appId, 'C101183325');
    expect(details.app.name, 'WILDBERRIES');
    expect(details.app.packageName, 'com.wildberries.ru');
    expect(details.app.developer, 'ООО «Вайлдберриз»');
    expect(details.app.versionName, '7.9.3001-huawei');
    expect(details.app.versionCode, 61105);
    expect(details.app.rating, 3.9);
    expect(details.app.installsText, '396 млн установок');
    expect(details.description, 'Описание приложения');
    expect(details.whatsNew, 'Что нового');
    expect(details.releaseDate, '16.12.2026');
    expect(details.website, 'https://www.wildberries.ru');
    expect(details.screenshots, hasLength(2));
    expect(details.reviews, hasLength(1));
    expect(details.reviews.first.author, 'Иван');
    expect(details.permissions, ['Контакты', 'Камера']);
  });

  test('разбирает вложенные категории', () {
    final groups = parser.parseCategories({
      'tabInfo': [
        {
          'tabId': 'apps',
          'tabName': 'Приложения',
          'tabInfo': [
            {'tabId': 'finance', 'tabName': 'Финансы'},
            {'tabId': 'social', 'tabName': 'Социальные'},
          ],
        },
        {
          'tabId': 'games',
          'tabName': 'Игры',
          'tabInfo': [
            {'tabId': 'action', 'tabName': 'Экшн'},
          ],
        },
      ],
    });

    expect(groups, hasLength(2));
    expect(groups.first.title, 'Приложения');
    expect(groups.first.categories.map((item) => item.id), [
      'finance',
      'social',
    ]);
    expect(groups.last.title, 'Игры');
  });

  test('разбирает секции главной страницы', () {
    final sections = parser.parseHomeSections({
      'layoutData': [
        {
          'layoutName': 'horizonhomecard',
          'name': 'Любимые приложения',
          'dataList': [
            {
              'list': [
                {'appid': 'C1', 'name': 'Первое', 'package': 'ru.first'},
              ],
            },
          ],
        },
        {
          'layoutName': 'bannerv9card',
          'dataList': [
            {'title': 'Баннер'},
          ],
        },
      ],
    });

    expect(sections, hasLength(1));
    expect(sections.first.title, 'Любимые приложения');
    expect(sections.first.apps.single.appId, 'C1');
  });
}
