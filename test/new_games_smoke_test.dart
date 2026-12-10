import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:puzlessapp/l10n/app_strings.dart';
import 'package:puzlessapp/models/game_info.dart';
import 'package:puzlessapp/providers/app_provider.dart';
import 'package:puzlessapp/screens/games/gems_screen.dart';
import 'package:puzlessapp/screens/games/hop_screen.dart';
import 'package:puzlessapp/screens/games/snake_screen.dart';
import 'package:puzlessapp/screens/games/space_screen.dart';
import 'package:puzlessapp/screens/games/stack_screen.dart';
import 'package:puzlessapp/screens/home_screen.dart';
import 'package:puzlessapp/screens/level_map_screen.dart';

class _FakeAppProvider extends AppProvider {
  @override
  Future<void> recordGame({
    required String gameType,
    required String difficulty,
    required int score,
    int? timeSeconds,
    required bool won,
  }) async {}
}

Widget _wrap(Widget child) => ChangeNotifierProvider<AppProvider>.value(
  value: _FakeAppProvider(),
  child: MaterialApp(
    locale: const Locale('es'),
    supportedLocales: AppStrings.supportedLocales,
    localizationsDelegates: AppStrings.localizationsDelegates,
    home: child,
  ),
);

Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 20; i++) {
    await tester.pump(const Duration(milliseconds: 50));
  }
}

void main() {
  setUp(() {
    TestWidgetsFlutterBinding.ensureInitialized();
  });

  testWidgets('Gems renders and accepts a swipe', (tester) async {
    tester.view.physicalSize = const Size(1170, 2532);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      _wrap(
        const GemsScreen(levelNumber: 1, boosters: {'gems_moves', 'gems_nova'}),
      ),
    );
    await _settle(tester);
    await tester.drag(find.byType(GestureDetector).last, const Offset(60, 0));
    await _settle(tester);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Snake renders and moves', (tester) async {
    tester.view.physicalSize = const Size(1170, 2532);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      _wrap(
        const SnakeScreen(
          levelNumber: 30,
          boosters: {'snake_slow', 'snake_ghost'},
        ),
      ),
    );
    await _settle(tester);
    await tester.drag(find.byType(GestureDetector).last, const Offset(0, -80));
    await _settle(tester);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Space renders and flies', (tester) async {
    tester.view.physicalSize = const Size(1170, 2532);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      _wrap(
        const SpaceScreen(
          levelNumber: 20,
          boosters: {'space_shield', 'space_power'},
        ),
      ),
    );
    await _settle(tester);
    await tester.drag(find.byType(GestureDetector).last, const Offset(50, -50));
    for (var i = 0; i < 60; i++) {
      await tester.pump(const Duration(milliseconds: 33));
    }
    expect(tester.takeException(), isNull);
  });

  testWidgets('Stack renders and drops blocks', (tester) async {
    tester.view.physicalSize = const Size(1170, 2532);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      _wrap(
        const StackScreen(
          levelNumber: 1,
          boosters: {'stack_wide', 'stack_auto'},
        ),
      ),
    );
    await _settle(tester);
    for (var i = 0; i < 4; i++) {
      await tester.tapAt(const Offset(200, 500));
      await tester.pump(const Duration(milliseconds: 300));
    }
    expect(tester.takeException(), isNull);
  });

  testWidgets('Hop renders, hops and scrolls', (tester) async {
    tester.view.physicalSize = const Size(1170, 2532);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      _wrap(
        const HopScreen(levelNumber: 40, boosters: {'hop_shield', 'hop_slow'}),
      ),
    );
    await _settle(tester);
    for (var i = 0; i < 8; i++) {
      await tester.tapAt(const Offset(200, 600));
      await tester.pump(const Duration(milliseconds: 200));
    }
    await tester.drag(find.byType(GestureDetector).first, const Offset(80, 0));
    for (var i = 0; i < 40; i++) {
      await tester.pump(const Duration(milliseconds: 33));
    }
    expect(tester.takeException(), isNull);
  });

  testWidgets('Level map renders', (tester) async {
    tester.view.physicalSize = const Size(1170, 2532);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(_wrap(LevelMapScreen(game: GameInfo.byId('gems'))));
    await _settle(tester);
    expect(find.text('1'), findsWidgets);
    await tester.tap(find.text('1').first);
    await _settle(tester);
    expect(find.text('Nivel 1'), findsWidgets);
    expect(find.text('Potenciadores'), findsOneWidget);
    expect(find.text('+5 movimientos'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Chest sheet opens from a chapter banner', (tester) async {
    tester.view.physicalSize = const Size(1170, 2532);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      _wrap(LevelMapScreen(game: GameInfo.byId('space'))),
    );
    await _settle(tester);
    await tester.tap(find.textContaining('Capítulo 1').first);
    await _settle(tester);
    expect(find.text('Cofres de estrellas'), findsOneWidget);
    expect(find.text('20 ★'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Home renders', (tester) async {
    tester.view.physicalSize = const Size(1170, 2532);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(_wrap(const Scaffold(body: HomeScreen())));
    await _settle(tester);
    expect(find.text('Destacados'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
