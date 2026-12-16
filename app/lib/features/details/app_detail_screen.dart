import 'package:material_ui/material_ui.dart';

import '../../core/widgets/app_icon.dart';
import '../../core/widgets/app_scope.dart';
import '../../core/widgets/app_tiles.dart';
import '../../core/widgets/install_button.dart';
import '../../data/api/appgallery_parser.dart';
import '../../data/models/app_details.dart';
import '../../data/models/installed_app.dart';
import '../../data/models/market_app.dart';
import '../../state/app_controller.dart';

class AppDetailScreen extends StatefulWidget {
  const AppDetailScreen({super.key, required this.appId, this.initialApp});

  final String appId;
  final MarketApp? initialApp;

  @override
  State<AppDetailScreen> createState() => _AppDetailScreenState();
}

class _AppDetailScreenState extends State<AppDetailScreen> {
  AppDetails? _details;
  bool _loading = true;
  String? _error;
  bool _expanded = false;
  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    _load();
  }

  Future<void> _load({bool force = false}) async {
    final controller = AppScope.read(context);
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final details = await controller.fetchAppDetails(
        widget.appId,
        force: force,
      );
      if (!mounted) return;
      setState(() => _details = details);
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _error = error is AppGalleryException
            ? error.message
            : 'Не удалось загрузить карточку приложения';
      });
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final controller = AppScope.read(context);
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final app = (_details?.app ?? widget.initialApp)?.withFallback(
      widget.initialApp,
    );
    return Scaffold(
      appBar: AppBar(
        title: Text(
          app?.name ?? 'Приложение',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
      ),
      body: Builder(
        builder: (context) {
          if (_loading && _details == null) {
            return const Center(child: CircularProgressIndicator());
          }
          if (_error != null && _details == null) {
            return EmptyState(
              icon: Icons.cloud_off_rounded,
              title: 'Не удалось загрузить приложение',
              subtitle: _error,
              action: FilledButton.icon(
                onPressed: () => _load(force: true),
                icon: const Icon(Icons.refresh_rounded),
                label: const Text('Повторить'),
              ),
            );
          }
          final details = _details;
          if (details == null || app == null) {
            return const SizedBox.shrink();
          }
          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
            children: [
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: scheme.surfaceContainerLow,
                  borderRadius: BorderRadius.circular(28),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    AppIcon(
                      url: app.iconUrl,
                      size: 92,
                      name: app.name,
                      radius: 24,
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            app.name,
                            style: textTheme.headlineSmall?.copyWith(
                              fontWeight: FontWeight.w700,
                              height: 1.15,
                            ),
                          ),
                          if ((app.developer ?? '').isNotEmpty) ...[
                            const SizedBox(height: 4),
                            Text(
                              app.developer!,
                              style: textTheme.bodyMedium?.copyWith(
                                color: scheme.primary,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                          const SizedBox(height: 8),
                          Wrap(
                            spacing: 12,
                            runSpacing: 4,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              if (app.rating != null)
                                RatingRow(rating: app.rating),
                              if ((app.installsText ?? '').isNotEmpty)
                                Text(
                                  app.installsText!,
                                  style: textTheme.bodySmall?.copyWith(
                                    color: scheme.onSurfaceVariant,
                                  ),
                                ),
                              if ((app.minAge ?? '').isNotEmpty)
                                Text(
                                  app.minAge!,
                                  style: textTheme.bodySmall?.copyWith(
                                    color: scheme.onSurfaceVariant,
                                  ),
                                ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),
              _InstallSection(controller: controller, app: app),
              const SizedBox(height: 18),
              Wrap(
                spacing: 10,
                runSpacing: 10,
                children: [
                  if ((app.sizeDesc ?? '').isNotEmpty)
                    _InfoPill(
                      icon: Icons.sd_storage_outlined,
                      label: app.sizeDesc!,
                    ),
                  if ((app.versionName ?? '').isNotEmpty)
                    _InfoPill(
                      icon: Icons.info_outline_rounded,
                      label: 'Версия ${app.versionName}',
                    ),
                  if (details.releaseDate != null)
                    _InfoPill(
                      icon: Icons.event_rounded,
                      label: details.releaseDate!,
                    ),
                ],
              ),
              if (details.screenshots.isNotEmpty) ...[
                const SizedBox(height: 24),
                Text(
                  'Скриншоты',
                  style: textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 12),
                SizedBox(
                  height: 300,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    itemCount: details.screenshots.length,
                    separatorBuilder: (_, _) => const SizedBox(width: 12),
                    itemBuilder: (context, index) {
                      return ClipRRect(
                        borderRadius: BorderRadius.circular(18),
                        child: Image.network(
                          details.screenshots[index],
                          width: 168,
                          height: 300,
                          fit: BoxFit.cover,
                          loadingBuilder: (context, child, progress) {
                            if (progress != null) {
                              return Container(
                                width: 168,
                                height: 300,
                                color: scheme.surfaceContainerHighest,
                              );
                            }
                            return child;
                          },
                          errorBuilder: (context, error, stackTrace) =>
                              Container(
                                width: 168,
                                height: 300,
                                color: scheme.surfaceContainerHighest,
                                alignment: Alignment.center,
                                child: Icon(
                                  Icons.broken_image_outlined,
                                  color: scheme.onSurfaceVariant,
                                ),
                              ),
                        ),
                      );
                    },
                  ),
                ),
              ],
              if (details.description.isNotEmpty) ...[
                const SizedBox(height: 24),
                _DetailCard(
                  title: 'Описание',
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        details.description,
                        maxLines: _expanded ? null : 6,
                        overflow: _expanded
                            ? TextOverflow.visible
                            : TextOverflow.ellipsis,
                        style: textTheme.bodyMedium?.copyWith(height: 1.45),
                      ),
                      if (details.description.length > 260)
                        Align(
                          alignment: Alignment.centerLeft,
                          child: TextButton(
                            onPressed: () =>
                                setState(() => _expanded = !_expanded),
                            child: Text(
                              _expanded ? 'Свернуть' : 'Показать полностью',
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ],
              if ((details.whatsNew ?? '').isNotEmpty) ...[
                const SizedBox(height: 12),
                _DetailCard(
                  title: 'Что нового',
                  child: Text(
                    details.whatsNew!,
                    style: textTheme.bodyMedium?.copyWith(height: 1.45),
                  ),
                ),
              ],
              if (details.reviews.isNotEmpty) ...[
                const SizedBox(height: 24),
                Text(
                  'Отзывы',
                  style: textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 10),
                for (final review in details.reviews.take(4)) ...[
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              CircleAvatar(
                                radius: 16,
                                backgroundColor: scheme.secondaryContainer,
                                child: Text(
                                  review.author.trim().isNotEmpty
                                      ? review.author
                                            .trim()
                                            .substring(0, 1)
                                            .toUpperCase()
                                      : '?',
                                  style: textTheme.labelMedium?.copyWith(
                                    color: scheme.onSecondaryContainer,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      review.author,
                                      style: textTheme.labelLarge?.copyWith(
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                    if (review.time.isNotEmpty)
                                      Text(
                                        review.time,
                                        style: textTheme.bodySmall?.copyWith(
                                          color: scheme.onSurfaceVariant,
                                        ),
                                      ),
                                  ],
                                ),
                              ),
                              RatingRow(rating: review.rating, compact: true),
                            ],
                          ),
                          if (review.text.isNotEmpty) ...[
                            const SizedBox(height: 10),
                            Text(
                              review.text,
                              style: textTheme.bodyMedium?.copyWith(
                                height: 1.4,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                ],
              ],
              const SizedBox(height: 12),
              _DetailCard(
                title: 'Сведения',
                child: Column(
                  children: [
                    _InfoRow(
                      label: 'Разработчик',
                      value: details.app.developer ?? '—',
                    ),
                    _InfoRow(
                      label: 'Версия',
                      value: details.app.versionName ?? '—',
                    ),
                    _InfoRow(
                      label: 'Обновлено',
                      value: details.releaseDate ?? '—',
                    ),
                    _InfoRow(
                      label: 'Размер',
                      value: details.app.sizeDesc ?? '—',
                    ),
                    _InfoRow(
                      label: 'Возрастной рейтинг',
                      value: details.app.minAge ?? '—',
                    ),
                    _InfoRow(
                      label: 'Пакет',
                      value: details.app.packageName.isNotEmpty
                          ? details.app.packageName
                          : '—',
                    ),
                    if ((details.website ?? '').isNotEmpty)
                      _InfoRow(label: 'Сайт', value: details.website!),
                    if (details.permissions.isNotEmpty) ...[
                      const SizedBox(height: 12),
                      Align(
                        alignment: Alignment.centerLeft,
                        child: Text(
                          'Разрешения',
                          style: textTheme.labelLarge?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      const SizedBox(height: 8),
                      Align(
                        alignment: Alignment.centerLeft,
                        child: Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            for (final permission in details.permissions.take(
                              12,
                            ))
                              Chip(label: Text(permission)),
                          ],
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _InstallSection extends StatelessWidget {
  const _InstallSection({required this.controller, required this.app});

  final AppController controller;
  final MarketApp app;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    return AnimatedBuilder(
      animation: Listenable.merge([controller, controller.downloadRevision]),
      builder: (context, _) {
        final task = controller.downloads[app.appId];
        final installed = controller.installedForPackage(app.packageName);
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            InstallButton(app: app, fullWidth: true),
            if (task != null && task.status == DownloadStatus.failed)
              Padding(
                padding: const EdgeInsets.only(top: 10),
                child: Text(
                  task.error ?? 'Ошибка загрузки',
                  style: textTheme.bodySmall?.copyWith(color: scheme.error),
                ),
              ),
            if (task != null && task.status == DownloadStatus.canceled)
              Padding(
                padding: const EdgeInsets.only(top: 10),
                child: Text(
                  'Загрузка отменена',
                  style: textTheme.bodySmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ),
            if (installed != null &&
                controller.hasUpdateFor(app) &&
                app.versionName != null)
              Padding(
                padding: const EdgeInsets.only(top: 10),
                child: Text(
                  'Установлена версия ${installed.versionName}, в каталоге — ${app.versionName}',
                  style: textTheme.bodySmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}

class _InfoPill extends StatelessWidget {
  const _InfoPill({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 16, color: scheme.onSurfaceVariant),
          const SizedBox(width: 6),
          Text(
            label,
            style: Theme.of(context).textTheme.labelMedium
                ?.copyWith(color: scheme.onSurfaceVariant),
          ),
        ],
      ),
    );
  }
}

class _DetailCard extends StatelessWidget {
  const _DetailCard({required this.title, required this.child});

  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              style: Theme.of(context).textTheme.titleMedium
                  ?.copyWith(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 10),
            child,
          ],
        ),
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 130,
            child: Text(
              label,
              style: textTheme.bodyMedium?.copyWith(
                color: scheme.onSurfaceVariant,
              ),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: textTheme.bodyMedium?.copyWith(
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
