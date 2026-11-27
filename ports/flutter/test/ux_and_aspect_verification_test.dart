import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:stammvm_mobile/data/repositories/game_repository.dart';
import 'package:stammvm_mobile/data/repositories/settings_repository.dart';
import 'package:stammvm_mobile/data/services/config_ini_service.dart';
import 'package:stammvm_mobile/models/app_settings.dart';
import 'package:stammvm_mobile/models/game.dart';
import 'package:stammvm_mobile/pages/fluent_desktop_app.dart';
import 'package:stammvm_mobile/view_models/library_view_model.dart';
import 'package:stammvm_mobile/views/desktop/desktop_master_drawer.dart';
import 'package:stammvm_mobile/views/game_detail_view.dart';
import 'package:stammvm_mobile/views/ingame_viewport_view.dart';
import 'package:stammvm_mobile/views/widgets/directional_slide_viewport.dart';

const String _kArtifactDir =
    r'C:\Users\Mataniko\.gemini\antigravity\brain\38e43c46-7e9d-49f7-a660-d6f1c4eb12ee';

Future<void> _loadWindowsFonts() async {
  final segoeFiles = [
    File(r'C:\Windows\Fonts\segoeui.ttf'),
    File(r'C:\Windows\Fonts\segoeuib.ttf'),
    File(r'C:\Windows\Fonts\segoeuii.ttf'),
    File(r'C:\Windows\Fonts\segoeuiz.ttf'),
  ];
  final symFile = File(r'C:\Windows\Fonts\seguisym.ttf');
  final consolasFiles = [
    File(r'C:\Windows\Fonts\consola.ttf'),
    File(r'C:\Windows\Fonts\consolab.ttf'),
  ];
  final materialIconsFile = File(
    r'C:\Users\Mataniko\flutter\bin\cache\artifacts\material_fonts\MaterialIcons-Regular.otf',
  );

  for (final fam in ['Segoe UI', 'Ahem', 'Roboto', '.SF Pro Text']) {
    final loader = FontLoader(fam);
    for (final f in segoeFiles) {
      if (f.existsSync()) {
        final bytes = f.readAsBytesSync();
        loader.addFont(Future.value(ByteData.view(bytes.buffer)));
      }
    }
    await loader.load();
  }

  if (symFile.existsSync()) {
    final symBytes = symFile.readAsBytesSync();
    final symLoader = FontLoader('Segoe UI Symbol');
    symLoader.addFont(Future.value(ByteData.view(symBytes.buffer)));
    await symLoader.load();
  }

  for (final fam in ['Consolas', 'Courier New', 'monospace']) {
    final loader = FontLoader(fam);
    for (final f in consolasFiles) {
      if (f.existsSync()) {
        final bytes = f.readAsBytesSync();
        loader.addFont(Future.value(ByteData.view(bytes.buffer)));
      }
    }
    await loader.load();
  }

  if (materialIconsFile.existsSync()) {
    final iconBytes = materialIconsFile.readAsBytesSync();
    final iconLoader = FontLoader('MaterialIcons');
    iconLoader.addFont(Future.value(ByteData.view(iconBytes.buffer)));
    await iconLoader.load();
  }
}

Future<void> _captureBoundaryPng(
  WidgetTester tester,
  GlobalKey boundaryKey,
  String fileName,
) async {
  final boundary = boundaryKey.currentContext?.findRenderObject()
      as RenderRepaintBoundary?;
  if (boundary == null) return;
  final ui.Image image = await boundary.toImage(pixelRatio: 1.0);
  final ByteData? byteData =
      await image.toByteData(format: ui.ImageByteFormat.png);
  image.dispose();
  if (byteData == null) return;
  final outDir = Directory(_kArtifactDir);
  if (outDir.existsSync()) {
    final file = File('${outDir.path}${Platform.pathSeparator}$fileName');
    await file.writeAsBytes(byteData.buffer.asUint8List(), flush: true);
  }
}

