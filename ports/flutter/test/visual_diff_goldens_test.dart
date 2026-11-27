import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:stammvm_mobile/models/app_settings.dart';
import 'package:stammvm_mobile/models/game.dart';
import 'package:stammvm_mobile/pages/fluent_desktop_app.dart';
import 'package:stammvm_mobile/theme/artwork_stage_palette.dart';
import 'package:stammvm_mobile/views/ingame_viewport_view.dart';
import 'package:stammvm_mobile/views/widgets/play_triangle_icon.dart';
import 'package:stammvm_mobile/views/widgets/stammvm_wordmark.dart';

void main() {
  Future<void> precacheAllImages(
    WidgetTester tester, [
    List<Game> games = const [],
  ]) async {
    await tester.pump();
    await tester.runAsync(() async {
      for (final g in games) {
        await ArtworkStagePalette.warmUpFile(
          g.heroImagePath ?? g.boxArtPath,
          fallbackId: g.id,
        );
      }
      for (final element in find.byType(Image).evaluate()) {
        final widget = element.widget as Image;
        await precacheImage(widget.image, element)
            .timeout(const Duration(milliseconds: 500), onTimeout: () {});
      }
      await Future<void>.delayed(const Duration(milliseconds: 80));
    });
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 60));
  }

  String? existingAsset(String relPath) {
    final candidates = [
      File(relPath),
      File('../../$relPath'),
    ];
    for (final f in candidates) {
      if (f.existsSync()) return f.absolute.path;
    }
    return null;
  }

  List<Game> buildRepresentativeLibrary({required int samSaveCount}) {
    final samHero = existingAsset('data/media_cache/samnmax/fanart.jpg');
    final samLogo = existingAsset('data/media_cache/samnmax/logo.png');
    final samShot1 = existingAsset('data/media_cache/samnmax/screenshot_1.jpg');
    final samShot2 = existingAsset('data/media_cache/samnmax/screenshot_2.jpg');
    final skyHero = existingAsset('data/media_cache/sky/fanart.png');
    final grimShot = existingAsset('data/media_cache/grim/screenshot_1.jpg');

    final samSnapshots = <GameSaveSnapshot>[
      GameSaveSnapshot(
        slot: 1,
        label: 'SLOT 1 · WORLD OF FISH',
        screenshotPath: samShot1,
      ),
      if (samSaveCount >= 2)
        GameSaveSnapshot(
          slot: 2,
          label: 'SLOT 2 · MYSTERY VORTEX',
          screenshotPath: samShot2 ?? samShot1,
        ),
      if (samSaveCount >= 3)
        GameSaveSnapshot(
          slot: 0,
          label: 'AUTO · BUMPUSVILLE',
          screenshotPath: samShot1,
          isAutosave: true,
        ),
    ];

    return [
      Game(
        id: 'samnmax-1',
        engineId: 'scumm',
        title: 'Sam & Max Hit the Road (CD/DOS/English)',
        path: r'C:\Games\SamNMax',
        platform: 'DOS',
        extra: 'CD',
        isFavorite: true,
        heroImagePath: samHero,
        logoImagePath: samLogo,
        saveSlotIndex: 1,
        saveSlotName: 'SLOT 1 · WORLD OF FISH',
        saveScreenshotPath: samShot1,
        saveSnapshots: samSnapshots,
        extraGuiOptions: const [
          ExtraGuiOption(
            configKey: 'original_gui',
            label: 'Enable the original GUI and Menu',
            defaultState: true,
            value: true,
          ),
        ],
      ),
      Game(
        id: 'sky',
        engineId: 'sky',
        title: 'Beneath a Steel Sky',
        path: r'C:\Games\Sky',
        platform: 'DOS',
        extra: 'CD',
        heroImagePath: skyHero,
        saveSlotIndex: 1,
        saveSlotName: 'SLOT 1 · FACTORY ROOF',
        saveSnapshots: const [
          GameSaveSnapshot(
            slot: 1,
            label: 'SLOT 1 · FACTORY ROOF',
          ),
        ],
      ),
      Game(
        id: 'grim-demo-win',
        engineId: 'grim',
        title: 'Grim Fandango (Demo/Windows/English)',
        path: r'C:\Games\GrimDemo',
        platform: 'Windows',
        extra: 'Demo',
        heroImagePath: grimShot,
      ),
      const Game(
        id: 'kq4',
        engineId: 'agi',
        title: "King's Quest IV: The Perils of Rosella",
        path: r'C:\Games\KQ4',
        platform: 'DOS',
        extra: 'Demo 1988-12-20',
      ),
    ];
  }

  testWidgets(
      'Visual Diff Goldens: Desktop 2-Save & 3-Save Polaroid Fan, StammVM Logo, Coherent Filter Chips & Crisp Play Icon',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    // 1. Desktop with 2 saves on Sam & Max (Option 1: Artwork-Sampled Deep Stage)
    final lib2 = buildRepresentativeLibrary(samSaveCount: 2);
    await tester.pumpWidget(
      StammVMWindowsRoot(
        homeOverride: StammVMWindowsMainPage(
          key: const ValueKey('main_2_saves'),
          initialGames: lib2,
        ),
      ),
    );
    await tester.pumpAndSettle();
    await precacheAllImages(tester, lib2);

    expect(find.byType(StammVMWordmark), findsOneWidget);
    expect(find.textContaining('Scumm'), findsNothing);
    expect(find.byType(PlayTriangleIcon), findsWidgets);
    expect(find.text('1 / 2 · LATEST'), findsOneWidget);
    expect(find.byKey(const ValueKey('polaroid_back_card_1')), findsOneWidget);
    expect(find.byKey(const ValueKey('polaroid_back_card_2')), findsNothing);

    // Verify decluttered drawer: filter chips, row junk labels, and stage color toggle removed
    expect(find.text('All (4)'), findsNothing);
    expect(find.text('Saved (2)'), findsNothing);
    expect(find.text('Favorites (1)'), findsNothing);
    expect(find.text('DOS (3)'), findsNothing);
    expect(find.text('Windows (1)'), findsNothing);
    expect(find.text('CD-ROM'), findsNothing);
    expect(find.text('2 SAVES'), findsNothing);
    expect(find.text('DOS · Demo'), findsNothing);
    expect(
      find.byKey(const ValueKey('toggle_stage_color_mode_btn')),
      findsNothing,
    );
    expect(
      find.byKey(const ValueKey('neutral_stage_ambient_bleed')),
      findsOneWidget,
    );

    await expectLater(
      find.byType(StammVMWindowsRoot),
      matchesGoldenFile('goldens/visual_1_desktop_2_saves_polaroid.png'),
    );

    // Select Beneath a Steel Sky on the permanent Neutral Dark + Hero Bleed stage
    await tester.tap(find.text('Beneath a Steel Sky'));
    await tester.pumpAndSettle();
    await precacheAllImages(tester, lib2);
    expect(
      find.byKey(const ValueKey('neutral_stage_ambient_bleed')),
      findsOneWidget,
    );
    await expectLater(
      find.byType(StammVMWindowsRoot),
      matchesGoldenFile('goldens/visual_1c_sky_neutral_bleed_stage.png'),
    );

    // 2. Desktop with 3 saves on Sam & Max (verifies 3-save bidirectional Polaroid fan!)
    final lib3 = buildRepresentativeLibrary(samSaveCount: 3);
    await tester.pumpWidget(
      StammVMWindowsRoot(
        homeOverride: StammVMWindowsMainPage(
          key: const ValueKey('main_3_saves'),
          initialGames: lib3,
        ),
      ),
    );
    await tester.pumpAndSettle();
    await precacheAllImages(tester, lib3);

    expect(find.text('1 / 3 · LATEST'), findsOneWidget);
    expect(find.byKey(const ValueKey('polaroid_back_card_1')), findsOneWidget);
    expect(find.byKey(const ValueKey('polaroid_back_card_2')), findsOneWidget);

    await expectLater(
      find.byType(StammVMWindowsRoot),
      matchesGoldenFile('goldens/visual_2_desktop_3_saves_polaroid.png'),
    );
  });

  testWidgets(
      'Visual Diff Goldens: Mobile Portrait Shelf, Mid-Flight Horizontal Push Slide (Zero Fade) & 2-Save Mobile Detail',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    await tester.pumpWidget(
      StammVMWindowsRoot(
        homeOverride: StammVMWindowsMainPage(
          initialGames: buildRepresentativeLibrary(samSaveCount: 2),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await precacheAllImages(tester);

    expect(find.byType(StammVMWordmark), findsOneWidget);
    expect(find.text('2 SAVES'), findsNothing);

    await expectLater(
      find.byType(StammVMWindowsRoot),
      matchesGoldenFile('goldens/visual_3_mobile_shelf.png'),
    );

    // Tap Sam & Max -> pump 100ms into 250ms horizontal slide push (no fade!)
    await tester.tap(find.text('Sam & Max Hit the Road'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    await expectLater(
      find.byType(StammVMWindowsRoot),
      matchesGoldenFile('goldens/visual_4_mobile_push_midflight.png'),
    );

    await tester.pumpAndSettle();
    await precacheAllImages(tester);
    expect(find.text('1 / 2'), findsOneWidget);
    expect(find.byKey(const ValueKey('polaroid_back_card_1')), findsOneWidget);

    await expectLater(
      find.byType(StammVMWindowsRoot),
      matchesGoldenFile('goldens/visual_5_mobile_detail_2_saves.png'),
    );

    // Swipe right on mobile detail returns to Library shelf via reverse horizontal pop
    await tester.fling(
      find.byKey(const ValueKey('mobile_box_samnmax-1')),
      const Offset(240, 0),
      900,
    );
    await tester.pumpAndSettle();
    expect(find.text('+ Add Game'), findsOneWidget);
  });

  testWidgets(
      'Visual Diff Goldens: In-Game Native Menu Pill & Clean Options Overlay',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    final samGame = buildRepresentativeLibrary(samSaveCount: 2).first;

    await tester.pumpWidget(
      MaterialApp(
        debugShowCheckedModeBanner: false,
        home: InGameViewportView(
          game: samGame,
          settings: const AppSettings(),
          onExitToLibrary: () {},
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 50));

    expect(find.text('Game Menu (F5)'), findsOneWidget);
    expect(find.text('Menu (Ctrl+F5)'), findsOneWidget);

    await expectLater(
      find.byType(InGameViewportView),
      matchesGoldenFile('goldens/visual_6_ingame_hud_pill.png'),
    );

    // Open StammVM overlay via Menu (Ctrl+F5) pill and switch to Options tab
    await tester.tap(find.byKey(const ValueKey('hud_stammvm_menu_btn')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 220));
    await tester.tap(find.text('Options'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 220));

    expect(
      find.byKey(const ValueKey('overlay_original_menu_btn')),
      findsOneWidget,
    );
    expect(find.text('Display Aspect & Filter'), findsOneWidget);
    expect(find.text('Music Volume: 75%'), findsOneWidget);
    expect(find.text('Skip Cutscene (Esc)'), findsNothing);
    expect(find.text('Send Spacebar'), findsNothing);

    await expectLater(
      find.byType(InGameViewportView),
      matchesGoldenFile('goldens/visual_7_ingame_clean_options.png'),
    );
  });
}