import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:stammvm_mobile/app/stammvm_app.dart';
import 'package:stammvm_mobile/models/game.dart';
import 'package:stammvm_mobile/pages/fluent_desktop_app.dart';
import 'package:stammvm_mobile/views/desktop/desktop_hero_detail_view.dart';
import 'package:stammvm_mobile/views/widgets/play_triangle_icon.dart';
import 'package:stammvm_mobile/views/widgets/stammvm_wordmark.dart';

void main() {
  const testGames = [
    Game(
      id: 'samnmax',
      engineId: 'scumm',
      title: 'Sam & Max Hit the Road',
      path: r'C:\Games\SamNMax',
      platform: 'DOS',
      extra: 'CD',
      saveSlotName: 'SLOT 1 · WORLD OF FISH',
      saveScreenshotPath: 'samnmax_save.png',
      videoFilter: '4:3 CRT',
      soundHardware: 'MT-32',
      overriddenFields: {'videoFilter', 'soundHardware'},
    ),
    Game(
      id: 'tentacle',
      engineId: 'scumm',
      title: 'Day of the Tentacle',
      path: r'C:\Games\Tentacle',
      platform: 'DOS',
      extra: 'CD',
    ),
    Game(
      id: 'lure',
      engineId: 'lure',
      title: 'Lure of the Temptress',
      path: r'C:\Games\Lure',
      platform: 'DOS',
      extra: 'VGA',
      guiOptions: 'sndNoSpeech vga lang_English plat_dos',
    ),
  ];

  testWidgets(
      'Mobile Portrait (<640px) renders Color-Spine Library Shelf and opens Mobile Game Box View',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    await tester.pumpWidget(
      const MaterialApp(
        home: StammVMApp(initialGames: testGames),
      ),
    );
    await tester.pumpAndSettle();

    // Verify Library Shelf header & cards (decluttered: no filter chips or row junk labels)
    expect(find.byType(StammVMWordmark), findsOneWidget);
    expect(find.text('+ Add Game'), findsOneWidget);
    expect(find.text('Sam & Max Hit the Road'), findsOneWidget);
    expect(find.text('Day of the Tentacle'), findsOneWidget);
    expect(find.text('Lure of the Temptress'), findsOneWidget);
    expect(find.text('1 SAVE'), findsNothing);
    expect(find.text('Saved (1)'), findsNothing);

    // Tap Sam & Max to open Mobile Game Box View (with Save Polaroid)
    await tester.tap(find.text('Sam & Max Hit the Road'));
    await tester.pumpAndSettle();

    expect(find.text('← Library'), findsOneWidget);
    expect(find.text('Play'), findsOneWidget);
    expect(find.byType(PlayTriangleIcon), findsWidgets);
    expect(find.text('SLOT 1 · WORLD OF FISH'), findsOneWidget);
    expect(find.text('SYSTEM & EDITION SPECIFICATIONS'), findsNothing);
    expect(find.byKey(const ValueKey('hero_game_settings_btn')), findsOneWidget);

    // Open GameSettingsDialog and verify custom override reset button
    await tester.tap(find.byKey(const ValueKey('hero_game_settings_btn')));
    await tester.pumpAndSettle();
    expect(find.text('↺ Reset Custom'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('close_game_settings_btn')));
    await tester.pumpAndSettle();

    // Return to Color-Spine Library Shelf
    await tester.tap(find.text('← Library'));
    await tester.pumpAndSettle();
    expect(find.text('+ Add Game'), findsOneWidget);

    // Tap Lure of the Temptress (No Art + No Save + GUIO_NOSPEECH)
    await tester.tap(find.text('Lure of the Temptress'));
    await tester.pumpAndSettle();

    expect(find.text('← Library'), findsOneWidget);
    expect(find.text('Lure of the Temptress'), findsWidgets);
    expect(find.text('Subtitles Only (Floppy)'), findsNothing);
    expect(find.textContaining('GUIO_NOSPEECH'), findsNothing);
    expect(find.text('SLOT 1 · WORLD OF FISH'), findsNothing);

    // Subtitles Only (Floppy) lives inside GameSettingsDialog
    await tester.tap(find.byKey(const ValueKey('hero_game_settings_btn')));
    await tester.pumpAndSettle();
    expect(find.text('Subtitles Only (Floppy)'), findsOneWidget);
    expect(find.textContaining('GUIO_NOSPEECH'), findsNothing);
    await tester.tap(find.byKey(const ValueKey('close_game_settings_btn')));
    await tester.pumpAndSettle();
  });

  testWidgets(
      'Mobile Landscape (640..899px) renders Compact Left Rail + Big-Box Stage',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(844, 390);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    await tester.pumpWidget(
      const MaterialApp(
        home: StammVMApp(initialGames: testGames),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('3 Games'), findsNothing);
    expect(find.text('+ Add Game'), findsOneWidget);
    expect(find.text('Play'), findsOneWidget);
    expect(find.byType(PlayTriangleIcon), findsWidgets);
    expect(find.text('SYSTEM & EDITION SPECIFICATIONS'), findsNothing);
    expect(find.byKey(const ValueKey('hero_game_settings_btn')), findsOneWidget);

    // Open GameSettingsDialog at mobile landscape width and verify TOUCH MODE options
    await tester.tap(find.byKey(const ValueKey('hero_game_settings_btn')));
    await tester.pumpAndSettle();
    expect(find.text('TOUCH MODE'), findsOneWidget);
    expect(find.text('DRAG'), findsOneWidget);
    expect(find.text('DIRECT'), findsOneWidget);
  });

  testWidgets(
      'Desktop window responsive resize sweep (1280x720 -> 760x500 -> 360x720 -> 340x520) has zero overflows',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(1280, 720);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    await tester.pumpWidget(
      const StammVMWindowsRoot(
        homeOverride: StammVMWindowsMainPage(initialGames: testGames),
      ),
    );
    await tester.pumpAndSettle();

    // 1. Desktop (1280x720): Full sidebar + Detail view (permanent Neutral Dark + Bleed stage)
    expect(find.text('+ Add Game'), findsOneWidget);
    expect(find.text('Play'), findsOneWidget);
    expect(find.byType(PlayTriangleIcon), findsWidgets);
    expect(find.byKey(const ValueKey('hero_game_settings_btn')), findsOneWidget);
    expect(
      find.byKey(const ValueKey('stage_neutralBleed_samnmax')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey('neutral_stage_ambient_bleed')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey('toggle_stage_color_mode_btn')),
      findsNothing,
    );
    expect(
      find.descendant(
        of: find.byType(DesktopHeroDetailView),
        matching: find.byIcon(Icons.star_rounded),
      ),
      findsNothing,
    );

    // 2. Compact Landscape (760x500): Compact sidebar + Detail view
    tester.view.physicalSize = const Size(760, 500);
    await tester.pumpAndSettle();
    expect(find.text('3 Games'), findsNothing);
    expect(find.text('+ Add Game'), findsOneWidget);
    expect(find.text('Play'), findsOneWidget);

    // 3. Mobile Portrait (360x720): Library Shelf
    tester.view.physicalSize = const Size(360, 720);
    await tester.pumpAndSettle();
    expect(find.text('+ Add Game'), findsOneWidget);
    expect(find.text('Sam & Max Hit the Road'), findsOneWidget);

    // Open game detail in Mobile Portrait and shrink to minimum desktop width (340x520)
    await tester.tap(find.text('Sam & Max Hit the Road'));
    await tester.pumpAndSettle();
    tester.view.physicalSize = const Size(340, 520);
    await tester.pumpAndSettle();
    expect(find.text('← Library'), findsOneWidget);
    expect(find.text('Play'), findsOneWidget);

    // Return to Library and open Scanner at 340x520
    await tester.tap(find.text('← Library'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('+ Add Game'));
    await tester.pumpAndSettle();
    expect(find.text('Mass Storage Game Scanner'), findsOneWidget);
    expect(find.text('Scan Directory'), findsOneWidget);
  });
}
