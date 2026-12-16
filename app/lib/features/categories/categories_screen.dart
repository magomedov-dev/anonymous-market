import 'package:material_ui/material_ui.dart';

import '../../core/widgets/app_scope.dart';
import '../../core/widgets/app_tiles.dart';
import '../../data/models/app_collection.dart';
import 'category_apps_screen.dart';

IconData categoryIcon(String name) {
  final lower = name.toLowerCase();
  const rules = <(List<String>, IconData)>[
    (['игр', 'game'], Icons.sports_esports_rounded),
    (['финанс', 'банк', 'financ'], Icons.account_balance_rounded),
    (['социаль', 'social'], Icons.groups_rounded),
    (['шопинг', 'покуп', 'shopping'], Icons.shopping_bag_rounded),
    (['навигац', 'транспорт'], Icons.map_rounded),
    (['фото', 'видео'], Icons.photo_camera_rounded),
    (['здоров', 'спорт'], Icons.fitness_center_rounded),
    (['ед', 'напит'], Icons.restaurant_rounded),
    (['образован'], Icons.school_rounded),
    (['путешеств'], Icons.flight_takeoff_rounded),
    (['автомоб', 'cars'], Icons.directions_car_rounded),
    (['инструмент'], Icons.build_rounded),
    (['развлечен'], Icons.movie_rounded),
    (['бизнес'], Icons.business_center_rounded),
    (['новост', 'чтение'], Icons.article_rounded),
    (['дет'], Icons.child_care_rounded),
  ];
  for (final rule in rules) {
    if (rule.$1.any(lower.contains)) return rule.$2;
  }
  return Icons.apps_rounded;
}

class CategoriesScreen extends StatefulWidget {
  const CategoriesScreen({super.key});

  @override
  State<CategoriesScreen> createState() => _CategoriesScreenState();
}

class _CategoriesScreenState extends State<CategoriesScreen> {
  bool _requested = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_requested) return;
    _requested = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      AppScope.read(context).loadCategories();
    });
  }

  @override
  Widget build(BuildContext context) {
    final controller = AppScope.read(context);
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Категории'),
        titleTextStyle: textTheme.titleLarge?.copyWith(
          fontWeight: FontWeight.w700,
          color: scheme.onSurface,
        ),
        actions: [
          IconButton(
            tooltip: 'Обновить категории',
            icon: const Icon(Icons.refresh_rounded),
            onPressed: () => controller.loadCategories(force: true),
          ),
        ],
      ),
      body: ListenableBuilder(
        listenable: controller,
        builder: (context, _) {
          if (controller.categoriesLoading &&
              controller.categoryGroups.isEmpty) {
            return const Center(child: CircularProgressIndicator());
          }
          if (controller.categoryGroups.isEmpty) {
            return EmptyState(
              icon: Icons.category_outlined,
              title: 'Категории недоступны',
              subtitle:
                  controller.categoriesError ??
                  'Не удалось загрузить категории',
              action: FilledButton.icon(
                onPressed: () => controller.loadCategories(force: true),
                icon: const Icon(Icons.refresh_rounded),
                label: const Text('Повторить'),
              ),
            );
          }
          return RefreshIndicator(
            onRefresh: () => controller.loadCategories(force: true),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
              children: [
                for (final group in controller.categoryGroups) ...[
                  Padding(
                    padding: const EdgeInsets.fromLTRB(4, 12, 4, 8),
                    child: Text(
                      group.title,
                      style: textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  Card(
                    child: Column(
                      children: [
                        for (var i = 0; i < group.categories.length; i++) ...[
                          _CategoryTile(
                            category: group.categories[i],
                            onTap: () {
                              final item = group.categories[i];
                              Navigator.of(context).push(
                                MaterialPageRoute<void>(
                                  builder: (_) => CategoryAppsScreen(
                                    tabId: item.id,
                                    title: item.name,
                                  ),
                                ),
                              );
                            },
                          ),
                          if (i < group.categories.length - 1)
                            const Divider(indent: 60, endIndent: 12),
                        ],
                      ],
                    ),
                  ),
                ],
              ],
            ),
          );
        },
      ),
    );
  }
}

class _CategoryTile extends StatelessWidget {
  const _CategoryTile({required this.category, required this.onTap});

  final CategoryItem category;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return ListTile(
      leading: Container(
        width: 40,
        height: 40,
        decoration: BoxDecoration(
          color: scheme.secondaryContainer,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Icon(
          categoryIcon(category.name),
          size: 22,
          color: scheme.onSecondaryContainer,
        ),
      ),
      title: Text(category.name),
      trailing: const Icon(Icons.chevron_right_rounded),
      onTap: onTap,
    );
  }
}