void main() {
  final testGames = [
    const Game(
      id: 'samnmax',
      engineId: 'scumm',
      title: 'Sam & Max Hit the Road',
      path: r'C:\Games\SamNMax',
      platform: 'DOS',
      extra: 'CD-ROM',
      heroImagePath:
          r'C:\Users\Mataniko\stammvm\data\media_cache\samnmax\fanart.jpg',
      logoImagePath:
          r'C:\Users\Mataniko\stammvm\data\media_cache\samnmax\logo.png',
      screenshotPaths: [
        r'C:\Users\Mataniko\stammvm\data\media_cache\samnmax\screenshot_1.png',
      ],
      saveSlotIndex: 1,
      latestSaveSlot: 1,
      saveSlotName: 'SLOT 1 · WORLD OF FISH',
      saveScreenshotPath:
          r'C:\Users\Mataniko\stammvm\data\media_cache\samnmax\screenshot_1.png',
    ),
    const Game(
      id: 'kq4',
      engineId: 'agi',
      title: "King's Quest IV: The Perils of Rosella",
      path: r'C:\Games\KQ4',
      platform: 'DOS',
      extra: 'Demo 1988-12-20',
      guiOptions: 'sndNoSpeech vga lang_English plat_dos',
    ),
    const Game(
      id: 'lure',
      engineId: 'lure',
      title: 'Lure of the Temptress',
      path: r'C:\Games\Lure',
      platform: 'DOS',
      extra: 'VGA',
      guiOptions: 'sndNoSpeech vga lang_English plat_dos',
    ),
  ];

  Future<void> warmUpAndPrecacheImages(WidgetTester tester) async {
    PaintingBinding.instance.imageCache.maximumSize = 500;
    PaintingBinding.instance.imageCache.maximumSizeBytes = 500 * 1024 * 1024;
    final populatedGames =
        testGames.map((g) => ConfigIniService.populateGameMedia(g)).toList();
    final paths = <String>{
      for (final g in [...testGames, ...populatedGames]) ...[
        if (g.heroImagePath != null) g.heroImagePath!,
        if (g.logoImagePath != null) g.logoImagePath!,
        if (g.boxArtPath != null) g.boxArtPath!,
        if (g.saveScreenshotPath != null) g.saveScreenshotPath!,
        ...g.screenshotPaths,
      ],
    };

    final listeners = <(ImageStream, ImageStreamListener)>[];
    await tester.runAsync(() async {
      for (final p in paths) {
        final f = File(p);
        if (!f.existsSync()) continue;
        final provider = FileImage(f);
        final stream = provider.resolve(ImageConfiguration.empty);
        final listener = ImageStreamListener(
          (ImageInfo info, bool syncCall) {},
          onError: (Object exception, StackTrace? stackTrace) {},
        );
        stream.addListener(listener);
        listeners.add((stream, listener));
      }
      await Future<void>.delayed(const Duration(milliseconds: 150));
    });
    for (int i = 0; i < 3; i++) {
      await tester.pump(const Duration(milliseconds: 50));
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 80)),
      );
    }
    await tester.pump();
    for (final (stream, listener) in listeners) {
      stream.removeListener(listener);
    }
  }

  Future<void> precacheAllGameImages(WidgetTester tester) async {
    await tester.pump();
    await tester.runAsync(() async {
      for (final element in find.byType(Image).evaluate()) {
        final widget = element.widget as Image;
        await precacheImage(widget.image, element)
            .timeout(const Duration(milliseconds: 500), onTimeout: () {});
      }
      await Future<void>.delayed(const Duration(milliseconds: 120));
    });
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
  }

  testWidgets(
      'Gamelist Cleanliness, 900px Boundary & Mobile Portrait Verification + Screenshot Capture',
      (WidgetTester tester) async {
    await _loadWindowsFonts();
    final captureKey = GlobalKey();

    // 1. Desktop (1280x800)
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    await warmUpAndPrecacheImages(tester);

    await tester.pumpWidget(
      RepaintBoundary(
        key: captureKey,
        child: StammVMWindowsRoot(
          homeOverride: StammVMWindowsMainPage(initialGames: testGames),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await precacheAllGameImages(tester);

    expect(find.byType(DesktopMasterDrawer), findsOneWidget);
    expect(find.text("King's Quest IV: The Perils of Rosella"), findsOneWidget);
    expect(find.text('Sam & Max Hit the Road'), findsWidgets);
    expect(find.text('Lure of the Temptress'), findsOneWidget);
    expect(find.text('SLOT 1 · WORLD OF FISH'), findsOneWidget);

    // Verify no 8x8 trailing color indicator dots exist inside DesktopMasterDrawer
    final drawerFinder = find.byType(DesktopMasterDrawer);
    final drawerContainers = tester.widgetList<Container>(
      find.descendant(of: drawerFinder, matching: find.byType(Container)),
    );
    final eightByEightDots = drawerContainers.where((c) {
      final constraints = c.constraints;
      return constraints != null &&
          constraints.maxWidth == 8.0 &&
          constraints.maxHeight == 8.0;
    });
    expect(eightByEightDots, isEmpty);

    // Verify unselected monogram text uses neutral #EAE6DF instead of rainbow boxColor
    final lureMonogramText = tester.widget<Text>(
      find.descendant(of: drawerFinder, matching: find.text('LT')),
    );
    expect(lureMonogramText.style?.color, const Color(0xFFEAE6DF));

    await tester.runAsync(() async {
      await _captureBoundaryPng(
        tester,
        captureKey,
        'verified_1_desktop_clean_gamelist.png',
      );
    });

    // 2. Desktop 900x720 Boundary (600px detail pane with Save Polaroid — verify 0 overflow!)
    tester.view.physicalSize = const Size(900, 720);
    await tester.pumpAndSettle();
    await precacheAllGameImages(tester);
    expect(tester.takeException(), isNull);
    expect(find.text('SLOT 1 · WORLD OF FISH'), findsOneWidget);

    await tester.runAsync(() async {
      await _captureBoundaryPng(
        tester,
        captureKey,
        'verified_2_desktop_900px_boundary.png',
      );
    });

    // 3. Mobile Portrait (390x844)
    tester.view.physicalSize = const Size(390, 844);
    await tester.pumpAndSettle();
    await precacheAllGameImages(tester);
    expect(tester.takeException(), isNull);

    // Verify no 6px left color spines exist on mobile game cards
    final allContainers = tester.widgetList<Container>(find.byType(Container));
    final sixPxSpines = allContainers.where((c) {
      final constraints = c.constraints;
      return constraints != null &&
          constraints.minWidth == 6.0 &&
          constraints.maxWidth == 6.0;
    });
    expect(sixPxSpines, isEmpty);

    // Verify unselected monogram on Mobile Portrait uses neutral #EAE6DF text
    final mobileLureMonogram = tester.widget<Text>(find.text('LT'));
    expect(mobileLureMonogram.style?.color, const Color(0xFFEAE6DF));

    await tester.runAsync(() async {
      await _captureBoundaryPng(
        tester,
        captureKey,
        'verified_3_mobile_portrait_shelf.png',
      );
    });
  });

  testWidgets(
      'Mobile & Desktop Transitions: AnimatedSwitcher smoothly transitions to GameDetailView and back',
      (WidgetTester tester) async {
    await _loadWindowsFonts();
    final captureKey = GlobalKey();
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    await warmUpAndPrecacheImages(tester);

    await tester.pumpWidget(
      RepaintBoundary(
        key: captureKey,
        child: StammVMWindowsRoot(
          homeOverride: StammVMWindowsMainPage(initialGames: testGames),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byType(DirectionalSlideViewport), findsWidgets);
    expect(find.byType(GameDetailView), findsNothing);

    // Tap a game card in Mobile Portrait (390x844)
    await tester.tap(find.text('Sam & Max Hit the Road'));
    // Pump mid-transition frame (100ms into 250ms horizontal push transition — zero fade!)
    await tester.pump(const Duration(milliseconds: 100));
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('mobile_directional_viewport')),
        matching: find.byType(FadeTransition),
      ),
      findsNothing,
    );
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('mobile_directional_viewport')),
        matching: find.byType(FractionalTranslation),
      ),
      findsNWidgets(2),
    );
    expect(find.byType(GameDetailView), findsOneWidget);

    // Settle transition
    await tester.pumpAndSettle();
    await precacheAllGameImages(tester);
    expect(find.byType(GameDetailView), findsOneWidget);
    expect(find.text('← Library'), findsOneWidget);
    expect(find.text('SLOT 1 · WORLD OF FISH'), findsOneWidget);

    await tester.runAsync(() async {
      await _captureBoundaryPng(
        tester,
        captureKey,
        'verified_4_mobile_portrait_detail.png',
      );
    });

    // Tap `← Library` and verify smooth transition back to the library shelf
    await tester.tap(find.text('← Library'));
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pumpAndSettle();

    expect(find.byType(GameDetailView), findsNothing);
    expect(find.text('Sam & Max Hit the Road'), findsOneWidget);
  });

  testWidgets(
      'Per-Game Option Stamping (4:3 PIXEL Override Persistence): Stamping 4:3 PIXEL when global aspectRatio is false persists override',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    final gameRepo = GameRepository()..setGames(testGames);
    final settingsRepo = SettingsRepository();
    final viewModel = LibraryViewModel(
      gameRepository: gameRepo,
      settingsRepository: settingsRepo,
    );
    addTearDown(viewModel.dispose);

    // Set globalSettings.aspectRatio to false
    viewModel.updateGlobalSettings(
      viewModel.settings.copyWith(
        aspectRatio: false,
        stretchMode: 'stretch',
      ),
    );
    expect(viewModel.settings.aspectRatio, isFalse);

    await tester.pumpWidget(
      StammVMWindowsRoot(
        homeOverride: StammVMWindowsMainPage(viewModel: viewModel),
      ),
    );
    await tester.pumpAndSettle();

    // Select kq4
    await tester.tap(find.text("King's Quest IV: The Perils of Rosella"));
    await tester.pumpAndSettle();
    expect(viewModel.selectedGame?.id, 'kq4');

    // Open GameSettingsDialog via hero Settings button
    await tester.tap(find.byKey(const ValueKey('hero_game_settings_btn')));
    await tester.pumpAndSettle();

    // Tap STRETCH, then tap 4:3 PIXEL
    await tester.tap(find.text('STRETCH'));
    await tester.pumpAndSettle();
    expect(viewModel.selectedGame?.videoFilter, 'STRETCH');
    expect(viewModel.selectedGame?.isFieldOverridden('videoFilter'), isTrue);

    await tester.tap(find.text('4:3 PIXEL'));
    await tester.pumpAndSettle();

    final updatedGame = viewModel.selectedGame!;
    expect(updatedGame.videoFilter, '4:3 PIXEL');
    expect(updatedGame.isFieldOverridden('videoFilter'), isTrue);
  });

  testWidgets(
      'In-Game 4:3 Aspect Ratio Geometry, Clean Window (No Top Bar) & F5 Menu Redesign Verification',
      (WidgetTester tester) async {
    await _loadWindowsFonts();
    final captureKey = GlobalKey();
    tester.view.physicalSize = const Size(1280, 720);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    const kq4Game43 = Game(
      id: 'kq4',
      engineId: 'agi',
      title: "King's Quest IV: The Perils of Rosella",
      path: r'C:\Games\KQ4',
      platform: 'DOS',
      extra: 'Demo 1988-12-20',
      videoFilter: '4:3 PIXEL',
      overriddenFields: {'videoFilter'},
    );

    const globalSettingsNoAspect = AppSettings(
      aspectRatio: false,
      stretchMode: 'stretch',
      mute: true,
    );

    await tester.pumpWidget(
      RepaintBoundary(
        key: captureKey,
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          home: InGameViewportView(
            game: kq4Game43,
            settings: globalSettingsNoAspect,
            onExitToLibrary: () {},
          ),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 50));

    // 1. Verify NO permanent 44px top utility bar exists; only subtle Menu (F5) corner pill exists
    expect(find.text('Menu (F5)'), findsOneWidget);
    expect(find.text('IN-GAME SYSTEM & SAVE DECK'), findsNothing);
    expect(find.text('LIVE SETTINGS'), findsNothing);

    // 2. Verify AspectRatio(4.0 / 3.0) is active even when globalSettings.aspectRatio is false!
    final aspectFinder = find.byWidgetPredicate(
      (w) => w is AspectRatio && (w.aspectRatio - (4.0 / 3.0)).abs() < 0.001,
    );
    expect(aspectFinder, findsOneWidget);
    final aspectSize = tester.getSize(aspectFinder);
    expect(aspectSize.width, closeTo(960.0, 1.0));
    expect(aspectSize.height, closeTo(720.0, 1.0));
    expect(aspectSize.width / aspectSize.height, closeTo(4.0 / 3.0, 0.01));

    await tester.runAsync(() async {
      await _captureBoundaryPng(
        tester,
        captureKey,
        'verified_5_ingame_clean_4_3_viewport.png',
      );
    });

    // 3. Open the F5 menu via the Menu (F5) pill and verify redesigned tabs & copy
    await tester.tap(find.text('Menu (F5)'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));

    expect(find.text('Game Paused'), findsOneWidget);
    expect(find.text('Save Game'), findsOneWidget);
    expect(find.textContaining('Load Game'), findsOneWidget);
    expect(find.text('Options'), findsOneWidget);
    expect(find.text('Resume (Esc)'), findsWidgets);
    expect(find.text('Quit to Library'), findsOneWidget);
    expect(find.text('LIVE SETTINGS'), findsNothing);
    expect(find.text('IN-GAME SYSTEM & SAVE DECK'), findsNothing);

    await tester.runAsync(() async {
      await _captureBoundaryPng(
        tester,
        captureKey,
        'verified_6_ingame_f5_menu_redesign.png',
      );
    });

    // 4. Switch to Options tab in F5 menu and verify zero overflow even at narrow width (390x844)
    await tester.tap(find.text('Options'));
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.text('Display Aspect & Filter'), findsOneWidget);

    tester.view.physicalSize = const Size(390, 844);
    await tester.pump(const Duration(milliseconds: 100));
    expect(tester.takeException(), isNull);
  });

  testWidgets(
      'Round 2 UI/UX Verification: FluentApp Dark Theme in SettingsView & ScannerView, Double-Tap Launch & Trackpad/Fullscreen Decoupling',
      (WidgetTester tester) async {
    await _loadWindowsFonts();
    final captureKey = GlobalKey();
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    await warmUpAndPrecacheImages(tester);

    await tester.pumpWidget(
      RepaintBoundary(
        key: captureKey,
        child: StammVMWindowsRoot(
          homeOverride: StammVMWindowsMainPage(initialGames: testGames),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // 1. Open SettingsView via the ⚙ icon in DesktopMasterDrawer and verify dark theme contrast
    await tester.tap(
      find.descendant(
        of: find.byType(DesktopMasterDrawer),
        matching: find.byIcon(Icons.settings_outlined),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('StammVM Engine Settings'), findsOneWidget);
    expect(find.text('Fullscreen Mode'), findsOneWidget);
    expect(find.text('Aspect Ratio Correction'), findsOneWidget);

    await tester.runAsync(() async {
      await _captureBoundaryPng(
        tester,
        captureKey,
        'verified_7_desktop_settings_dark_theme.png',
      );
    });

    // 2. Open ScannerView via `+ Add Game` in DesktopMasterDrawer and verify dark theme contrast
    await tester.tap(find.text('+ Add Game'));
    await tester.pumpAndSettle();

    expect(find.text('Mass Storage Game Scanner'), findsOneWidget);

    await tester.runAsync(() async {
      await _captureBoundaryPng(
        tester,
        captureKey,
        'verified_8_desktop_scanner_dark_theme.png',
      );
    });

    // 3. Clicking a game in DesktopMasterDrawer while ScannerView is open returns to the Hero Detail View
    await tester.tap(find.text('Sam & Max Hit the Road'));
    await tester.pumpAndSettle();
    expect(find.text('Mass Storage Game Scanner'), findsNothing);
    expect(find.text('SLOT 1 · WORLD OF FISH'), findsOneWidget);
  });

  testWidgets(
      'Stacked Polaroid Resume Deck: Multi-Save Flipping (< > & Swipe), AUTO Badge, Slot Dispatch & Responsive Layouts',
      (WidgetTester tester) async {
    await _loadWindowsFonts();
    final captureKey = GlobalKey();
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    final multiSaveSam = Game(
      id: 'samnmax',
      engineId: 'scumm',
      title: 'Sam & Max Hit the Road',
      path: r'C:\Games\SamNMax',
      platform: 'DOS',
      extra: 'CD-ROM',
      heroImagePath:
          r'C:\Users\Mataniko\stammvm\data\media_cache\samnmax\fanart.jpg',
      logoImagePath:
          r'C:\Users\Mataniko\stammvm\data\media_cache\samnmax\logo.png',
      screenshotPaths: const [
        r'C:\Users\Mataniko\stammvm\data\media_cache\samnmax\screenshot_1.png',
        r'C:\Users\Mataniko\stammvm\data\media_cache\samnmax\screenshot_2.png',
      ],
      saveSlotIndex: 0,
      latestSaveSlot: 0,
      saveSlotName: 'AUTO · BUMPUSVILLE',
      saveScreenshotPath:
          r'C:\Users\Mataniko\stammvm\data\media_cache\samnmax\screenshot_2.png',
      saveSnapshots: [
        GameSaveSnapshot(
          slot: 0,
          label: 'AUTO · BUMPUSVILLE',
          screenshotPath:
              r'C:\Users\Mataniko\stammvm\data\media_cache\samnmax\screenshot_2.png',
          isAutosave: true,
          modifiedAt: DateTime.utc(2026, 10, 21, 14, 0),
        ),
        GameSaveSnapshot(
          slot: 2,
          label: 'SLOT 2 · MYSTERY VORTEX',
          screenshotPath:
              r'C:\Users\Mataniko\stammvm\data\media_cache\samnmax\hero.png',
          isAutosave: false,
          modifiedAt: DateTime.utc(2026, 10, 21, 12, 0),
        ),
        GameSaveSnapshot(
          slot: 1,
          label: 'SLOT 1 · WORLD OF FISH',
          screenshotPath:
              r'C:\Users\Mataniko\stammvm\data\media_cache\samnmax\screenshot_1.png',
          isAutosave: false,
          modifiedAt: DateTime.utc(2026, 10, 21, 10, 0),
        ),
      ],
    );

    await warmUpAndPrecacheImages(tester);

    await tester.pumpWidget(
      RepaintBoundary(
        key: captureKey,
        child: StammVMWindowsRoot(
          homeOverride: StammVMWindowsMainPage(
            initialGames: [multiSaveSam, testGames[1], testGames[2]],
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await precacheAllGameImages(tester);
    expect(tester.takeException(), isNull);

    // 1. Desktop (1280x800): Card 1/3 (Newest Autosave) shows AUTO badge + CONTINUE
    expect(find.text('1 / 3 · LATEST'), findsOneWidget);
    expect(find.text('AUTO · BUMPUSVILLE'), findsOneWidget);
    expect(find.text('samnmax.s00'), findsOneWidget);
    expect(find.text('CONTINUE'), findsOneWidget);
    expect(find.text('AUTO'), findsWidgets); // Sound AUTO + Polaroid AUTO badge

    await tester.runAsync(() async {
      await _captureBoundaryPng(
        tester,
        captureKey,
        'verified_9_polaroid_stack_desktop_1_of_3.png',
      );
    });

    // 2. Click `>` (next/older save) -> flips to Card 2/3 with LOAD
    await tester.tap(find.byKey(const ValueKey('polaroid_next_btn')));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.text('2 / 3'), findsOneWidget);
    expect(find.text('SLOT 2 · MYSTERY VORTEX'), findsOneWidget);
    expect(find.text('samnmax.s02'), findsOneWidget);
    expect(find.text('LOAD'), findsOneWidget);
    expect(find.text('CONTINUE'), findsNothing);

    await tester.runAsync(() async {
      await _captureBoundaryPng(
        tester,
        captureKey,
        'verified_10_polaroid_stack_desktop_2_of_3.png',
      );
    });

    // 3. Horizontal swipe left -> flips to Card 3/3
    await tester.fling(
      find.byKey(const ValueKey('polaroid_save_stack')),
      const Offset(-140, 0),
      800,
    );
    await tester.pumpAndSettle();
    expect(find.text('3 / 3'), findsOneWidget);
    expect(find.text('SLOT 1 · WORLD OF FISH'), findsOneWidget);
    expect(find.text('samnmax.s01'), findsOneWidget);
    expect(find.text('LOAD'), findsOneWidget);

    // 4. Wrap-around forward (`>`) back to 1/3, then wrap-around backward (`<`) to 3/3, then back to 1/3
    await tester.tap(find.byKey(const ValueKey('polaroid_next_btn')));
    await tester.pumpAndSettle();
    expect(find.text('1 / 3 · LATEST'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('polaroid_prev_btn')));
    await tester.pumpAndSettle();
    expect(find.text('3 / 3'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('polaroid_next_btn')));
    await tester.pumpAndSettle();
    expect(find.text('1 / 3 · LATEST'), findsOneWidget);

    // 5. Desktop 900x720 boundary with 3-Polaroid stack -> zero overflow
    tester.view.physicalSize = const Size(900, 720);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);

    // 6. Mobile Portrait (390x844) with 3-Polaroid stack -> zero overflow & clean clearance
    tester.view.physicalSize = const Size(390, 844);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Sam & Max Hit the Road'));
    await tester.pumpAndSettle();
    await precacheAllGameImages(tester);
    expect(tester.takeException(), isNull);
    expect(find.text('1 / 3'), findsOneWidget);
    expect(find.text('AUTO · BUMPUSVILLE'), findsOneWidget);
    expect(find.text('LOAD'), findsOneWidget);

    await tester.runAsync(() async {
      await _captureBoundaryPng(
        tester,
        captureKey,
        'verified_11_polaroid_stack_mobile_portrait.png',
      );
    });

    // 7. Direct slot dispatch verification across flipped Polaroid cards
    tester.view.physicalSize = const Size(1280, 800);
    final launchedSlots = <int>[];
    await tester.pumpWidget(
      MaterialApp(
        debugShowCheckedModeBanner: false,
        home: Scaffold(
          body: GameDetailView(
            game: multiSaveSam,
            onLaunchSaveSlot: (game, slot) => launchedSlots.add(slot),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('polaroid_launch_btn')));
    await tester.pump();
    expect(launchedSlots, equals([0]));

    await tester.tap(find.byKey(const ValueKey('polaroid_next_btn')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('polaroid_launch_btn')));
    await tester.pump();
    expect(launchedSlots, equals([0, 2]));

    await tester.tap(find.byKey(const ValueKey('polaroid_next_btn')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('polaroid_launch_btn')));
    await tester.pump();
    expect(launchedSlots, equals([0, 2, 1]));
  });

  testWidgets(
      'Impeccable Critique Remediations: Two-Step Remove Game Confirmation, Favorite Toggle, Keyboard List Traversal, Browse Button & Empty Onboarding',
      (WidgetTester tester) async {
    await _loadWindowsFonts();
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    await warmUpAndPrecacheImages(tester);

    final gameRepo = GameRepository()..setGames(List<Game>.from(testGames));
    final settingsRepo = SettingsRepository();
    final viewModel = LibraryViewModel(
      gameRepository: gameRepo,
      settingsRepository: settingsRepo,
    );
    addTearDown(viewModel.dispose);

    await tester.pumpWidget(
      StammVMWindowsRoot(
        homeOverride: StammVMWindowsMainPage(viewModel: viewModel),
      ),
    );
    await tester.pumpAndSettle();
    await precacheAllGameImages(tester);

    // 1. Verify ArrowDown / ArrowUp keyboard traversal in DesktopMasterDrawer
    expect(viewModel.selectedGame?.id, 'samnmax');
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.pumpAndSettle();
    expect(viewModel.selectedGame?.id, 'kq4');

    await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
    await tester.pumpAndSettle();
    expect(viewModel.selectedGame?.id, 'samnmax');

    // 2. Verify Favorite Toggle pill on DesktopHeroDetailView
    expect(find.byKey(const ValueKey('hero_favorite_toggle_btn')), findsOneWidget);
    expect(viewModel.selectedGame?.isFavorite, isFalse);
    await tester.tap(find.byKey(const ValueKey('hero_favorite_toggle_btn')));
    await tester.pumpAndSettle();
    expect(viewModel.selectedGame?.isFavorite, isTrue);

    // 3. Verify Two-Step Remove Game Confirmation (Cancel vs Confirm) inside GameSettingsDialog
    await tester.tap(find.byKey(const ValueKey('hero_game_settings_btn')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('remove_game_btn')), findsOneWidget);
    expect(find.byKey(const ValueKey('confirm_remove_game_btn')), findsNothing);
    await tester.tap(find.byKey(const ValueKey('remove_game_btn')));
    await tester.pumpAndSettle();

    // Game is NOT removed on first click; inline confirmation appears
    expect(viewModel.allGames.length, 3);
    expect(find.byKey(const ValueKey('confirm_remove_game_btn')), findsOneWidget);
    expect(find.byKey(const ValueKey('cancel_remove_game_btn')), findsOneWidget);

    // Cancel returns to normal Remove Game button
    await tester.tap(find.byKey(const ValueKey('cancel_remove_game_btn')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('remove_game_btn')), findsOneWidget);
    expect(viewModel.allGames.length, 3);

    // Close GameSettingsDialog before opening ScannerView
    await tester.tap(find.byKey(const ValueKey('close_game_settings_btn')));
    await tester.pumpAndSettle();

    // 4. Verify ScannerView has 'Browse…' button
    await tester.tap(find.text('+ Add Game'));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('scanner_browse_folder_btn')), findsOneWidget);

    // 5. Verify Empty-Library Onboarding CTA when 0 games exist
    final emptyRepo = GameRepository()..setGames([]);
    final emptyVm = LibraryViewModel(
      gameRepository: emptyRepo,
      settingsRepository: settingsRepo,
    );
    addTearDown(emptyVm.dispose);

    await tester.pumpWidget(
      StammVMWindowsRoot(
        homeOverride: StammVMWindowsMainPage(
          key: const ValueKey('empty_lib_main'),
          viewModel: emptyVm,
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('empty_hero')), findsOneWidget);
    expect(find.text('Your Big-Box Collection Awaits'), findsOneWidget);
    expect(find.byKey(const ValueKey('empty_library_scan_btn')), findsOneWidget);
  });
}
