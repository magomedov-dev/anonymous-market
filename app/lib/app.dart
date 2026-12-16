import 'package:dynamic_color/dynamic_color.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import 'core/theme/app_theme.dart';
import 'core/widgets/app_scope.dart';
import 'features/onboarding/loading_screen.dart';
import 'features/shell/home_shell.dart';
import 'state/app_controller.dart';

class MarketApp extends StatefulWidget {
  const MarketApp({super.key});

  @override
  State<MarketApp> createState() => _MarketAppState();
}

class _MarketAppState extends State<MarketApp> with WidgetsBindingObserver {
  late final AppController _controller;
  late (bool, ThemeMode, bool) _configuration;

  (bool, ThemeMode, bool) get _currentConfiguration => (
    _controller.ready,
    _controller.themeMode,
    _controller.dynamicColor,
  );

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _controller = AppController();
    _configuration = _currentConfiguration;
    _controller.addListener(_onControllerChanged);
    _controller.init();
  }

  void _onControllerChanged() {
    final next = _currentConfiguration;
    if (mounted && next != _configuration) {
      setState(() => _configuration = next);
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _controller.refreshInstalled();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _controller.removeListener(_onControllerChanged);
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AppScope(
      controller: _controller,
      child: DynamicColorBuilder(
        builder: (contextLight, contextDark) {
          final useDynamic = _controller.dynamicColor;
          return MaterialApp(
            title: 'Anonymous Market',
            debugShowCheckedModeBanner: false,
            locale: const Locale('ru'),
            supportedLocales: const [Locale('ru'), Locale('en')],
            localizationsDelegates: GlobalMaterialLocalizations.delegates,
            themeMode: _controller.themeMode,
            theme: AppTheme.light(
              useDynamic && contextLight != null ? contextLight : null,
            ),
            darkTheme: AppTheme.dark(
              useDynamic && contextDark != null ? contextDark : null,
            ),
            themeAnimationDuration:
                WidgetsBinding
                    .instance
                    .platformDispatcher
                    .accessibilityFeatures
                    .disableAnimations
                ? Duration.zero
                : const Duration(milliseconds: 200),
            builder: (context, child) {
              final dark = Theme.of(context).brightness == Brightness.dark;
              return AnnotatedRegion<SystemUiOverlayStyle>(
                value: SystemUiOverlayStyle(
                  statusBarColor: Colors.transparent,
                  statusBarIconBrightness: dark
                      ? Brightness.light
                      : Brightness.dark,
                  statusBarBrightness: dark
                      ? Brightness.dark
                      : Brightness.light,
                  systemNavigationBarColor: Colors.transparent,
                  systemNavigationBarIconBrightness: dark
                      ? Brightness.light
                      : Brightness.dark,
                  systemNavigationBarContrastEnforced: false,
                ),
                child: child ?? const SizedBox.shrink(),
              );
            },
            home: _controller.ready ? const HomeShell() : const LoadingScreen(),
          );
        },
      ),
    );
  }
}
