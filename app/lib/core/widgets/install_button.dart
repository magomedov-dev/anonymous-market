import 'package:material_ui/material_ui.dart';

import '../../data/models/installed_app.dart';
import '../../data/models/market_app.dart';
import 'app_scope.dart';

class InstallButton extends StatelessWidget {
  const InstallButton({
    super.key,
    required this.app,
    this.compact = false,
    this.fullWidth = false,
  });

  final MarketApp app;
  final bool compact;
  final bool fullWidth;

  @override
  Widget build(BuildContext context) {
    final controller = AppScope.read(context);
    return AnimatedBuilder(
      animation: Listenable.merge([controller, controller.downloadRevision]),
      builder: (context, _) {
        final task = controller.downloads[app.appId];
        final installed = controller.installedForPackage(app.packageName);
        final scheme = Theme.of(context).colorScheme;

        if (task != null && task.isActive) {
          if (compact) {
            return SizedBox(
              width: 44,
              height: 44,
              child: Center(
                child: SizedBox(
                  width: 22,
                  height: 22,
                  child: CircularProgressIndicator(
                    strokeWidth: 2.5,
                    value: task.status == DownloadStatus.downloading
                        ? task.progress
                        : null,
                  ),
                ),
              ),
            );
          }
          final percent = (task.progress * 100).clamp(0, 100).round();
          return Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              FilledButton.icon(
                onPressed: null,
                icon: SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    value: task.status == DownloadStatus.downloading
                        ? task.progress
                        : null,
                  ),
                ),
                label: Text(
                  task.status == DownloadStatus.verifying
                      ? 'Проверка файла…'
                      : 'Загрузка $percent%',
                ),
              ),
              if (task.status == DownloadStatus.downloading)
                Align(
                  alignment: Alignment.center,
                  child: TextButton(
                    onPressed: () => controller.cancelDownload(app.appId),
                    child: const Text('Отменить загрузку'),
                  ),
                ),
            ],
          );
        }

        String label;
        IconData? icon;
        VoidCallback? onPressed;
        bool tonal = false;

        if (installed != null) {
          if (controller.hasUpdateFor(app)) {
            label = 'Обновить';
            icon = Icons.update_rounded;
            onPressed = () => controller.startInstall(app);
          } else {
            label = 'Открыть';
            icon = Icons.open_in_new_rounded;
            tonal = true;
            onPressed = () => controller.openApp(app.packageName);
          }
        } else if (task != null &&
            task.status == DownloadStatus.completed &&
            task.filePath != null) {
          label = 'Установить';
          icon = Icons.install_mobile_rounded;
          onPressed = () => controller.installDownloaded(app.appId);
        } else if (task != null && task.status == DownloadStatus.failed) {
          label = 'Повторить';
          icon = Icons.refresh_rounded;
          onPressed = () => controller.startInstall(app);
        } else {
          label = 'Установить';
          icon = Icons.download_rounded;
          onPressed = () => controller.startInstall(app);
        }

        if (compact) {
          final style = FilledButton.styleFrom(
            minimumSize: const Size(0, 36),
            padding: const EdgeInsets.symmetric(horizontal: 14),
            visualDensity: VisualDensity.compact,
            textStyle: Theme.of(context).textTheme.labelMedium,
            backgroundColor: tonal ? scheme.secondaryContainer : null,
            foregroundColor: tonal ? scheme.onSecondaryContainer : null,
          );
          return FilledButton(
            onPressed: onPressed,
            style: style,
            child: Text(label),
          );
        }

        final style = FilledButton.styleFrom(
          minimumSize: const Size(64, 52),
          backgroundColor: tonal ? scheme.secondaryContainer : null,
          foregroundColor: tonal ? scheme.onSecondaryContainer : null,
        );
        return SizedBox(
          width: fullWidth ? double.infinity : null,
          child: FilledButton.icon(
            onPressed: onPressed,
            style: style,
            icon: Icon(icon, size: 20),
            label: Text(label),
          ),
        );
      },
    );
  }
}
