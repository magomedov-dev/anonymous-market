import 'package:material_ui/material_ui.dart';

import '../../core/widgets/app_scope.dart';
import '../../core/widgets/app_tiles.dart';
import '../../data/models/app_collection.dart';
import 'category_apps_screen.dart';

IconData categoryIcon(String name) {
  final lower = name.toLowerCase();
  if (lower.contains('игр') || lower.contains('game')) return Icons.sports_esports_rounded;
  if (lower.contains('финанс') || lower.contains('банк') || lower.contains('financ')) {
    return Icons.account_balance_rounded;
  }
  if (lower.contains('социаль') || lower.contains('social')) return Icons.groups_rounded;
  if (lower.contains('шопинг') || lower.contains('покуп') || lower.contains('shopping')) {
    return Icons.shopping_bag_rounded;
  }
  if (lower.contains('навигац') || lower.contains('транспорт')) return Icons.map_rounded;
  if (lower.contains('фото') || lower.contains('видео')) return Icons.photo_camera_rounded;
  if (lower.contains('здоров') || lower.contains('спорт')) return Icons.fitness_center_rounded;
  if (lower.contains('ед') || lower.contains('напит')) return Icons.restaurant_rounded;
  if (lower.contains('образован')) return Icons.school_rounded;
  if (lower.contains('путешеств')) return Icons.flight_takeoff_rounded;
  if (lower.contains('автомоб') || lower.contains('cars')) return Icons.directions_car_rounded;
  if (lower.contains('инструмент')) return Icons.build_rounded;
  if (lower.contains('развлечен')) return Icons.movie_rounded;
  if (lower.contains('бизнес')) return Icons.business_center_rounded;
  if (lower.contains('новост') || lower.contains('чтение')) return Icons.article_rounded;
  if (lower.contains('дет')) return Icons.child_care_rounded;
  return Icons.apps_rounded;
}

class CategoriesScreen extends StatelessWidget {
  const CategoriesScreen({super.key});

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
          if (controller.categoriesLoading && controller.categoryGroups.isEmpty) {
            return const Center(child: CircularProgressIndicator());
          }
          if (controller.categoryGroups.isEmpty) {
            return EmptyState(
              icon: Icons.category_outlined,
              title: 'Категории недоступны',
              subtitle: controller.categoriesError ?? 'Не удалось загрузить категории',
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
