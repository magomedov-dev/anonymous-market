import 'package:material_ui/material_ui.dart';

import '../../core/widgets/app_scope.dart';
import '../../core/widgets/app_tiles.dart';
import '../../data/api/appgallery_parser.dart';
import '../../data/models/app_collection.dart';
import '../../data/models/market_app.dart';
import '../../state/app_controller.dart';
import '../details/app_detail_screen.dart';

class SearchScreen extends StatefulWidget {
  const SearchScreen({super.key});

  @override
  State<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends State<SearchScreen> {
  final TextEditingController _textController = TextEditingController();
  final FocusNode _focusNode = FocusNode();
  List<MarketApp> _results = const [];
  bool _loading = false;
  String? _error;
  String _lastQuery = '';
  int _requestId = 0;

  @override
  void initState() {
    super.initState();
    _textController.addListener(_onTextChanged);
  }

  void _onTextChanged() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _textController.removeListener(_onTextChanged);
    _textController.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  Future<void> _runSearch([String? value]) async {
    final query = (value ?? _textController.text).trim();
    if (query.isEmpty) return;
    _focusNode.unfocus();
    final controller = AppScope.read(context);
    setState(() {
      _loading = true;
      _error = null;
      _lastQuery = query;
      _results = const [];
    });
    final requestId = ++_requestId;
    try {
      final apps = await controller.searchApps(query);
      if (!mounted || requestId != _requestId) return;
      setState(() => _results = apps);
    } catch (error) {
      if (!mounted || requestId != _requestId) return;
      setState(() {
        _error = error is AppGalleryException
            ? error.message
            : 'Не удалось выполнить поиск';
      });
    } finally {
      if (mounted && requestId == _requestId) {
        setState(() => _loading = false);
      }
    }
  }

  void _clear() {
    _textController.clear();
    _requestId++;
    setState(() {
      _results = const [];
      _error = null;
      _loading = false;
      _lastQuery = '';
    });
  }

  void _openDetails(MarketApp app) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => AppDetailScreen(appId: app.appId, initialApp: app),
      ),
    );
  }

  Widget _buildContent(BuildContext context, AppController controller) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    if (_loading) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_error != null) {
      return EmptyState(
        icon: Icons.cloud_off_rounded,
        title: 'Ошибка поиска',
        subtitle: _error,
        action: FilledButton.icon(
          onPressed: () => _runSearch(_lastQuery),
          icon: const Icon(Icons.refresh_rounded),
          label: const Text('Повторить'),
        ),
      );
    }
    if (_lastQuery.isNotEmpty) {
      if (_results.isEmpty) {
        return EmptyState(
          icon: Icons.search_off_rounded,
          title: 'Ничего не найдено',
          subtitle: 'Попробуйте изменить запрос: «$_lastQuery»',
        );
      }
      return ListView.separated(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
        itemCount: _results.length + 1,
        separatorBuilder: (_, _) => const SizedBox(height: 10),
        itemBuilder: (context, index) {
          if (index == 0) {
            return Padding(
              padding: const EdgeInsets.only(bottom: 4),
              child: Text(
                'Результаты по запросу «$_lastQuery»',
                style: textTheme.titleSmall?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
              ),
            );
          }
          final app = _results[index - 1];
          return AppListTile(
            app: app,
            showDescription: true,
            onTap: () => _openDetails(app),
          );
        },
      );
    }

    final history = controller.searchHistory;
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      children: [
        if (history.isNotEmpty) ...[
          Row(
            children: [
              Expanded(
                child: Text(
                  'История поиска',
                  style: textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              TextButton(
                onPressed: controller.clearSearchHistory,
                child: const Text('Очистить'),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final item in history)
                InputChip(
                  label: Text(item),
                  avatar: const Icon(Icons.history_rounded, size: 18),
                  onPressed: () {
                    _textController.text = item;
                    _runSearch(item);
                  },
                ),
            ],
          ),
          const SizedBox(height: 20),
        ],
        Text(
          'Популярные запросы',
          style: textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final item in curatedRussianApps)
              ActionChip(
                label: Text(item.query),
                onPressed: () {
                  _textController.text = item.query;
                  _runSearch(item.query);
                },
              ),
          ],
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final controller = AppScope.read(context);
    return Scaffold(
      appBar: AppBar(
        title: const Text('Поиск'),
        titleTextStyle: Theme.of(context).textTheme.titleLarge?.copyWith(
          fontWeight: FontWeight.w700,
          color: Theme.of(context).colorScheme.onSurface,
        ),
      ),
      body: ListenableBuilder(
        listenable: controller,
        builder: (context, _) {
          return Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
                child: TextField(
                  controller: _textController,
                  focusNode: _focusNode,
                  textInputAction: TextInputAction.search,
                  onSubmitted: (value) => _runSearch(value),
                  decoration: InputDecoration(
                    hintText: 'Поиск приложений и игр',
                    prefixIcon: const Icon(Icons.search_rounded),
                    suffixIcon: _textController.text.isNotEmpty
                        ? IconButton(
                            tooltip: 'Очистить',
                            onPressed: _clear,
                            icon: const Icon(Icons.close_rounded),
                          )
                        : null,
                  ),
                ),
              ),
              if (_loading) const LinearProgressIndicator(minHeight: 2),
              Expanded(child: _buildContent(context, controller)),
            ],
          );
        },
      ),
    );
  }
}
