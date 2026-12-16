import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../core/widgets/app_scope.dart';
import '../../state/app_controller.dart';
import '../categories/categories_screen.dart';
import '../home/home_screen.dart';
import '../library/library_screen.dart';
import '../search/search_screen.dart';

class HomeShell extends StatefulWidget {
  const HomeShell({super.key});

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  int _index = 0;
  final Set<int> _visited = {0};
  bool _attached = false;
  late AppController _controller;
  int _lastMessageSeq = 0;
  String? _toast;
  Timer? _toastTimer;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_attached) return;
    _attached = true;
    _controller = AppScope.read(context);
    _lastMessageSeq = _controller.messageSeq;
    _controller.addListener(_onControllerChanged);
  }

  void _onControllerChanged() {
    if (_controller.messageSeq == _lastMessageSeq) return;
    _lastMessageSeq = _controller.messageSeq;
    final text = _controller.message;
    if (!mounted || text == null || text.isEmpty) return;
    setState(() => _toast = text);
    _toastTimer?.cancel();
    _toastTimer = Timer(const Duration(seconds: 3), () {
      if (mounted) setState(() => _toast = null);
    });
  }

  @override
  void dispose() {
    _toastTimer?.cancel();
    if (_attached) _controller.removeListener(_onControllerChanged);
    super.dispose();
  }

  void _selectTab(int index) {
    setState(() {
      _index = index;
      _visited.add(index);
    });
  }

  @override
  Widget build(BuildContext context) {
    final controller = AppScope.read(context);
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      body: Stack(
        children: [
          IndexedStack(
            index: _index,
            children: [
              HomeScreen(
                onSearchTap: () => _selectTab(3),
                onCategoriesTap: () => _selectTab(1),
              ),
              if (_visited.contains(1))
                const CategoriesScreen()
              else
                const SizedBox.shrink(),
              if (_visited.contains(2))
                const LibraryScreen()
              else
                const SizedBox.shrink(),
              if (_visited.contains(3))
                const SearchScreen()
              else
                const SizedBox.shrink(),
            ],
          ),
          if (_toast != null)
            Positioned(
              left: 16,
              right: 16,
              bottom: 16,
              child: IgnorePointer(
                child: Material(
                  color: scheme.inverseSurface,
                  elevation: 6,
                  borderRadius: BorderRadius.circular(16),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 18,
                      vertical: 14,
                    ),
                    child: Text(
                      _toast!,
                      style: Theme.of(context).textTheme.bodyMedium
                          ?.copyWith(color: scheme.onInverseSurface),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
      bottomNavigationBar: ListenableBuilder(
        listenable: controller,
        builder: (context, _) {
          final updates = controller.availableUpdates.length;
          return NavigationBar(
            selectedIndex: _index,
            onDestinationSelected: _selectTab,
            destinations: [
              const NavigationDestination(
                icon: Icon(Icons.home_outlined),
                selectedIcon: Icon(Icons.home_rounded),
                label: 'Главная',
              ),
              const NavigationDestination(
                icon: Icon(Icons.category_outlined),
                selectedIcon: Icon(Icons.category_rounded),
                label: 'Категории',
              ),
              NavigationDestination(
                icon: Badge.count(
                  count: updates,
                  isLabelVisible: updates > 0,
                  child: const Icon(Icons.download_done_outlined),
                ),
                selectedIcon: Badge.count(
                  count: updates,
                  isLabelVisible: updates > 0,
                  child: const Icon(Icons.download_done_rounded),
                ),
                label: 'Библиотека',
              ),
              const NavigationDestination(
                icon: Icon(Icons.search_rounded),
                selectedIcon: Icon(Icons.search_rounded),
                label: 'Поиск',
              ),
            ],
          );
        },
      ),
    );
  }
}
