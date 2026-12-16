import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';

import '../../core/widgets/app_icon.dart';
import '../../core/widgets/app_scope.dart';
import '../../core/widgets/app_tiles.dart';
import '../../core/widgets/install_button.dart';
import '../../data/models/installed_app.dart';
import '../../data/models/market_app.dart';
import '../../state/app_controller.dart';
import '../details/app_detail_screen.dart';

class LibraryScreen extends StatefulWidget {
  const LibraryScreen({super.key});

  @override
  State<LibraryScreen> createState() => _LibraryScreenState();
}

class _LibraryScreenState extends State<LibraryScreen> {
  String? _resolvingPackage;

  Future<void> _openInstalled(
    BuildContext context,
    AppController controller,
    InstalledApp installed,
  ) async {
    if (_resolvingPackage != null) return;
    setState(() => _resolvingPackage = installed.packageName);
    try {
      final app = await controller.resolveAppForInstalled(installed);
      if (!mounted || !context.mounted) return;
      if (app == null) {
        controller.notifyUser('Приложение не найдено в каталоге AppGallery');
        return;
      }
      await Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => AppDetailScreen(appId: app.appId, initialApp: app),
        ),
      );
    } finally {
      if (mounted) setState(() => _resolvingPackage = null);
    }
  }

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
      appBar: AppBar(
        title: const Text('Библиотека'),
        titleTextStyle: textTheme.titleLarge?.copyWith(
          fontWeight: FontWeight.w700,
          color: scheme.onSurface,
        ),
      ),
      body: ListenableBuilder(
        listenable: controller,
        builder: (context, _) {
          final updates = controller.availableUpdates;
          final installed = controller.installedApps;
          return RefreshIndicator(
            onRefresh: controller.refreshInstalled,
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
              children: [
                Card(
                  color: scheme.secondaryContainer,
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Row(
                      children: [
                        Icon(
                          Icons.system_update_alt_rounded,
                          color: scheme.onSecondaryContainer,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                updates.isNotEmpty
                                    ? 'Доступно обновлений: ${updates.length}'
                                    : 'Обновления приложений',
                                style: textTheme.titleSmall?.copyWith(
                                  fontWeight: FontWeight.w700,
                                  color: scheme.onSecondaryContainer,
                                ),
                              ),
                              Text(
                                controller.updatesChecking &&
                                        controller.updatesTotal > 0
                                    ? 'Проверено ${controller.updatesChecked} из ${controller.updatesTotal}'
                                    : 'Проверим версии в каталоге AppGallery',
                                style: textTheme.bodySmall?.copyWith(
                                  color: scheme.onSecondaryContainer,
                                ),
                              ),
                            ],
                          ),
                        ),
                        FilledButton.tonal(
                          onPressed: controller.updatesChecking
                              ? null
                              : controller.checkUpdates,
                          child: controller.updatesChecking
                              ? const SizedBox(
                                  width: 18,
                                  height: 18,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                  ),
                                )
                              : const Text('Проверить'),
                        ),
                      ],
                    ),
                  ),
                ),
                if (controller.updatesChecking)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: LinearProgressIndicator(
                      minHeight: 3,
                      value: controller.updatesTotal > 0
                          ? controller.updatesChecked / controller.updatesTotal
                          : null,
                    ),
                  ),
                if (updates.isNotEmpty) ...[
                  const SectionHeader(title: 'Доступны обновления'),
                  for (final update in updates) ...[
                    AppListTile(
                      app: update.latest,
                      onTap: () => _openDetails(context, update.latest),
                    ),
                    const SizedBox(height: 10),
                  ],
                ],
                SectionHeader(
                  title: 'Установленные приложения',
                  subtitle: installed.isEmpty
                      ? null
                      : 'Всего: ${installed.length}',
                ),
                if (installed.isEmpty)
                  SizedBox(
                    height: 320,
                    child: EmptyState(
                      icon: Icons.download_done_outlined,
                      title: 'Нет установленных приложений',
                      subtitle: 'Установите приложение из каталога, и оно появится в этом разделе.',
                    ),
                  )
                else
                  for (final installedApp in installed) ...[
                    _InstalledTile(
                      installed: installedApp,
                      controller: controller,
                      resolving: _resolvingPackage == installedApp.packageName,
                      onTap: () =>
                          _openInstalled(context, controller, installedApp),
                      onOpenDetails: () =>
                          _openInstalled(context, controller, installedApp),
                    ),
                    const SizedBox(height: 10),
                  ],
              ],
            ),
          );
        },
      ),
    );
  }
}

class _InstalledIcon extends StatelessWidget {
  const _InstalledIcon({required this.installed, required this.controller});

  final InstalledApp installed;
  final AppController controller;

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<Uint8List?>(
      future: controller.appIconFuture(installed.packageName),
      builder: (context, snapshot) {
        return AppIcon(bytes: snapshot.data, size: 58, name: installed.label);
      },
    );
  }
}

class _InstalledTile extends StatelessWidget {
  const _InstalledTile({
    required this.installed,
    required this.controller,
    required this.resolving,
    required this.onTap,
    required this.onOpenDetails,
  });

  final InstalledApp installed;
  final AppController controller;
  final bool resolving;
  final VoidCallback onTap;
  final VoidCallback onOpenDetails;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final latest = controller.latestForPackage(installed.packageName);
    final hasUpdate =
        latest != null && controller.isNewerVersion(installed, latest);
    return Card(
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            children: [
              _InstalledIcon(installed: installed, controller: controller),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      installed.label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      installed.versionName.isEmpty
                          ? 'Версия неизвестна'
                          : 'Версия ${installed.versionName}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: textTheme.bodySmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                    if (hasUpdate && latest.versionName != null)
                      Padding(
                        padding: const EdgeInsets.only(top: 2),
                        child: Text(
                          'Доступна версия ${latest.versionName}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: textTheme.bodySmall?.copyWith(
                            color: scheme.primary,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              if (resolving)
                const Padding(
                  padding: EdgeInsets.all(12),
                  child: SizedBox(
                    width: 22,
                    height: 22,
                    child: CircularProgressIndicator(strokeWidth: 2.5),
                  ),
                )
              else if (latest != null && hasUpdate)
                InstallButton(app: latest, compact: true)
              else
                IconButton(
                  tooltip: 'Открыть',
                  icon: const Icon(Icons.open_in_new_rounded),
                  onPressed: () => controller.openApp(installed.packageName),
                ),
              PopupMenuButton<String>(
                tooltip: 'Ещё',
                onSelected: (value) {
                  switch (value) {
                    case 'details':
                      onOpenDetails();
                    case 'open':
                      controller.openApp(installed.packageName);
                    case 'uninstall':
                      controller.uninstallApp(installed.packageName);
                  }
                },
                itemBuilder: (context) => const [
                  PopupMenuItem(value: 'details', child: Text('Подробнее')),
                  PopupMenuItem(value: 'open', child: Text('Открыть')),
                  PopupMenuItem(value: 'uninstall', child: Text('Удалить')),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
