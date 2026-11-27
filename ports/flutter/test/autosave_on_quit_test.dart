import 'dart:io';
import 'dart:typed_data';
import 'package:flutter_test/flutter_test.dart';
import 'package:stammvm_mobile/data/services/stammvm_ffi_service.dart';
import 'package:stammvm_mobile/models/app_settings.dart';
import 'package:stammvm_mobile/models/game.dart';

void main() {
  final ffiService = StammVMFfiService.instance;

  const settings = AppSettings(
    mute: true,
    musicVolume: 128,
    sfxVolume: 128,
    subtitles: true,
  );

  Future<void> pumpUntilSaveable(
    Game game, {
    int maxTicks = 120,
    bool pressEscape = false,
  }) async {
    Uint8List? nonBlackFrame;
    for (var tick = 0; tick < maxTicks; tick++) {
      await Future<void>.delayed(const Duration(milliseconds: 40));
      final frame = ffiService.pollFrame();
      if (frame != null && frame.width > 0 && frame.height > 0) {
        final rgba = frame.rgbaBytes;
        for (var i = 0; i < rgba.length; i += 64) {
          if (rgba[i] > 8 || rgba[i + 1] > 8 || rgba[i + 2] > 8) {
            nonBlackFrame = rgba;
            break;
          }
        }
      }
      if (pressEscape && (tick == 4 || tick == 12 || tick == 22 || tick == 35)) {
        ffiService.sendKeyEvent(down: true, keycode: 27, ascii: 27);
        await Future<void>.delayed(const Duration(milliseconds: 15));
        ffiService.sendKeyEvent(down: false, keycode: 27, ascii: 27);
      }
      if (nonBlackFrame != null && ffiService.canSaveState() && tick >= 10) {
        return;
      }
    }
    fail(
      '${game.id} did not reach canSaveState()==true within $maxTicks ticks '
      '(hasFrame=${nonBlackFrame != null}, running=${ffiService.isSessionRunning})',
    );
  }

  group('Autosave on Quit Reproduction & Regression Suite', () {
    late Directory tempDir;
    late String testIniPath;
    late Directory savesDir;

    setUp(() {
      tempDir = Directory.systemTemp.createTempSync('stammvm_autosave_quit_');
      testIniPath = '${tempDir.path}${Platform.pathSeparator}scummvm.ini';
      savesDir = Directory('${tempDir.path}${Platform.pathSeparator}saves')
        ..createSync(recursive: true);

      // Write an ini matching the user's real domain layout (including samnmax-1 with original_gui=true)
      File(testIniPath).writeAsStringSync('''
[scummvm]
autosave_period=300
savepath=${savesDir.path}
mute=true

[samnmax-1]
engineid=scumm
gameid=samnmax
extra=Demo
platform=pc
original_gui=true
guioptions=sndNoSpeech ega gameOption2 gameOption4 gameOption9 midiAdLib midiGM midiMt32 vga lang_English plat_pc
description=Sam & Max Hit the Road (Demo/DOS/English)
path=C:\\Users\\Mataniko\\stamm-games\\sammax\\
language=en

[sky]
extra=v0.0372 CD
engineid=sky
platform=pc
description=Beneath a Steel Sky (v0.0372 CD/DOS)
path=C:\\Users\\Mataniko\\stamm-games\\bass
gameid=sky
language=en
''');

      final loaded = ffiService.ensureLoaded(customConfigPath: testIniPath);
      expect(loaded, isTrue);
      ffiService.configSet('savepath', savesDir.path);
      ffiService.configFlush();
    });

    tearDown(() {
      ffiService.stopSession();
      try {
        if (tempDir.existsSync()) {
          tempDir.deleteSync(recursive: true);
        }
      } catch (_) {}
    });

    Game buildSamNMaxTarget() => const Game(
          id: 'samnmax-1',
          engineId: 'scumm',
          title: 'Sam & Max Hit the Road (Demo/DOS/English)',
          path: r'C:\Users\Mataniko\stamm-games\sammax\',
          platform: 'DOS',
          extra: 'Demo',
        );

    Game buildSkyTarget() => const Game(
          id: 'sky',
          engineId: 'sky',
          title: 'Beneath a Steel Sky (v0.0372 CD/DOS)',
          path: r'C:\Users\Mataniko\stamm-games\bass',
          platform: 'DOS',
          extra: 'v0.0372 CD',
        );

    test(
      '1. Direct stopSession() on SCUMM (samnmax-1) flushes autosave + BMP to disk',
      () async {
        final game = buildSamNMaxTarget();
        expect(
          ffiService.startSession(
            game: game,
            globalSettings: settings,
            customConfigPath: testIniPath,
          ),
          isTrue,
        );

        await pumpUntilSaveable(game);

        // User stops game (e.g. Stop button or window close) without manually saving first
        ffiService.stopSession();

        final filesOnDisk =
            savesDir.listSync().map((e) => e.uri.pathSegments.last).toList();
        final saves = ffiService.listSavesForGame(
          game,
          customConfigPath: testIniPath,
        );

        final autoSaves = saves.where((s) => s.isAutosave || s.slot == 0).toList();
        expect(
          autoSaves,
          isNotEmpty,
          reason:
              'Stopping samnmax-1 while saveable must flush an autosave slot on disk (files=$filesOnDisk)',
        );
        expect(autoSaves.first.thumbnailPath, isNotNull);
        expect(File(autoSaves.first.thumbnailPath!).existsSync(), isTrue);
      },
    );

    test(
      '2. Overlay Quit-to-Library (paused -> autoSaveGameState -> stopSession) on samnmax-1 creates real save, not orphan BMP',
      () async {
        final game = buildSamNMaxTarget();
        expect(
          ffiService.startSession(
            game: game,
            globalSettings: settings,
            customConfigPath: testIniPath,
          ),
          isTrue,
        );

        await pumpUntilSaveable(game);

        // Exact sequence when user opens Ctrl+F5 overlay and clicks "Quit to Library"
        ffiService.setSessionPaused(true);
        await Future<void>.delayed(const Duration(milliseconds: 60));
        expect(ffiService.canSaveGameState(), isTrue);
        await ffiService.autoSaveGameState();
        ffiService.stopSession();

        final filesOnDisk =
            savesDir.listSync().map((e) => e.uri.pathSegments.last).toList();
        final saves = ffiService.listSavesForGame(
          game,
          customConfigPath: testIniPath,
        );

        final autoSaves = saves.where((s) => s.isAutosave || s.slot == 0).toList();
        expect(
          autoSaves,
          isNotEmpty,
          reason:
              'Overlay Quit-to-Library on samnmax-1 must flush autosave slot 0 (files=$filesOnDisk)',
        );
        expect(autoSaves.first.thumbnailPath, isNotNull);
        expect(File(autoSaves.first.thumbnailPath!).existsSync(), isTrue);
      },
    );

    test(
      '3. Quitting via in-game native quit (Alt+X -> N cancels, Alt+X -> Y quits & autosaves in samnmax-1)',
      () async {
        ffiService.configSet('confirm_exit', 'true');
        ffiService.configFlush();

        final game = buildSamNMaxTarget();
        expect(
          ffiService.startSession(
            game: game,
            globalSettings: settings,
            customConfigPath: testIniPath,
          ),
          isTrue,
        );

        await pumpUntilSaveable(game);

        // First press Alt+X then 'n' -> must cancel quit and stay running
        ffiService.sendKeyEvent(down: true, keycode: 120, ascii: 120, modifiers: 4);
        await Future<void>.delayed(const Duration(milliseconds: 40));
        ffiService.pollFrame();
        ffiService.sendKeyEvent(down: false, keycode: 120, ascii: 120, modifiers: 4);

        for (var i = 0; i < 8; i++) {
          await Future<void>.delayed(const Duration(milliseconds: 40));
          ffiService.pollFrame();
        }

        ffiService.sendKeyEvent(down: true, keycode: 110, ascii: 110); // 'n'
        await Future<void>.delayed(const Duration(milliseconds: 30));
        ffiService.sendKeyEvent(down: false, keycode: 110, ascii: 110);

        for (var i = 0; i < 8; i++) {
          await Future<void>.delayed(const Duration(milliseconds: 40));
          ffiService.pollFrame();
        }
        expect(
          ffiService.isSessionRunning,
          isTrue,
          reason: 'Declining Alt+X quit prompt with N must keep session running',
        );

        // Now press Alt+X then 'y' -> must quit and flush autosave
        ffiService.sendKeyEvent(down: true, keycode: 120, ascii: 120, modifiers: 4);
        await Future<void>.delayed(const Duration(milliseconds: 40));
        ffiService.pollFrame();
        ffiService.sendKeyEvent(down: false, keycode: 120, ascii: 120, modifiers: 4);

        for (var i = 0; i < 8; i++) {
          await Future<void>.delayed(const Duration(milliseconds: 40));
          ffiService.pollFrame();
        }

        // Confirm quit with 'y' (keycode 121, ascii 121)
        ffiService.sendKeyEvent(down: true, keycode: 121, ascii: 121);
        await Future<void>.delayed(const Duration(milliseconds: 30));
        ffiService.sendKeyEvent(down: false, keycode: 121, ascii: 121);

        // Wait for engine to exit naturally
        for (var i = 0; i < 60 && ffiService.isSessionRunning; i++) {
          await Future<void>.delayed(const Duration(milliseconds: 40));
          ffiService.pollFrame();
        }
        expect(
          ffiService.isSessionRunning,
          isFalse,
          reason: 'samnmax-1 must exit when user confirms Alt+X -> Y in-game quit',
        );

        ffiService.stopSession();

        final filesOnDisk =
            savesDir.listSync().map((e) => e.uri.pathSegments.last).toList();
        final saves = ffiService.listSavesForGame(
          game,
          customConfigPath: testIniPath,
        );

        final autoSaves = saves.where((s) => s.isAutosave || s.slot == 0).toList();
        expect(
          autoSaves,
          isNotEmpty,
          reason:
              'Quitting samnmax-1 via in-game Alt+X -> Y must create an autosave (files=$filesOnDisk)',
        );
        expect(autoSaves.first.thumbnailPath, isNotNull);
        expect(File(autoSaves.first.thumbnailPath!).existsSync(), isTrue);
      },
    );

    test(
      '4. Direct stopSession() and in-game Ctrl+Q quit on Beneath a Steel Sky (sky) both create autosaves',
      () async {
        final game = buildSkyTarget();
        expect(
          ffiService.startSession(
            game: game,
            globalSettings: settings,
            customConfigPath: testIniPath,
          ),
          isTrue,
        );

        await pumpUntilSaveable(game, pressEscape: true);

        // Part A: Direct stopSession() on sky
        ffiService.stopSession();

        var filesOnDisk =
            savesDir.listSync().map((e) => e.uri.pathSegments.last).toList();
        var saves = ffiService.listSavesForGame(
          game,
          customConfigPath: testIniPath,
        );

        expect(
          saves.where((s) => s.isAutosave || s.slot == 0),
          isNotEmpty,
          reason: 'Direct stopSession() on sky must create an autosave (files=$filesOnDisk)',
        );

        // Wipe saves folder before Part B (in-game quit)
        for (final f in savesDir.listSync()) {
          f.deleteSync(recursive: true);
        }

        // Part B: In-game Ctrl+Q quit on sky
        expect(
          ffiService.startSession(
            game: game,
            globalSettings: settings,
            customConfigPath: testIniPath,
          ),
          isTrue,
        );
        await pumpUntilSaveable(game, pressEscape: true);

        // Send Ctrl+Q (keycode 113 = 'q', modifiers 2 = CTRL) -> Sky engine quits
        ffiService.sendKeyEvent(down: true, keycode: 113, ascii: 17, modifiers: 2);
        await Future<void>.delayed(const Duration(milliseconds: 30));
        ffiService.sendKeyEvent(down: false, keycode: 113, ascii: 17, modifiers: 2);

        for (var i = 0; i < 60 && ffiService.isSessionRunning; i++) {
          await Future<void>.delayed(const Duration(milliseconds: 40));
          ffiService.pollFrame();
        }
        expect(
          ffiService.isSessionRunning,
          isFalse,
          reason: 'sky must exit when user presses Ctrl+Q in-game',
        );

        ffiService.stopSession();

        filesOnDisk =
            savesDir.listSync().map((e) => e.uri.pathSegments.last).toList();
        saves = ffiService.listSavesForGame(
          game,
          customConfigPath: testIniPath,
        );

        final skyAutoSaves = saves.where((s) => s.isAutosave || s.slot == 0).toList();
        expect(
          skyAutoSaves,
          isNotEmpty,
          reason: 'Quitting sky via in-game Ctrl+Q must create an autosave (files=$filesOnDisk)',
        );
        expect(skyAutoSaves.first.thumbnailPath, isNotNull);
        expect(File(skyAutoSaves.first.thumbnailPath!).existsSync(), isTrue);
      },
    );

    test(
      '5. Quitting samnmax-1 while F5 original GUI menu is open dismisses menu and flushes autosave',
      () async {
        final game = buildSamNMaxTarget();
        expect(
          ffiService.startSession(
            game: game,
            globalSettings: settings,
            customConfigPath: testIniPath,
          ),
          isTrue,
        );

        await pumpUntilSaveable(game);

        // Open SCUMM's native F5 menu (KEYCODE_F5 = 286, ASCII_F5 = 319)
        ffiService.sendKeyEvent(down: true, keycode: 286, ascii: 319);
        await Future<void>.delayed(const Duration(milliseconds: 30));
        ffiService.sendKeyEvent(down: false, keycode: 286, ascii: 319);

        for (var i = 0; i < 8; i++) {
          await Future<void>.delayed(const Duration(milliseconds: 40));
          ffiService.pollFrame();
        }

        // Now quit/stop while F5 menu is active (previously _mainMenuIsActive blocked save & left orphan or no save)
        ffiService.stopSession();

        final filesOnDisk =
            savesDir.listSync().map((e) => e.uri.pathSegments.last).toList();
        final saves = ffiService.listSavesForGame(
          game,
          customConfigPath: testIniPath,
        );

        final autoSaves = saves.where((s) => s.isAutosave || s.slot == 0).toList();
        expect(
          autoSaves,
          isNotEmpty,
          reason:
              'Stopping samnmax-1 while F5 original menu is open must dismiss menu and flush autosave (files=$filesOnDisk)',
        );
        expect(autoSaves.first.thumbnailPath, isNotNull);
        expect(File(autoSaves.first.thumbnailPath!).existsSync(), isTrue);
      },
    );
  });
}
