import 'market_app.dart';

class AppCollection {
  const AppCollection({
    required this.title,
    required this.apps,
    this.hasMore = false,
  });

  final String title;
  final List<MarketApp> apps;
  final bool hasMore;
}

class CategoryGroup {
  const CategoryGroup({required this.title, required this.categories});

  final String title;
  final List<CategoryItem> categories;
}

class CategoryItem {
  const CategoryItem({required this.id, required this.name});

  final String id;
  final String name;
}

class HomeTab {
  const HomeTab({
    required this.id,
    required this.name,
    required this.englishName,
    required this.type,
  });

  final String id;
  final String name;
  final String englishName;
  final String type;
}

const curatedRussianApps = <CuratedQuery>[
  CuratedQuery('Wildberries', 'com.wildberries.ru'),
  CuratedQuery('Ozon', 'ru.ozon.app.android'),
  CuratedQuery('Яндекс Go', 'ru.yandex.taxi'),
  CuratedQuery('Яндекс Браузер', 'com.yandex.browser'),
  CuratedQuery('Яндекс Музыка', 'ru.yandex.music'),
  CuratedQuery('Яндекс Почта', 'ru.yandex.mail'),
  CuratedQuery('Яндекс Переводчик', 'ru.yandex.translate'),
  CuratedQuery('Госуслуги', 'ru.rostel'),
  CuratedQuery('Госуслуги Авто', 'ru.gosuslugi.auto'),
  CuratedQuery('Госуслуги Дом', 'ru.sigma.gisgkh'),
  CuratedQuery('VK Мессенджер', 'com.vk.im'),
  CuratedQuery('VK Звонки', 'com.vk.calls'),
  CuratedQuery('ЕАПТЕКА', 'ru.getpharma.eapteka'),
  CuratedQuery('Telegram', 'org.telegram.messenger'),
];

class CuratedQuery {
  const CuratedQuery(this.query, this.packageName);

  final String query;
  final String packageName;
}
