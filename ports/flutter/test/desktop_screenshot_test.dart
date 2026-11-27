import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:stammvm_mobile/data/services/config_ini_service.dart';
import 'package:stammvm_mobile/models/game.dart';
import 'package:stammvm_mobile/pages/fluent_desktop_app.dart';

void main() {
  Future<void> loadFonts() async {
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

  const outDir = 'goldens';

  const testGames = [
    Game(
      id: 'queen',
      engineId: 'queen',
      title: 'Flight of the Amazon Queen',
      path: r'C:\Games\Queen',
      platform: 'DOS',
      extra: 'CD-ROM',
      releaseYear: '1995',
      developer: 'Interactive Binary Illusions',
      heroImagePath:
          r'C:\Users\Mataniko\stammvm\data\media_cache\queen\fanart.jpg',
      logoImagePath:
          r'C:\Users\Mataniko\stammvm\data\media_cache\queen\logo.png',
      screenshotPaths: [
        r'C:\Users\Mataniko\stammvm\data\media_cache\queen\screenshot_1.png',
      ],
      saveSlotName: 'SLOT 1 · RIO HOTEL',
      saveScreenshotPath:
          r'C:\Users\Mataniko\stammvm\data\media_cache\queen\screenshot_1.png',
    ),
    Game(
      id: 'sky',
      engineId: 'sky',
      title: 'Beneath a Steel Sky',
      path: r'C:\Games\Sky',
      platform: 'DOS',
      extra: 'CD-ROM',
      releaseYear: '1994',
      developer: 'Revolution Software',
      heroImagePath:
          r'C:\Users\Mataniko\stammvm\data\media_cache\sky\fanart.jpg',
      logoImagePath: r'C:\Users\Mataniko\stammvm\data\media_cache\sky\logo.png',
      screenshotPaths: [
        r'C:\Users\Mataniko\stammvm\data\media_cache\sky\screenshot_2.png',
      ],
      saveSlotName: 'SLOT 2 · FACTORY',
      saveScreenshotPath:
          r'C:\Users\Mataniko\stammvm\data\media_cache\sky\screenshot_2.png',
    ),
    Game(
      id: 'tentacle',
      engineId: 'scumm',
      title: 'Day of the Tentacle',
      path: r'C:\Games\Tentacle',
      platform: 'DOS',
      extra: 'CD-ROM',
      releaseYear: '1993',
      developer: 'LucasArts',
      isFavorite: true,
      heroImagePath:
          r'C:\Users\Mataniko\stammvm\data\media_cache\tentacle\fanart.jpg',
      logoImagePath:
          r'C:\Users\Mataniko\stammvm\data\media_cache\tentacle\logo.png',
      screenshotPaths: [
        r'C:\Users\Mataniko\stammvm\data\media_cache\tentacle\header.jpg',
      ],
    ),
    Game(
      id: 'samnmax',
      engineId: 'scumm',
      title: 'Sam & Max Hit the Road',
      path: r'C:\Games\SamNMax',
      platform: 'DOS',
      extra: 'CD-ROM',
      releaseYear: '1993',
      developer: 'LucasArts',
      isFavorite: true,
      heroImagePath:
          r'C:\Users\Mataniko\stammvm\data\media_cache\samnmax\fanart.jpg',
      logoImagePath:
          r'C:\Users\Mataniko\stammvm\data\media_cache\samnmax\logo.png',
      screenshotPaths: [
        r'C:\Users\Mataniko\stammvm\data\media_cache\samnmax\screenshot_1.png',
      ],
      saveSlotName: 'SLOT 1 · WORLD OF FISH',
      saveScreenshotPath:
          r'C:\Users\Mataniko\stammvm\data\media_cache\samnmax\screenshot_1.png',
      videoFilter: '4:3 CRT',
      soundHardware: 'MT-32',
      overriddenFields: {'videoFilter', 'soundHardware'},
    ),
    Game(
      id: 'monkey',
      engineId: 'scumm',
      title: 'The Secret of Monkey Island',
      path: r'C:\Games\Monkey',
      platform: 'DOS',
      extra: 'VGA',
      releaseYear: '1990',
      developer: 'LucasArts',
      heroImagePath:
          r'C:\Users\Mataniko\stammvm\data\media_cache\monkey\hero.png',
      screenshotPaths: [
        r'C:\Users\Mataniko\stammvm\data\media_cache\monkey\screenshot_1.png',
      ],
    ),
    Game(
      id: 'ft',
      engineId: 'scumm',
      title: 'Full Throttle',
      path: r'C:\Games\FT',
      platform: 'DOS',
      extra: 'CD-ROM',
      releaseYear: '1995',
      developer: 'LucasArts',
      heroImagePath:
          r'C:\Users\Mataniko\stammvm\data\media_cache\ft\fanart.jpg',
      logoImagePath: r'C:\Users\Mataniko\stammvm\data\media_cache\ft\logo.png',
      screenshotPaths: [
        r'C:\Users\Mataniko\stammvm\data\media_cache\ft\screenshot_1.png',
      ],
    ),
    Game(
      id: 'grim',
      engineId: 'grim',
      title: 'Grim Fandango',
      path: r'C:\Games\Grim',
      platform: 'Windows',
      extra: 'CD',
      releaseYear: '1998',
      developer: 'LucasArts',
      heroImagePath:
          r'C:\Users\Mataniko\stammvm\data\media_cache\grim\fanart.jpg',
      logoImagePath:
          r'C:\Users\Mataniko\stammvm\data\media_cache\grim\logo.png',
      screenshotPaths: [
        r'C:\Users\Mataniko\stammvm\data\media_cache\grim\screenshot_1.png',
      ],
    ),
    Game(
      id: 'lure',
      engineId: 'lure',
      title: 'Lure of the Temptress',
      path: r'C:\Games\Lure',
      platform: 'DOS',
      extra: 'VGA',
      guiOptions: 'sndNoSpeech vga lang_English plat_dos',
      releaseYear: '1992',
      developer: 'Revolution Software',
    ),
  ];

  Future<void> warmUpImageCache(WidgetTester tester) async {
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
    for (int i = 0; i < 4; i++) {
      await tester.pump(const Duration(milliseconds: 50));
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 100)),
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
      await Future<void>.delayed(const Duration(milliseconds: 150));
    });
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
  }

  testWidgets('Desktop 1440x900 Screenshots (With Save, No Save, No Art)',
      (WidgetTester tester) async {
    await loadFonts();
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    await warmUpImageCache(tester);

    await tester.pumpWidget(
      const StammVMWindowsRoot(
        homeOverride: StammVMWindowsMainPage(initialGames: testGames),
      ),
    );
    await precacheAllGameImages(tester);

    // Select Sam & Max Hit the Road
    await tester.tap(find.text('Sam & Max Hit the Road').first);
    await tester.pumpAndSettle();
    await precacheAllGameImages(tester);

    expect(find.text('Play'), findsOneWidget);
    expect(find.text('Sam & Max Hit the Road'), findsWidgets);
    expect(find.text('SLOT 1 · WORLD OF FISH'), findsOneWidget);
    expect(find.text('SYSTEM & EDITION SPECIFICATIONS'), findsNothing);
    expect(find.byKey(const ValueKey('hero_game_settings_btn')), findsOneWidget);

    await expectLater(
      find.byType(StammVMWindowsRoot),
      matchesGoldenFile('$outDir/flutter_live_desktop_1_samnmax.png'),
    );

    // Select Day of the Tentacle (No Save State -> Polaroid omitted)
    await tester.tap(find.text('Day of the Tentacle').first);
    await tester.pumpAndSettle();
    await precacheAllGameImages(tester);

    expect(find.text('Day of the Tentacle'), findsWidgets);
    expect(find.text('▶ CONTINUE'), findsNothing);
    expect(find.text('CONTINUE'), findsNothing);

    await expectLater(
      find.byType(StammVMWindowsRoot),
      matchesGoldenFile('$outDir/flutter_live_desktop_2_tentacle_nosave.png'),
    );

    // Select Lure of the Temptress (No Art + No Save + GUIO_NOSPEECH)
    await tester.tap(find.text('Lure of the Temptress').first);
    await tester.pumpAndSettle();
    await precacheAllGameImages(tester);

    expect(find.text('Lure of the Temptress'), findsWidgets);
    expect(find.text('ENGINE: LURE'), findsNothing);
    expect(find.text('Subtitles Only (Floppy)'), findsNothing);

    await expectLater(
      find.byType(StammVMWindowsRoot),
      matchesGoldenFile('$outDir/flutter_live_desktop_3_lure_noart.png'),
    );
  });

  testWidgets('Mobile Portrait 390x844 & Landscape 844x390 Screenshots',
      (WidgetTester tester) async {
    await loadFonts();
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    await warmUpImageCache(tester);

    await tester.pumpWidget(
      const StammVMWindowsRoot(
        homeOverride: StammVMWindowsMainPage(initialGames: testGames),
      ),
    );
    await precacheAllGameImages(tester);

    // 1. Mobile Portrait Library Shelf
    await expectLater(
      find.byType(StammVMWindowsRoot),
      matchesGoldenFile('$outDir/flutter_live_mobile_1_library.png'),
    );

    // 2. Tap Sam & Max Hit the Road -> Mobile Portrait Game Box View
    await tester.tap(find.text('Sam & Max Hit the Road').first);
    await tester.pumpAndSettle();
    await precacheAllGameImages(tester);

    await expectLater(
      find.byType(StammVMWindowsRoot),
      matchesGoldenFile('$outDir/flutter_live_mobile_2_samnmax.png'),
    );

    // 3. Rotate to Mobile Landscape 844x390 & Select Beneath a Steel Sky
    tester.view.physicalSize = const Size(844, 390);
    await tester.pump();
    await tester.pumpAndSettle();
    await tester.tap(find.text('Beneath a Steel Sky').first);
    await precacheAllGameImages(tester);

    await expectLater(
      find.byType(StammVMWindowsRoot),
      matchesGoldenFile('$outDir/flutter_live_mobile_3_landscape.png'),
    );
  });
}
