import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:stammvm_mobile/data/services/stammvm_ffi_service.dart';
import 'package:stammvm_mobile/models/app_settings.dart';
import 'package:stammvm_mobile/models/game.dart';

void main() {
  final ffiService = StammVMFfiService.instance;
  final gamesRoot = Directory(r'C:\Users\Mataniko\stamm-games');

  group('StammVM End-to-End Native C++ Core & 8-Game Stress Suite', () {
    late Directory tempDir;
    late String testIniPath;

    setUpAll(() {
      tempDir = Directory.systemTemp.createTempSync('stammvm_e2e_test_');
      testIniPath = '${tempDir.path}${Platform.pathSeparator}stammvm_e2e.ini';
      final savesDir = Directory('${tempDir.path}${Platform.pathSeparator}saves')
        ..createSync(recursive: true);

      final loaded = ffiService.ensureLoaded(customConfigPath: testIniPath);
      expect(loaded, isTrue, reason: 'stammvm_core.dll must load via FFI');
      ffiService.configSet('savepath', savesDir.path);
      ffiService.configFlush();
    });

    tearDownAll(() {
      ffiService.stopSession();
      try {
        if (tempDir.existsSync()) {
          tempDir.deleteSync(recursive: true);
        }
      } catch (_) {}
    });

    test('1. Headless EngineMan detection finds all 8 games in stamm-games & ConfMan roundtrip works', () {
      if (!gamesRoot.existsSync()) {
        return;
      }

      final detected = ffiService.detectGamesInDirectory(gamesRoot.path);
      final ids = detected.map((g) => g.id).toSet();

      expect(ids, containsAll(<String>[
        'plumbers',
        'queen',
        'ft',
        'samnmax',
        'sky',
        'gob3',
        'grim',
        'kyra2',
      ]));

      for (final game in detected) {
        final addedDomain = ffiService.addGameTarget(game);
        expect(addedDomain, isNotNull, reason: 'Failed to add target ${game.id}');
      }

      final targets = ffiService.listConfiguredTargets(
        customConfigPath: testIniPath,
      );
      expect(targets.length, greaterThanOrEqualTo(8));

      // Verify ConfMan roundtrip for global and per-game settings
      ffiService.saveGlobalSettings(const AppSettings(
        musicVolume: 180,
        sfxVolume: 200,
        subtitles: true,
        aspectRatio: true,
      ));
      final loadedGlobal = ffiService.loadGlobalSettings();
      expect(loadedGlobal.musicVolume, 180);
      expect(loadedGlobal.sfxVolume, 200);
      expect(loadedGlobal.subtitles, isTrue);
    });

    final gameSpecs = <({
      String id,
      String engineId,
      String folder,
      String? customPath,
      String platform,
      String extra,
      bool testSaveLoad,
    })>[
      (
        id: 'queen',
        engineId: 'queen',
        folder: 'queen',
        customPath: null,
        platform: 'DOS',
        extra: 'CD',
        testSaveLoad: true,
      ),
      (
        id: 'kq4',
        engineId: 'agi',
        folder: 'kq4demo',
        customPath: r'C:\Users\Mataniko\Downloads\kq4demo',
        platform: 'DOS',
        extra: 'Demo 1988-12-20',
        testSaveLoad: false,
      ),
      (
        id: 'gob3',
        engineId: 'gob',
        folder: 'gob3demo',
        customPath: null,
        platform: 'DOS',
        extra: 'Interactive Demo 3 (v0.02)',
        testSaveLoad: false,
      ),
      (
        id: 'sky',
        engineId: 'sky',
        folder: 'bass',
        customPath: null,
        platform: 'DOS',
        extra: 'v0.0372 CD',
        testSaveLoad: true,
      ),
      (
        id: 'kyra2',
        engineId: 'kyra',
        folder: 'kyra2',
        customPath: null,
        platform: 'DOS',
        extra: 'CD/Demo',
        testSaveLoad: true,
      ),
      (
        id: 'grim',
        engineId: 'grim',
        folder: 'grim',
        customPath: null,
        platform: 'Windows',
        extra: 'Demo',
        testSaveLoad: false,
      ),
      (
        id: 'ft',
        engineId: 'scumm',
        folder: 'ft',
        customPath: null,
        platform: 'DOS',
        extra: 'Demo',
        testSaveLoad: false,
      ),
      (
        id: 'samnmax',
        engineId: 'scumm',
        folder: 'sammax',
        customPath: null,
        platform: 'DOS',
        extra: 'Demo',
        testSaveLoad: true,
      ),
      (
        id: 'plumbers',
        engineId: 'plumbers',
        folder: 'plumbers',
        customPath: null,
        platform: 'Windows',
        extra: '',
        testSaveLoad: false,
      ),
    ];

    int fnv1aHash(List<int> bytes) {
      int hash = 0x811c9dc5;
      // Sample every 16th byte for fast frame comparison
      for (int i = 0; i < bytes.length; i += 16) {
        hash ^= bytes[i];
        hash = (hash * 0x01000193) & 0xFFFFFFFF;
      }
      return hash;
    }

    for (final spec in gameSpecs) {
      test(
        '2. Boot, render frames, input, live settings & save/load probe: ${spec.id} (${spec.engineId})',
        () async {
          final gameDir = Directory(
            spec.customPath ??
                '${gamesRoot.path}${Platform.pathSeparator}${spec.folder}',
          );
          if (!gameDir.existsSync()) {
            // ignore: avoid_print
            print('[PROBE] Skipping ${spec.id}: directory ${gameDir.path} not found');
            return;
          }

          final game = Game(
            id: spec.id,
            title: spec.id.toUpperCase(),
            path: gameDir.path,
            engineId: spec.engineId,
            platform: spec.platform,
            extra: spec.extra,
          );

          const settings = AppSettings(
            mute: true,
            musicVolume: 128,
            sfxVolume: 128,
            subtitles: true,
          );

          final started = ffiService.startSession(
            game: game,
            globalSettings: settings,
            customConfigPath: testIniPath,
          );
          expect(started, isTrue, reason: '${spec.id} session failed to start');
          addTearDown(() {
            ffiService.stopSession();
          });

          int framesReceived = 0;
          int lastW = 0;
          int lastH = 0;
          int? firstBootFrameHash;
          int? savedFrameHash;

          // Wait for initial engine startup & first video frame while polling
          // canSaveState/canLoadState/pollModalRequest at 16ms intervals just like InGameViewportView
          for (int wait = 0; wait < 120 && framesReceived == 0; wait++) {
            await Future<void>.delayed(const Duration(milliseconds: 16));
            ffiService.canSaveState();
            ffiService.canLoadState();
            ffiService.pollModalRequest();
            final frame = ffiService.pollFrame();
            if (frame != null && frame.width > 0 && frame.height > 0) {
              framesReceived++;
              lastW = frame.width;
              lastH = frame.height;
              firstBootFrameHash = fnv1aHash(frame.rgbaBytes);
            }
          }

          final canSaveAtBoot = ffiService.canSaveState();
          final canLoadAtBoot = ffiService.canLoadState();
          bool canSaveAfterInput = false;
          bool canLoadAfterInput = false;

          // Pump frames and send ESC / SPACE / ENTER / Mouse inputs to skip intros and advance loop
          for (int tick = 0; tick < 70; tick++) {
            await Future<void>.delayed(const Duration(milliseconds: 40));

            final frame = ffiService.pollFrame();
            if (frame != null && frame.width > 0 && frame.height > 0) {
              framesReceived++;
              lastW = frame.width;
              lastH = frame.height;
              savedFrameHash = fnv1aHash(frame.rgbaBytes);
            }

            if (tick == 1 ||
                tick == 4 ||
                tick == 8 ||
                tick == 12 ||
                tick == 16 ||
                tick == 20 ||
                tick == 28 ||
                tick == 34 ||
                tick == 38) {
              // Send ESC key press & release (mapped through Keymapper)
              ffiService.sendKeyEvent(down: true, keycode: 27, ascii: 27);
              await Future<void>.delayed(const Duration(milliseconds: 20));
              ffiService.sendKeyEvent(down: false, keycode: 27, ascii: 27);
            }

            if (tick == 14 || tick == 30) {
              // Send SPACE, ENTER and mouse movement/click
              ffiService.sendKeyEvent(down: true, keycode: 32, ascii: 32);
              ffiService.sendKeyEvent(down: true, keycode: 13, ascii: 13);
              ffiService.sendMouseMove(160, 100);
              ffiService.sendMouseButton(down: true, x: 160, y: 100, button: 1);
              await Future<void>.delayed(const Duration(milliseconds: 20));
              ffiService.sendMouseButton(down: false, x: 160, y: 100, button: 1);
              ffiService.sendKeyEvent(down: false, keycode: 13, ascii: 13);
              ffiService.sendKeyEvent(down: false, keycode: 32, ascii: 32);
            }

            if (tick == 25) {
              // Apply live runtime settings (exercises syncSoundSettings safely)
              ffiService.applySettingsToActiveSession(
                game: game,
                globalSettings: settings.copyWith(
                  subtitles: true,
                  filtering: true,
                  aspectRatio: true,
                ),
              );
            }

            if (tick == 42) {
              // Before user saves: verify zero fake/internal saves are listed
              final initialSlots = ffiService.listSavesForGame(
                game,
                customConfigPath: testIniPath,
              );
              expect(
                initialSlots,
                isEmpty,
                reason: '${spec.id} should have no saves before user saves',
              );
            }

            if (tick == 46) {
              canSaveAfterInput = ffiService.canSaveState();
              canLoadAfterInput = ffiService.canLoadState();
              // Always attempt saveState(1) on every game to probe real behavior
              ffiService.saveState(1, 'E2E ${spec.id} Save');
              if (spec.testSaveLoad) {
                expect(
                  canSaveAfterInput,
                  isTrue,
                  reason: '${spec.id} must allow saving during gameplay',
                );
                expect(canLoadAfterInput, isA<bool>());
              }
            }

            if (tick == 60) {
              final slots = ffiService.listSavesForGame(
                game,
                customConfigPath: testIniPath,
              );
              // ignore: avoid_print
              print(
                '[PROBE_SAVELOAD] game=${spec.id} (${spec.engineId}) '
                'canSaveAtBoot=$canSaveAtBoot canLoadAtBoot=$canLoadAtBoot '
                'canSaveAfterInput=$canSaveAfterInput canLoadAfterInput=$canLoadAfterInput '
                'listedSlotsAfterSave=${slots.map((s) => "${s.slot}:${s.description}").toList()}',
              );

              if (spec.testSaveLoad) {
                expect(
                  slots,
                  isNotEmpty,
                  reason: '${spec.id} save slot 1 must persist and be listed',
                );
                final savedSlot = slots.firstWhere((s) => s.slot == 1);
                expect(
                  savedSlot.screenshotPath,
                  isNotNull,
                  reason: '${spec.id} save slot 1 must have a BMP screenshot path',
                );
                final bmpFile = File(savedSlot.screenshotPath!);
                expect(
                  bmpFile.existsSync(),
                  isTrue,
                  reason: '${spec.id} save BMP file must exist on disk',
                );
                final bmpBytes = bmpFile.readAsBytesSync();
                expect(bmpBytes.length, greaterThan(1000));
                expect(bmpBytes[0], 0x42); // 'B'
                expect(bmpBytes[1], 0x4D); // 'M'

                // If the engine embeds save thumbnails in savefiles (e.g. scumm, kyra),
                // verify that deleting the .bmp causes listSavesForGame to re-extract it!
                if (spec.engineId == 'scumm' || spec.engineId == 'kyra') {
                  bmpFile.deleteSync();
                  expect(bmpFile.existsSync(), isFalse);
                  final reListed = ffiService.listSavesForGame(
                    game,
                    customConfigPath: testIniPath,
                  );
                  final reSlot = reListed.firstWhere((s) => s.slot == 1);
                  expect(
                    reSlot.screenshotPath,
                    isNotNull,
                    reason:
                        '${spec.id} embedded save thumbnail must be extracted from savefile when BMP is missing',
                  );
                  expect(File(reSlot.screenshotPath!).existsSync(), isTrue);
                }

                // Test in-game loadState
                ffiService.loadState(savedSlot.slot);
              }
            }
          }

          expect(
            framesReceived,
            greaterThan(0),
            reason: '${spec.id} did not produce any video frames',
          );
          expect(lastW, greaterThan(0));
          expect(lastH, greaterThan(0));

          ffiService.stopSession();
          expect(ffiService.isSessionRunning, isFalse);
          expect(ffiService.hasActiveSession, isFalse);

          // Also verify launching directly into initialSaveSlot: 1 (Polaroid CONTINUE / Intro Load)
          if (spec.testSaveLoad) {
            final resumed = ffiService.startSession(
              game: game,
              globalSettings: settings,
              initialSaveSlot: 1,
              customConfigPath: testIniPath,
            );
            expect(
              resumed,
              isTrue,
              reason: '${spec.id} failed to start with initialSaveSlot: 1',
            );
            int resumeFrames = 0;
            int? firstResumedFrameHash;
            int? lastResumedFrameHash;
            bool canSaveOnResume = false;
            bool canLoadOnResume = false;
            for (int tick = 0; tick < 35; tick++) {
              await Future<void>.delayed(const Duration(milliseconds: 40));
              final frame = ffiService.pollFrame();
              if (frame != null && frame.width > 0 && frame.height > 0) {
                resumeFrames++;
                final h = fnv1aHash(frame.rgbaBytes);
                firstResumedFrameHash ??= h;
                lastResumedFrameHash = h;
              }
              if (ffiService.canSaveState()) canSaveOnResume = true;
              if (ffiService.canLoadState()) canLoadOnResume = true;
            }
            // ignore: avoid_print
            print(
              '[PROBE_INITIAL_SAVE_SLOT] game=${spec.id} '
              'resumeFrames=$resumeFrames '
              'canSaveAtBoot=$canSaveAtBoot -> canSaveOnResumeWithoutEsc=$canSaveOnResume '
              'canLoadAtBoot=$canLoadAtBoot -> canLoadOnResumeWithoutEsc=$canLoadOnResume '
              'firstBootHash=${firstBootFrameHash?.toRadixString(16)} '
              'savedGameplayHash=${savedFrameHash?.toRadixString(16)} '
              'firstResumedHash=${firstResumedFrameHash?.toRadixString(16)} '
              'lastResumedHash=${lastResumedFrameHash?.toRadixString(16)}',
            );
            expect(
              resumeFrames,
              greaterThan(0),
              reason:
                  '${spec.id} did not render frames after loading initialSaveSlot: 1',
            );
            expect(
              ffiService.isSessionRunning,
              isTrue,
              reason: '${spec.id} crashed after loading initialSaveSlot: 1',
            );
            ffiService.stopSession();
          }
        },
        timeout: const Timeout(Duration(seconds: 60)),
      );

      test(
        '3. SoundHardware probe (MT-32 & ADLIB): ${spec.id} (${spec.engineId})',
        () async {
          final gameDir = Directory(
            spec.customPath ??
                '${gamesRoot.path}${Platform.pathSeparator}${spec.folder}',
          );
          if (!gameDir.existsSync()) {
            return;
          }

          for (final hw in const ['MT-32', 'ADLIB']) {
            final game = Game(
              id: spec.id,
              title: spec.id.toUpperCase(),
              path: gameDir.path,
              engineId: spec.engineId,
              platform: spec.platform,
              extra: spec.extra,
              soundHardware: hw,
              overriddenFields: const {'soundHardware'},
            );

            const settings = AppSettings(
              mute: true,
              musicVolume: 128,
              sfxVolume: 128,
              subtitles: true,
            );

            ffiService.saveGameOverrides(game);
            final persistedDriver = ffiService.configGet(
              'music_driver',
              domain: game.id,
            );

            final started = ffiService.startSession(
              game: game,
              globalSettings: settings,
              customConfigPath: testIniPath,
            );

            int frames = 0;
            for (int tick = 0; tick < 30; tick++) {
              await Future<void>.delayed(const Duration(milliseconds: 40));
              final frame = ffiService.pollFrame();
              if (frame != null && frame.width > 0 && frame.height > 0) {
                frames++;
              }
            }
            final stillRunning = ffiService.isSessionRunning;
            // ignore: avoid_print
            print(
              '[PROBE_SOUND_HW] game=${spec.id} (${spec.engineId}) '
              'hw=$hw persistedDriver=$persistedDriver '
              'started=$started stillRunningAfter1.2s=$stillRunning frames=$frames',
            );
            ffiService.stopSession();
          }
        },
        timeout: const Timeout(Duration(seconds: 60)),
      );
    }
  });
}
