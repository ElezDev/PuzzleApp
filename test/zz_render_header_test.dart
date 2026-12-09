import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:puzlessapp/core/app_theme.dart';
import 'package:puzlessapp/l10n/app_strings.dart';
import 'package:puzlessapp/providers/app_provider.dart';
import 'package:puzlessapp/screens/home_screen.dart';

class _Fake extends AppProvider {
  @override
  int get level => 12;
  @override
  String get username => 'Edwin';
  @override
  int get coins => 1240;
  @override
  int get totalXp => 2350;
  @override
  double get levelProgress => 0.62;
}

Future<void> _font(String family, List<String> files) async {
  final loader = FontLoader(family);
  for (final f in files) {
    loader.addFont(File(f).readAsBytes().then((b) => ByteData.view(b.buffer)));
  }
  await loader.load();
}

void main() {
  testWidgets('render header', (tester) async {
    await _font('Poppins', [
      'assets/fonts/Poppins-Regular.ttf',
      'assets/fonts/Poppins-Medium.ttf',
      'assets/fonts/Poppins-SemiBold.ttf',
      'assets/fonts/Poppins-Bold.ttf',
    ]);
    await _font('MaterialIcons', [
      '${Platform.environment['HOME']}/Development/flutter/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf',
    ]);
    tester.view.physicalSize = const Size(1170, 1500);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(ChangeNotifierProvider<AppProvider>.value(
      value: _Fake(),
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: AppTheme.lightTheme.copyWith(
          textTheme: AppTheme.lightTheme.textTheme.apply(fontFamily: 'Poppins'),
        ),
        locale: const Locale('es'),
        supportedLocales: AppStrings.supportedLocales,
        localizationsDelegates: AppStrings.localizationsDelegates,
        builder: (c, child) => DefaultTextStyle.merge(
          style: const TextStyle(fontFamily: 'Poppins'),
          child: Container(
            decoration: const BoxDecoration(
              gradient: LinearGradient(colors: [Color(0xFFF3F0FF), Color(0xFFFFEEF6)]),
            ),
            child: child,
          ),
        ),
        home: const Scaffold(backgroundColor: Colors.transparent, body: HomeScreen()),
      ),
    ));
    for (var i = 0; i < 30; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
    await expectLater(find.byType(HomeScreen), matchesGoldenFile('goldens_tmp/header.png'));
  });
}
