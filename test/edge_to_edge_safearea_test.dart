// UPGRADE.md Phase 1 — targetSdk 36 enforces edge-to-edge (non-optionally
// from Android 16). This is the regression guard the doc's own
// verification section asks for: pump every screen in its own SafeArea
// audit table with a non-zero MediaQuery.padding (simulating a status
// bar + gesture nav bar) and assert nothing overflows. Not a substitute
// for the doc's required on-device check (top/bottom of each screen,
// gesture nav, both orientations, both themes) — that still needs a
// real device, per the doc's own "not optional and not automatable"
// note — but this catches the class of bug SafeArea gaps cause.
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce/hive_ce.dart';
import 'package:provider/provider.dart';
import 'package:provider/single_child_widget.dart';

import 'package:whistly/ads/ads_provider.dart';
import 'package:whistly/billing/purchase_provider.dart';
import 'package:whistly/main.dart';
import 'package:whistly/models/game.dart';
import 'package:whistly/models/game_player_ref.dart';
import 'package:whistly/models/player.dart';
import 'package:whistly/models/round.dart';
import 'package:whistly/providers/game_provider.dart';
import 'package:whistly/providers/localization_provider.dart';
import 'package:whistly/providers/player_provider.dart';
import 'package:whistly/providers/theme_provider.dart';
import 'package:whistly/scoring_settings.dart';
import 'package:whistly/screens/active_game_page.dart';
import 'package:whistly/screens/game_history_detail_page.dart';
import 'package:whistly/screens/hierarchy_page.dart';
import 'package:whistly/screens/history_page.dart';
import 'package:whistly/screens/player_stats_page.dart';
import 'package:whistly/screens/players_page.dart';
import 'package:whistly/rules_page.dart';
import 'package:whistly/settings_page.dart';

void main() {
  late Directory tempDir;
  late GameProvider gameProvider;
  late ScoringSettings settings;
  late List<Player> players;
  late Game finishedGame;

  // The gesture/status-bar insets this suite simulates throughout.
  const simulatedPadding = FakeViewPadding(top: 100, bottom: 130);

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp(
      'whistly_edge_to_edge_test_',
    );
    Hive.init(tempDir.path);

    if (!Hive.isAdapterRegistered(0)) Hive.registerAdapter(PlayerAdapter());
    if (!Hive.isAdapterRegistered(1)) Hive.registerAdapter(GameAdapter());
    if (!Hive.isAdapterRegistered(2)) Hive.registerAdapter(RoundAdapter());
    if (!Hive.isAdapterRegistered(3))
      Hive.registerAdapter(GamePlayerRefAdapter());

    players = [
      Player(id: 'p1', name: 'Anke'),
      Player(id: 'p2', name: 'Bram'),
      Player(id: 'p3', name: 'Cato'),
      Player(id: 'p4', name: 'Dries'),
    ];

    settings = ScoringSettings();
    gameProvider = GameProvider();
    await gameProvider.init();
    gameProvider.startGame(players, settings: settings);

    gameProvider.addRound(
      contractType: 'Solo',
      declarerId: 'p1',
      tricksWon: 8,
      agreedTricks: 5,
      miserieSuccess: true,
      settings: settings,
    );

    finishedGame = gameProvider.activeGame!;
  });

  tearDown(() async {
    await Hive.close();
    if (await tempDir.exists()) {
      await tempDir.delete(recursive: true);
    }
  });

  Future<void> pumpWithPadding(
    WidgetTester tester,
    Widget child, {
    List<SingleChildWidget> extra = const [],
  }) async {
    tester.view.padding = simulatedPadding;
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPadding);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<GameProvider>.value(value: gameProvider),
          ChangeNotifierProvider<ScoringSettings>.value(value: settings),
          ChangeNotifierProvider<LocalizationProvider>(
            create: (_) => LocalizationProvider()..init(),
          ),
          ...extra,
        ],
        child: MaterialApp(home: child),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  }

  testWidgets('main.dart Home tab lays out with top+bottom insets', (
    tester,
  ) async {
    await pumpWithPadding(
      tester,
      const MainNavigationWrapper(),
      extra: [
        ChangeNotifierProvider<PlayerProvider>(
          create: (_) => PlayerProvider()..init(),
        ),
        ChangeNotifierProvider<AdsProvider>(
          create: (_) => AdsProvider()..adsRemoved = true,
        ),
      ],
    );
  });

  testWidgets('active_game_page.dart lays out with top+bottom insets', (
    tester,
  ) async {
    await pumpWithPadding(
      tester,
      const ActiveGamePage(),
      extra: [
        ChangeNotifierProvider<PlayerProvider>(
          create: (_) => PlayerProvider()..init(),
        ),
        ChangeNotifierProvider<AdsProvider>(
          create: (_) => AdsProvider()..adsRemoved = true,
        ),
      ],
    );
  });

  testWidgets('settings_page.dart lays out with top+bottom insets', (
    tester,
  ) async {
    await pumpWithPadding(
      tester,
      const SettingsPage(),
      extra: [
        ChangeNotifierProvider<ThemeProvider>(
          create: (_) => ThemeProvider()..init(),
        ),
        ChangeNotifierProvider<PlayerProvider>(
          create: (_) => PlayerProvider()..init(),
        ),
        ChangeNotifierProvider<PurchaseProvider>(
          create: (_) => PurchaseProvider()..init(),
        ),
      ],
    );
  });

  testWidgets('game_history_detail_page.dart lays out with top+bottom insets', (
    tester,
  ) async {
    await pumpWithPadding(tester, GameHistoryDetailPage(game: finishedGame));
  });

  testWidgets('player_stats_page.dart lays out with top+bottom insets', (
    tester,
  ) async {
    await pumpWithPadding(
      tester,
      PlayerStatsPage(player: players.first),
      extra: [
        ChangeNotifierProvider<PlayerProvider>(
          create: (_) => PlayerProvider()..init(),
        ),
      ],
    );
  });

  testWidgets('hierarchy_page.dart lays out with top+bottom insets', (
    tester,
  ) async {
    await pumpWithPadding(tester, const HierarchyPage());
  });

  testWidgets('history_page.dart lays out with top+bottom insets', (
    tester,
  ) async {
    await pumpWithPadding(
      tester,
      const HistoryPage(),
      extra: [
        ChangeNotifierProvider<AdsProvider>(
          create: (_) => AdsProvider()..adsRemoved = true,
        ),
      ],
    );
  });

  testWidgets('players_page.dart lays out with top+bottom insets', (
    tester,
  ) async {
    await pumpWithPadding(
      tester,
      const PlayersPage(),
      extra: [
        ChangeNotifierProvider<PlayerProvider>(
          create: (_) => PlayerProvider()..init(),
        ),
        ChangeNotifierProvider<AdsProvider>(
          create: (_) => AdsProvider()..adsRemoved = true,
        ),
      ],
    );
  });

  testWidgets('rules_page.dart lays out with top+bottom insets', (
    tester,
  ) async {
    await pumpWithPadding(
      tester,
      const RulesPage(),
      extra: [
        ChangeNotifierProvider<AdsProvider>(
          create: (_) => AdsProvider()..adsRemoved = true,
        ),
      ],
    );
  });
}
