import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:get_it/get_it.dart';
import 'package:go_router/go_router.dart';
import 'package:hive/hive.dart';
import 'package:path_provider/path_provider.dart';

import 'core/market_socket.dart';
import 'features/market/data/quote_repository.dart';
import 'features/market/data/quote_subscriptions.dart';
import 'features/market/presentation/market_cubit.dart';
import 'features/market/presentation/overview.dart';
import 'features/market/presentation/quote_details.dart';
import 'features/portfolio/presentation/portfolio_page.dart';
import 'features/search/presentation/search_page.dart';
import 'features/settings/presentation/settings_cubit.dart';
import 'features/settings/presentation/settings_page.dart';
import 'features/watchlist/data/watchlist_store.dart';
import 'features/watchlist/presentation/watchlist_cubit.dart';
import 'features/watchlist/presentation/watchlist_page.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  Hive.init((await getApplicationSupportDirectory()).path);
  final box = await Hive.openBox<dynamic>('marketpulse');
  final origin = Uri.parse(
    const String.fromEnvironment('MARKET_URL', defaultValue: '').isEmpty
        ? 'http://${Platform.isAndroid ? '10.0.2.2' : '127.0.0.1'}:8080'
        : const String.fromEnvironment('MARKET_URL'),
  );
  final services = GetIt.instance;
  services.registerSingleton<Box<dynamic>>(box);
  services.registerLazySingleton(
    () => Dio(
      BaseOptions(
        baseUrl: origin.toString(),
        connectTimeout: const Duration(seconds: 5),
        receiveTimeout: const Duration(seconds: 5),
      ),
    ),
  );
  services.registerLazySingleton(
    () => MarketSocket(
      origin.replace(
        scheme: origin.scheme == 'https' ? 'wss' : 'ws',
        path: '/ws',
      ),
    ),
  );
  services.registerLazySingleton(
    () => QuoteSubscriptions(services<MarketSocket>()),
  );
  services.registerLazySingleton(
    () => QuoteRepository(
      services<Dio>(),
      services<MarketSocket>(),
      services<QuoteSubscriptions>(),
    ),
  );
  runApp(
    MarketPulse(
      repository: services<QuoteRepository>(),
      box: services<Box<dynamic>>(),
    ),
  );
}

const _tabs = [
  (path: '/', label: 'Market', icon: Icons.show_chart, page: OverviewPage()),
  (
    path: '/watchlist',
    label: 'Watchlist',
    icon: Icons.bookmark_outline,
    page: WatchlistPage(),
  ),
  (path: '/search', label: 'Search', icon: Icons.search, page: SearchPage()),
  (
    path: '/portfolio',
    label: 'Portfolio',
    icon: Icons.pie_chart_outline,
    page: PortfolioPage(),
  ),
  (
    path: '/settings',
    label: 'Settings',
    icon: Icons.settings_outlined,
    page: SettingsPage(),
  ),
];

class MarketPulse extends StatefulWidget {
  const MarketPulse({required this.repository, required this.box, super.key});

  final QuoteRepository repository;
  final Box<dynamic> box;

  @override
  State<MarketPulse> createState() => _MarketPulseState();
}

class _MarketPulseState extends State<MarketPulse> {
  late final _router = GoRouter(
    routes: [
      ShellRoute(
        builder: (context, state, child) {
          final index = _tabs.indexWhere((tab) => tab.path == state.uri.path);
          return Scaffold(
            appBar: AppBar(
              title: Text(index == 0 ? 'MarketPulse' : _tabs[index].label),
            ),
            body: SafeArea(bottom: false, child: child),
            bottomNavigationBar: NavigationBar(
              selectedIndex: index,
              labelBehavior:
                  NavigationDestinationLabelBehavior.onlyShowSelected,
              destinations: [
                for (final tab in _tabs)
                  NavigationDestination(icon: Icon(tab.icon), label: tab.label),
              ],
              onDestinationSelected: (index) => context.go(_tabs[index].path),
            ),
          );
        },
        routes: [
          for (final tab in _tabs)
            GoRoute(path: tab.path, builder: (_, _) => tab.page),
        ],
      ),
      GoRoute(
        path: '/quote/:symbol',
        builder: (_, state) => QuoteDetails(
          state.pathParameters['symbol']!,
          key: ValueKey(state.pathParameters['symbol']),
        ),
      ),
    ],
  );

  @override
  void dispose() {
    _router.dispose();
    super.dispose();
  }

  ThemeData _theme(Brightness brightness) {
    final colors = ColorScheme.fromSeed(
      seedColor: const Color(0xff176a59),
      brightness: brightness,
    );
    return ThemeData(
      useMaterial3: true,
      colorScheme: colors,
      cardTheme: CardThemeData(
        elevation: 0,
        color: colors.surfaceContainerLow,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => MultiBlocProvider(
    providers: [
      BlocProvider(
        create: (_) => MarketCubit(widget.repository)..load(),
        lazy: false,
      ),
      BlocProvider(create: (_) => WatchlistCubit(WatchlistStore(widget.box))),
      BlocProvider(create: (_) => SettingsCubit(widget.box)),
    ],
    child: BlocSelector<SettingsCubit, (ThemeMode, bool), ThemeMode>(
      selector: (state) => state.$1,
      builder: (context, theme) => MaterialApp.router(
        title: 'MarketPulse',
        theme: _theme(Brightness.light),
        darkTheme: _theme(Brightness.dark),
        themeMode: theme,
        routerConfig: _router,
      ),
    ),
  );
}
