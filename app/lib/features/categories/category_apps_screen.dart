import 'package:material_ui/material_ui.dart';

import '../../core/widgets/app_scope.dart';
import '../../core/widgets/app_tiles.dart';
import '../../data/api/appgallery_parser.dart';
import '../../data/models/market_app.dart';
import '../details/app_detail_screen.dart';

class CategoryAppsScreen extends StatefulWidget {
  const CategoryAppsScreen({
    super.key,
    required this.tabId,
    required this.title,
  });

  final String tabId;
  final String title;

  @override
  State<CategoryAppsScreen> createState() => _CategoryAppsScreenState();
}

class _CategoryAppsScreenState extends State<CategoryAppsScreen> {
  final List<MarketApp> _apps = [];
  bool _loading = true;
  bool _loadingMore = false;
  bool _hasMore = false;
  String? _error;
  int _page = 0;
  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    _loadPage(reset: true);
  }

  Future<void> _loadPage({bool reset = false}) async {
    final controller = AppScope.read(context);
    if (reset) {
      setState(() {
        _loading = true;
        _error = null;
        _apps.clear();
        _page = 0;
        _hasMore = false;
      });
    } else {
      if (_loadingMore || !_hasMore) return;
      setState(() => _loadingMore = true);
    }
    final nextPage = _page + 1;
    try {
      final collection = await controller.loadCategoryPage(
        widget.tabId,
        page: nextPage,
        title: widget.title,
      );
      if (!mounted) return;
      final seen = _apps.map((app) => app.appId).toSet();
      final incoming = collection.apps
          .where((app) => seen.add(app.appId))
          .toList();
      setState(() {
        _apps.addAll(incoming);
        _page = nextPage;
        _hasMore = collection.hasMore && incoming.isNotEmpty;
        _loadedOnce = true;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _error = error is AppGalleryException
            ? error.message
            : 'Не удалось загрузить приложения';
      });
    } finally {
      if (mounted) {
        setState(() {
          _loading = false;
          _loadingMore = false;
        });
      }
    }
  }

  bool _loadedOnce = false;

  void _openDetails(MarketApp app) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => AppDetailScreen(appId: app.appId, initialApp: app),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(widget.title)),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null && _apps.isEmpty
          ? EmptyState(
              icon: Icons.cloud_off_rounded,
              title: 'Не удалось загрузить раздел',
              subtitle: _error,
              action: FilledButton.icon(
                onPressed: () => _loadPage(reset: true),
                icon: const Icon(Icons.refresh_rounded),
                label: const Text('Повторить'),
              ),
            )
          : _apps.isEmpty && _loadedOnce
          ? const EmptyState(
              icon: Icons.apps_outlined,
              title: 'В этом разделе пока нет приложений',
            )
          : ListView.separated(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
              itemCount: _apps.length + (_hasMore ? 1 : 0),
              separatorBuilder: (_, _) => const SizedBox(height: 10),
              itemBuilder: (context, index) {
                if (index >= _apps.length) {
                  return Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: OutlinedButton(
                      onPressed: _loadingMore ? null : () => _loadPage(),
                      child: _loadingMore
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Text('Показать ещё'),
                    ),
                  );
                }
                final app = _apps[index];
                return AppListTile(
                  app: app,
                  showDescription: true,
                  onTap: () => _openDetails(app),
                );
              },
            ),
    );
  }
}
