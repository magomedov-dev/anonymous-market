import 'package:material_ui/material_ui.dart';

import '../../core/widgets/app_scope.dart';
import '../../core/widgets/app_tiles.dart';
import '../../core/widgets/brand_mark.dart';
import '../../data/models/market_app.dart';
import '../categories/categories_screen.dart' show categoryIcon;
import '../categories/category_apps_screen.dart';
import '../details/app_detail_screen.dart';
import '../settings/settings_screen.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({
    super.key,
    required this.onSearchTap,
    required this.onCategoriesTap,
  });

  final VoidCallback onSearchTap;
  final VoidCallback onCategoriesTap;

  void _openDetails(BuildContext context, MarketApp app) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => AppDetailScreen(appId: app.appId, initialApp: app),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final controller = AppScope.read(context);
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    return Scaffold(
      body: ListenableBuilder(
        listenable: controller,
        builder: (context, _) {
          final showLoading =
              controller.homeLoading &&
              controller.curatedApps.isEmpty &&
              controller.homeSections.isEmpty;
          final showError =
              !showLoading &&
              controller.homeError != null &&
              controller.curatedApps.isEmpty &&
              controller.homeSections.isEmpty;
          return RefreshIndicator(
            onRefresh: () => controller.loadHome(force: true),
            child: CustomScrollView(
              physics: const AlwaysScrollableScrollPhysics(),
              slivers: [
                SliverAppBar(
                  pinned: true,
                  titleSpacing: 16,
                  title: Row(
                    children: [
                      const BrandMark(size: 40),
                      const SizedBox(width: 12),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            'Anonymous Market',
                            style: textTheme.titleLarge?.copyWith(
                              fontWeight: FontWeight.w600,
                              letterSpacing: 0,
                            ),
                          ),
                          Text(
                            'Каталог AppGallery',
                            style: textTheme.labelSmall?.copyWith(
                              color: scheme.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                  actions: [
                    IconButton(
                      tooltip: 'Настройки',
                      icon: const Icon(Icons.settings_outlined),
                      onPressed: () {
                        Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) => const SettingsScreen(),
                          ),
                        );
                      },
                    ),
                  ],
                ),
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
                    child: Material(
                      color: scheme.surfaceContainerHigh,
                      borderRadius: BorderRadius.circular(28),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(28),
                        onTap: onSearchTap,
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 18,
                            vertical: 15,
                          ),
                          child: Row(
                            children: [
                              Icon(
                                Icons.search_rounded,
                                color: scheme.onSurfaceVariant,
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Text(
                                  'Поиск приложений и игр',
                                  style: textTheme.bodyLarge?.copyWith(
                                    color: scheme.onSurfaceVariant,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                SliverToBoxAdapter(
                  child: SizedBox(
                    height: 46,
                    child: ListView(
                      scrollDirection: Axis.horizontal,
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      children: [
                        Padding(
                          padding: const EdgeInsets.only(right: 8),
                          child: ActionChip(
                            avatar: const Icon(
                              Icons.grid_view_rounded,
                              size: 18,
                            ),
                            label: const Text('Все категории'),
                            onPressed: onCategoriesTap,
                          ),
                        ),
                        for (final category in [
                          for (final group in controller.categoryGroups)
                            ...group.categories,
                        ].take(18))
                          Padding(
                            padding: const EdgeInsets.only(right: 8),
                            child: ActionChip(
                              avatar: Icon(
                                categoryIcon(category.name),
                                size: 18,
                              ),
                              label: Text(category.name),
                              onPressed: () {
                                Navigator.of(context).push(
                                  MaterialPageRoute<void>(
                                    builder: (_) => CategoryAppsScreen(
                                      tabId: category.id,
                                      title: category.name,
                                    ),
                                  ),
                                );
                              },
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
                if (showLoading)
                  const SliverFillRemaining(
                    hasScrollBody: false,
                    child: Center(child: CircularProgressIndicator()),
                  )
                else if (showError)
                  SliverFillRemaining(
                    hasScrollBody: false,
                    child: EmptyState(
                      icon: Icons.cloud_off_rounded,
                      title: 'Не удалось загрузить каталог',
                      subtitle: controller.homeError,
                      action: FilledButton.icon(
                        onPressed: () => controller.loadHome(force: true),
                        icon: const Icon(Icons.refresh_rounded),
                        label: const Text('Повторить'),
                      ),
                    ),
                  )
                else ...[
                  if (controller.curatedApps.isNotEmpty) ...[
                    const SliverToBoxAdapter(
                      child: SectionHeader(
                        title: 'Популярное в России',
                        subtitle: 'Последние версии приложений из AppGallery',
                      ),
                    ),
                    SliverToBoxAdapter(
                      child: SizedBox(
                        height: 252,
                        child: ListView.separated(
                          scrollDirection: Axis.horizontal,
                          padding: const EdgeInsets.symmetric(horizontal: 16),
                          itemCount: controller.curatedApps.length,
                          separatorBuilder: (_, _) => const SizedBox(width: 12),
                          itemBuilder: (context, index) {
                            final app = controller.curatedApps[index];
                            return AppCard(
                              app: app,
                              onTap: () => _openDetails(context, app),
                            );
                          },
                        ),
                      ),
                    ),
                  ],
                  for (final section in controller.homeSections.take(8)) ...[
                    SliverToBoxAdapter(
                      child: SectionHeader(title: section.title),
                    ),
                    SliverToBoxAdapter(
                      child: SizedBox(
                        height: 252,
                        child: ListView.separated(
                          scrollDirection: Axis.horizontal,
                          padding: const EdgeInsets.symmetric(horizontal: 16),
                          itemCount: section.apps.length,
                          separatorBuilder: (_, _) => const SizedBox(width: 12),
                          itemBuilder: (context, index) {
                            final app = section.apps[index];
                            return AppCard(
                              app: app,
                              onTap: () => _openDetails(context, app),
                            );
                          },
                        ),
                      ),
                    ),
                  ],
                  const SliverToBoxAdapter(child: SizedBox(height: 28)),
                ],
              ],
            ),
          );
        },
      ),
    );
  }
}
