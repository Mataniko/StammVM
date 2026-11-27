import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';
import 'package:flutter_test/flutter_test.dart';
import 'package:stammvm_mobile/data/services/stammvm_ffi_service.dart';
import 'package:stammvm_mobile/models/app_settings.dart';
import 'package:stammvm_mobile/models/game.dart';

class _StopCycleRecord {
  final int cycleIndex;
  final String gameId;
  final String modeName;
  final int stopElapsedMs;
  final int framesPolled;

  const _StopCycleRecord({
    required this.cycleIndex,
    required this.gameId,
    required this.modeName,
    required this.stopElapsedMs,
    required this.framesPolled,
  });
}

void main() {
  final ffiService = StammVMFfiService.instance;

  final installedGameSpecs = <({
    String id,
    String engineId,
    String path,
    String platform,
    String extra,
  })>[
    (
      id: 'kq4',
      engineId: 'agi',
      path: r'C:\Users\Mataniko\Downloads\kq4demo',
      platform: 'DOS',
      extra: 'Demo 1988-12-20',
    ),
    (
      id: 'samnmax',
      engineId: 'scumm',
      path: r'C:\Users\Mataniko\stamm-games\sammax',
      platform: 'DOS',
      extra: 'Demo',
    ),
    (
      id: 'queen',
      engineId: 'queen',
      path: r'C:\Users\Mataniko\stamm-games\queen',
      platform: 'DOS',
      extra: 'CD',
    ),
    (
      id: 'sky',
      engineId: 'sky',
      path: r'C:\Users\Mataniko\stamm-games\bass',
      platform: 'DOS',
      extra: 'v0.0372 CD',
    ),
    (
      id: 'kyra2',
      engineId: 'kyra',
      path: r'C:\Users\Mataniko\stamm-games\kyra2',
      platform: 'DOS',
      extra: 'CD/Demo',
    ),
    (
      id: 'gob3',
      engineId: 'gob',
      path: r'C:\Users\Mataniko\stamm-games\gob3demo',
      platform: 'DOS',
      extra: 'Interactive Demo 3 (v0.02)',
    ),
    (
      id: 'ft',
      engineId: 'scumm',
      path: r'C:\Users\Mataniko\stamm-games\ft',
      platform: 'DOS',
      extra: 'Demo',
    ),
    (
      id: 'plumbers',
      engineId: 'plumbers',
      path: r'C:\Users\Mataniko\stamm-games\plumbers',
      platform: 'Windows',
      extra: '',
    ),
  ];

  group('Tier 1: FFI Stress, Lifecycle & Isolation Torture Suite', () {
    late Directory tempDir;
    late String testIniPath;
    late Directory savesDir;

    setUpAll(() {
      tempDir = Directory.systemTemp.createTempSync('stammvm_ffi_torture_');
      testIniPath = '${tempDir.path}${Platform.pathSeparator}stammvm_stress.ini';
      savesDir = Directory('${tempDir.path}${Platform.pathSeparator}saves')
        ..createSync(recursive: true);

      final loaded = ffiService.ensureLoaded(customConfigPath: testIniPath);
      expect(loaded, isTrue, reason: 'stammvm_core.dll must load via FFI');
      ffiService.configSet('savepath', savesDir.path);
      ffiService.configFlush();

      for (final spec in installedGameSpecs) {
        final dir = Directory(spec.path);
        expect(
          dir.existsSync(),
          isTrue,
          reason: 'Expected installed game folder at ${spec.path} for ${spec.id}',
        );
        final added = ffiService.addGameTarget(
          Game(
            id: spec.id,
            engineId: spec.engineId,
            title: spec.id.toUpperCase(),
            path: spec.path,
            platform: spec.platform,
            extra: spec.extra,
          ),
        );
        expect(added, isNotNull, reason: 'Failed to add game target ${spec.id}');
      }
    });

    tearDownAll(() {
      ffiService.stopSession();
      try {
        if (tempDir.existsSync()) {
          tempDir.deleteSync(recursive: true);
        }
      } catch (_) {}
    });

    test(
      'Test 1: Rapid Open/Close Torture Loop (32+ Cycles Across All 8 Installed Games & Stop Timings)',
      () async {
        const totalCycles = 32;
        final records = <_StopCycleRecord>[];

        const baseSettings = AppSettings(
          mute: true,
          musicVolume: 128,
          sfxVolume: 128,
          subtitles: true,
          aspectRatio: true,
        );

        for (var cycle = 0; cycle < totalCycles; cycle++) {
          final spec = installedGameSpecs[cycle % installedGameSpecs.length];
          final stopMode = cycle % 3;
          final game = Game(
            id: spec.id,
            engineId: spec.engineId,
            title: spec.id.toUpperCase(),
            path: spec.path,
            platform: spec.platform,
            extra: spec.extra,
          );

          final started = ffiService.startSession(
            game: game,
            globalSettings: baseSettings,
            customConfigPath: testIniPath,
          );
          expect(
            started,
            isTrue,
            reason: 'Cycle $cycle (${spec.id}) failed to startSession',
          );

          var framesPolled = 0;
          late String modeName;

          if (stopMode == 0) {
            // (a) Immediate stop: 50ms after startSession while engine is initializing / early intro
            modeName = 'immediate_50ms';
            await Future<void>.delayed(const Duration(milliseconds: 50));
            final f = ffiService.pollFrame();
            if (f != null) framesPolled++;
          } else if (stopMode == 1) {
            // (b) Active intro/gameplay stop: 250ms after startSession, polling frames and sending input
            modeName = 'active_250ms';
            for (var step = 0; step < 5; step++) {
              await Future<void>.delayed(const Duration(milliseconds: 50));
              final f = ffiService.pollFrame();
              if (f != null && f.width > 0 && f.height > 0) {
                framesPolled++;
              }
              ffiService.sendMouseMove(120 + step * 10, 90 + step * 5);
              if (step == 1 || step == 3) {
                ffiService.sendKeyEvent(down: true, keycode: 27, ascii: 27);
                ffiService.sendMouseButton(
                  down: true,
                  x: 160,
                  y: 100,
                  button: 1,
                );
              } else if (step == 2 || step == 4) {
                ffiService.sendMouseButton(
                  down: false,
                  x: 160,
                  y: 100,
                  button: 1,
                );
                ffiService.sendKeyEvent(down: false, keycode: 27, ascii: 27);
              }
            }
          } else {
            // (c) Paused stop: setSessionPaused(true) -> wait 30ms -> stopSession()
            modeName = 'paused_30ms';
            await Future<void>.delayed(const Duration(milliseconds: 60));
            final f = ffiService.pollFrame();
            if (f != null) framesPolled++;
            ffiService.setSessionPaused(true);
            expect(ffiService.isSessionPaused, isTrue);
            await Future<void>.delayed(const Duration(milliseconds: 30));
          }

          final sw = Stopwatch()..start();
          ffiService.stopSession();
          sw.stop();

          final elapsedMs = sw.elapsedMilliseconds;
          // ignore: avoid_print
          print(
            '  [Cycle ${(cycle + 1).toString().padLeft(2, '0')}/$totalCycles] '
            '${spec.id.padRight(8)} | ${modeName.padRight(14)} | '
            'stop=${elapsedMs.toString().padLeft(3)}ms | frames=$framesPolled',
          );
          records.add(
            _StopCycleRecord(
              cycleIndex: cycle + 1,
              gameId: spec.id,
              modeName: modeName,
              stopElapsedMs: elapsedMs,
              framesPolled: framesPolled,
            ),
          );

          expect(
            ffiService.hasActiveSession,
            isFalse,
            reason: 'Cycle ${cycle + 1} (${spec.id}) must clear active session',
          );
          expect(
            ffiService.isSessionRunning,
            isFalse,
            reason: 'Cycle ${cycle + 1} (${spec.id}) must not be running after stopSession',
          );
          expect(
            elapsedMs,
            lessThan(800),
            reason:
                'Cycle ${cycle + 1} (${spec.id}, $modeName) stopSession() took ${elapsedMs}ms (must be < 800ms)',
          );
        }

        final timings = records.map((r) => r.stopElapsedMs).toList();
        final minMs = timings.reduce(math.min);
        final maxMs = timings.reduce(math.max);
        final sumMs = timings.fold<int>(0, (a, b) => a + b);
        final avgMs = sumMs / timings.length;

        // ignore: avoid_print
        print('=== FFI TORTURE TEST 1: 32-CYCLE STOP TIMING REPORT ===');
        for (final r in records) {
          // ignore: avoid_print
          print(
            '  Cycle ${r.cycleIndex.toString().padLeft(2, '0')} | '
            '${r.gameId.padRight(8)} | '
            '${r.modeName.padRight(14)} | '
            'stop=${r.stopElapsedMs.toString().padLeft(3)}ms | '
            'frames=${r.framesPolled}',
          );
        }
        // ignore: avoid_print
        print(
          '=== SUMMARY: total=${records.length} cycles | '
          'min=${minMs}ms | avg=${avgMs.toStringAsFixed(2)}ms | max=${maxMs}ms ===',
        );
      },
      timeout: const Timeout(Duration(minutes: 3)),
    );

    test(
      'Test 2: Cross-Game kTransientDomain Isolation & 4:3 Aspect Ratio Non-Migration',
      () async {
        final samSpec = installedGameSpecs.firstWhere((s) => s.id == 'samnmax');
        final kq4Spec = installedGameSpecs.firstWhere((s) => s.id == 'kq4');

        // Ensure kq4 has no per-game overrides in ConfMan prior to the test
        ffiService.configRemoveKey('aspect_ratio', domain: 'kq4');
        ffiService.configRemoveKey('filtering', domain: 'kq4');
        ffiService.configRemoveKey('subtitles', domain: 'kq4');
        ffiService.configRemoveKey('speech_mute', domain: 'kq4');
        ffiService.configRemoveKey('music_driver', domain: 'kq4');
        ffiService.configFlush();

        expect(ffiService.configHasKey('aspect_ratio', domain: 'kq4'), isFalse);
        expect(ffiService.configHasKey('filtering', domain: 'kq4'), isFalse);
        expect(ffiService.configHasKey('music_driver', domain: 'kq4'), isFalse);

        // Launch samnmax and apply transient runtime settings:
        // aspectRatioCorrection: false, filtering: true, subtitles: false, speechMute: true, musicDriver: 'mt32'
        final samGameWithTransientSettings = Game(
          id: samSpec.id,
          engineId: samSpec.engineId,
          title: 'SAMNMAX',
          path: samSpec.path,
          platform: samSpec.platform,
          extra: samSpec.extra,
          videoFilter: 'STRETCH', // aspectRatioCorrection: false
          soundHardware: 'MT-32', // musicDriver: 'mt32'
          dialogueMode: 'SUBS', // speechMute: true
          overriddenFields: const {'videoFilter', 'soundHardware', 'dialogueMode'},
        );

        const globalDefaults = AppSettings(
          mute: true,
          aspectRatio: true,
          filtering: false,
          stretchMode: 'fit',
          subtitles: true,
          musicDriver: 'default',
        );

        final samStarted = ffiService.startSession(
          game: samGameWithTransientSettings,
          globalSettings: globalDefaults,
          customConfigPath: testIniPath,
        );
        expect(samStarted, isTrue);

        // Also push runtime settings with filtering: true and subtitles: false during the 200ms run
        await Future<void>.delayed(const Duration(milliseconds: 80));
        ffiService. pollFrame();
        ffiService.applySettingsToActiveSession(
          game: samGameWithTransientSettings.copyWith(
            videoFilter: 'STRETCH',
            dialogueMode: 'VOICE', // subtitles: false
            soundHardware: 'MT-32',
            overriddenFields: const {
              'videoFilter',
              'soundHardware',
              'dialogueMode',
            },
          ),
          globalSettings: globalDefaults.copyWith(
            aspectRatio: false,
            filtering: true,
            subtitles: false,
            musicDriver: 'mt32',
          ),
        );

        for (var i = 0; i < 4; i++) {
          await Future<void>.delayed(const Duration(milliseconds: 35));
          ffiService.pollFrame();
        }

        ffiService.stopSession();

        // 1. Verify samnmax's runtime settings did NOT leak into kq4's domain or global [scummvm] domain
        expect(
          ffiService.configHasKey('aspect_ratio', domain: 'kq4'),
          isFalse,
          reason: 'samnmax runtime aspect_ratio must not leak into kq4 domain',
        );
        expect(
          ffiService.configGet('aspect_ratio', domain: 'kq4'),
          isNull,
          reason: 'kq4 domain must not have aspect_ratio key after samnmax session',
        );
        expect(
          ffiService.configHasKey('filtering', domain: 'kq4'),
          isFalse,
          reason: 'samnmax runtime filtering must not leak into kq4 domain',
        );
        expect(
          ffiService.configHasKey('speech_mute', domain: 'kq4'),
          isFalse,
          reason: 'samnmax runtime speech_mute must not leak into kq4 domain',
        );
        expect(
          ffiService.configHasKey('music_driver', domain: 'kq4'),
          isFalse,
          reason: 'samnmax runtime music_driver must not leak into kq4 domain',
        );

        // 2. Verify kTransientDomain ('__TRANSIENT') was wiped on stopSession()
        expect(
          ffiService.configHasKey('aspect_ratio', domain: '__TRANSIENT'),
          isFalse,
          reason: 'kTransientDomain must be cleared on stopSession()',
        );
        expect(
          ffiService.configHasKey('music_driver', domain: '__TRANSIENT'),
          isFalse,
          reason: 'kTransientDomain music_driver must be cleared on stopSession()',
        );

        // 3. Verify listConfiguredTargets still reports kq4 with its clean default 4:3 PIXEL & no overridden fields
        final configuredBeforeKq4 = ffiService.listConfiguredTargets(
          customConfigPath: testIniPath,
        );
        final kq4Target = configuredBeforeKq4.firstWhere((g) => g.id == 'kq4');
        expect(kq4Target.videoFilter, equals('4:3 PIXEL'));
        expect(kq4Target.soundHardware, equals('AUTO'));
        expect(kq4Target.overriddenFields, isEmpty);

        // 4. Launch kq4 with default 4:3 settings and verify kq4 remains clean during & after session
        final kq4Game = Game(
          id: kq4Spec.id,
          engineId: kq4Spec.engineId,
          title: 'KQ4',
          path: kq4Spec.path,
          platform: kq4Spec.platform,
          extra: kq4Spec.extra,
        );
        final kq4Started = ffiService.startSession(
          game: kq4Game,
          globalSettings: globalDefaults,
          customConfigPath: testIniPath,
        );
        expect(kq4Started, isTrue);

        for (var i = 0; i < 6; i++) {
          await Future<void>.delayed(const Duration(milliseconds: 35));
          ffiService.pollFrame();
        }
        ffiService.stopSession();

        expect(
          ffiService.configHasKey('aspect_ratio', domain: 'kq4'),
          isFalse,
          reason: 'kq4 domain must not have aspect_ratio persisted from transient session settings',
        );
        expect(
          ffiService.configHasKey('music_driver', domain: 'kq4'),
          isFalse,
          reason: 'kq4 domain must not have music_driver persisted from transient session settings',
        );
      },
      timeout: const Timeout(Duration(seconds: 45)),
    );

    test(
      'Test 3: Synchronous Save & Overwrite Screenshot Mutation Verification (0ms Extra Sleep)',
      () async {
        // Launch samnmax (kq4demo is a rolling non-interactive demo without prompt, whereas samnmax supports runtime save/load)
        final samSpec = installedGameSpecs.firstWhere((s) => s.id == 'samnmax');
        final samGame = Game(
          id: samSpec.id,
          engineId: samSpec.engineId,
          title: 'SAMNMAX',
          path: samSpec.path,
          platform: samSpec.platform,
          extra: samSpec.extra,
        );

        const settings = AppSettings(
          mute: true,
          musicVolume: 128,
          sfxVolume: 128,
          subtitles: true,
        );

        final started = ffiService.startSession(
          game: samGame,
          globalSettings: settings,
          customConfigPath: testIniPath,
        );
        expect(started, isTrue, reason: 'samnmax session must start');
        addTearDown(() {
          ffiService.stopSession();
        });

        // Advance until canSaveState() == true and non-black frames are rendered
        Uint8List? firstFrameBytes;
        for (var tick = 0; tick < 80; tick++) {
          await Future<void>.delayed(const Duration(milliseconds: 40));
          final frame = ffiService.pollFrame();
          if (frame != null && frame.width > 0 && frame.height > 0) {
            // Check if frame has non-black pixels
            var nonBlack = false;
            final rgba = frame.rgbaBytes;
            for (var i = 0; i < rgba.length; i += 64) {
              if (rgba[i] > 8 || rgba[i + 1] > 8 || rgba[i + 2] > 8) {
                nonBlack = true;
                break;
              }
            }
            if (nonBlack) {
              firstFrameBytes = rgba;
            }
          }
          if (firstFrameBytes != null && ffiService.canSaveState() && tick >= 10) {
            break;
          }
        }

        expect(firstFrameBytes, isNotNull, reason: 'samnmax must render non-black frames');
        expect(
          ffiService.canSaveState(),
          isTrue,
          reason: 'samnmax must report canSaveState() == true once initialized',
        );

        // 1. Call saveState(1, 'Initial Save Slot 1') and IMMEDIATELY (0ms sleep) call listSavesForGame
        ffiService.saveState(1, 'Initial Save Slot 1');
        final savesAfterInitial = ffiService.listSavesForGame(
          samGame,
          customConfigPath: testIniPath,
        );

        final slot1Initial = savesAfterInitial.where((s) => s.slot == 1).toList();
        expect(
          slot1Initial,
          isNotEmpty,
          reason: 'Slot 1 must be immediately visible in listSavesForGame with 0ms extra sleep',
        );
        expect(slot1Initial.first.description, equals('Initial Save Slot 1'));
        expect(slot1Initial.first.thumbnailPath, isNotNull);

        final bmpFile1 = File(slot1Initial.first.thumbnailPath!);
        expect(
          bmpFile1.existsSync(),
          isTrue,
          reason: 'Initial Save Slot 1 BMP file must exist immediately on disk',
        );
        final initialBmpBytes = Uint8List.fromList(bmpFile1.readAsBytesSync());
        final initialModified = bmpFile1.lastModifiedSync();
        expect(initialBmpBytes.length, greaterThan(1000));
        expect(initialBmpBytes[0], equals(0x42)); // 'B'
        expect(initialBmpBytes[1], equals(0x4D)); // 'M'

        // Set the initial BMP file timestamp back by 2 seconds so filesystem mtime granularity is guaranteed distinct
        final backdatedTime = initialModified.subtract(const Duration(seconds: 2));
        bmpFile1.setLastModifiedSync(backdatedTime);
        final recordedBeforeOverwrite = bmpFile1.lastModifiedSync();

        // 2. Advance the game for ~600ms (sending Escape/mouse input so the intro advances to a new scene/frame)
        for (var tick = 0; tick < 25; tick++) {
          await Future<void>.delayed(const Duration(milliseconds: 40));
          ffiService.pollFrame();
          if (tick == 2 || tick == 10) {
            ffiService.sendKeyEvent(down: true, keycode: 27, ascii: 27);
            ffiService.sendMouseMove(80 + tick * 6, 60 + tick * 4);
            await Future<void>.delayed(const Duration(milliseconds: 15));
            ffiService.sendKeyEvent(down: false, keycode: 27, ascii: 27);
          }
        }

        // 3. Overwrite Slot 1 with 'Updated Save Slot 1' and IMMEDIATELY (0ms sleep) call listSavesForGame
        ffiService.saveState(1, 'Updated Save Slot 1');
        final savesAfterUpdate = ffiService.listSavesForGame(
          samGame,
          customConfigPath: testIniPath,
        );

        final slot1Updated = savesAfterUpdate.where((s) => s.slot == 1).toList();
        expect(
          slot1Updated,
          isNotEmpty,
          reason: 'Overwritten Slot 1 must be immediately returned by listSavesForGame',
        );
        expect(
          slot1Updated.first.description,
          equals('Updated Save Slot 1'),
          reason: 'Slot 1 description must immediately update to "Updated Save Slot 1"',
        );
        expect(slot1Updated.first.thumbnailPath, isNotNull);

        final bmpFile2 = File(slot1Updated.first.thumbnailPath!);
        expect(bmpFile2.existsSync(), isTrue);
        final updatedBmpBytes = Uint8List.fromList(bmpFile2.readAsBytesSync());
        final updatedModified = bmpFile2.lastModifiedSync();

        expect(
          updatedModified.isAfter(recordedBeforeOverwrite),
          isTrue,
          reason:
              'BMP lastModifiedSync ($updatedModified) must be strictly newer than pre-overwrite ($recordedBeforeOverwrite)',
        );
        expect(updatedBmpBytes.length, equals(initialBmpBytes.length));

        // Verify pixel content in BMP changed as the animated intro progressed
        var differingBytes = 0;
        for (var i = 54; i < updatedBmpBytes.length; i++) {
          if (updatedBmpBytes[i] != initialBmpBytes[i]) {
            differingBytes++;
          }
        }
        // ignore: avoid_print
        print(
          '=== TEST 3: SAMNMAX Slot 1 Overwrite Verified | '
          'desc="${slot1Updated.first.description}" | '
          'mtime: $recordedBeforeOverwrite -> $updatedModified | '
          'differingPixelBytes=$differingBytes ===',
        );
        expect(
          differingBytes,
          greaterThan(0),
          reason: 'Overwritten save slot BMP pixels must reflect the updated game screen',
        );

        // 4. Stop session directly (without prior explicit autosave) and verify deferred SCUMM exit-autosave flushes slot 0!
        ffiService.stopSession();
        final savesAfterExit = ffiService.listSavesForGame(
          samGame,
          customConfigPath: testIniPath,
        );
        expect(
          savesAfterExit.any((s) => s.slot == 0),
          isTrue,
          reason:
              'Deferred SCUMM exit-autosave must flush samnmax.s00 to disk before EVENT_QUIT',
        );
      },
      timeout: const Timeout(Duration(seconds: 45)),
    );

    test(
      'Test 4 (Round 2): Deferred SCUMM Save While Paused + Rapid Quit Survival + Kyra2 Save While Paused + Orphan BMP Prevention',
      () async {
        Future<void> pumpUntilFirstFrame() async {
          for (var i = 0; i < 60; i++) {
            await Future<void>.delayed(const Duration(milliseconds: 40));
            final f = ffiService.pollFrame();
            if (f != null && f.width > 0 && f.height > 0) return;
          }
        }

        // Part A: Orphan .bmp prevention when saving is disallowed (e.g. gob3 demo)
        final gobSpec = installedGameSpecs.firstWhere((s) => s.id == 'gob3');
        final gobGame = Game(
          id: gobSpec.id,
          engineId: gobSpec.engineId,
          title: 'Gobliins 3',
          path: gobSpec.path,
          platform: gobSpec.platform,
          extra: gobSpec.extra,
        );
        final orphanBmp = File(
          '${savesDir.path}${Platform.pathSeparator}gob3_save_7.bmp',
        );
        if (orphanBmp.existsSync()) orphanBmp.deleteSync();

        expect(
          ffiService.startSession(
            game: gobGame,
            globalSettings: const AppSettings(mute: true),
            customConfigPath: testIniPath,
          ),
          isTrue,
        );
        await pumpUntilFirstFrame();
        expect(ffiService.canSaveState(), isFalse);
        ffiService.saveState(7, 'Should Be Rejected');
        expect(
          orphanBmp.existsSync(),
          isFalse,
          reason:
              'Rejected saveState() when canSaveState()==false must NEVER leave an orphan .bmp on disk',
        );
        ffiService.stopSession();

        // Part B: SCUMM (samnmax) Save to Slot 2 & Slot 3 WHILE PAUSED + Immediate StopSession (Rapid Quit)
        final samSpec = installedGameSpecs.firstWhere((s) => s.id == 'samnmax');
        final samGame = Game(
          id: samSpec.id,
          engineId: samSpec.engineId,
          title: 'Sam & Max Hit the Road',
          path: samSpec.path,
          platform: samSpec.platform,
          extra: samSpec.extra,
        );
        expect(
          ffiService.startSession(
            game: samGame,
            globalSettings: const AppSettings(mute: true),
            customConfigPath: testIniPath,
          ),
          isTrue,
        );
        await pumpUntilFirstFrame();

        for (var tick = 0; tick < 30; tick++) {
          if (ffiService.canSaveState()) break;
          await Future<void>.delayed(const Duration(milliseconds: 50));
          ffiService.pollFrame();
          if (tick % 3 == 0) {
            ffiService.sendKeyEvent(down: true, keycode: 27, ascii: 27);
            await Future<void>.delayed(const Duration(milliseconds: 15));
            ffiService.sendKeyEvent(down: false, keycode: 27, ascii: 27);
          }
        }
        expect(ffiService.canSaveState(), isTrue);

        // Pause the session (simulating user opening F5 menu)
        ffiService.setSessionPaused(true);
        expect(ffiService.isSessionPaused, isTrue);

        // Save to Slot 2 AND Slot 3 while paused, then immediately quit without manually unpausing!
        ffiService.saveState(2, 'Paused Save Slot 2');
        ffiService.saveState(3, 'Paused Save Slot 3');
        ffiService.stopSession();

        final samSavesAfterPausedQuit = ffiService.listSavesForGame(
          samGame,
          customConfigPath: testIniPath,
        );
        final slot2 =
            samSavesAfterPausedQuit.where((s) => s.slot == 2).firstOrNull;
        final slot3 =
            samSavesAfterPausedQuit.where((s) => s.slot == 3).firstOrNull;
        expect(
          slot2,
          isNotNull,
          reason:
              'SCUMM Slot 2 saved while paused must flush to disk and survive a subsequent save',
        );
        expect(slot2!.description, equals('Paused Save Slot 2'));
        expect(
          slot3,
          isNotNull,
          reason:
              'SCUMM Slot 3 saved while paused must flush to disk before rapid quit',
        );
        expect(slot3!.description, equals('Paused Save Slot 3'));

        // Part C: Kyra2 Save While Paused + Verify internal Slot 0 ("New Game") is filtered out
        final kyraSpec = installedGameSpecs.firstWhere((s) => s.id == 'kyra2');
        final kyraGame = Game(
          id: kyraSpec.id,
          engineId: kyraSpec.engineId,
          title: 'The Legend of Kyrandia: Hand of Fate',
          path: kyraSpec.path,
          platform: kyraSpec.platform,
          extra: kyraSpec.extra,
        );
        expect(
          ffiService.startSession(
            game: kyraGame,
            globalSettings: const AppSettings(mute: true),
            customConfigPath: testIniPath,
          ),
          isTrue,
        );
        await pumpUntilFirstFrame();

        for (var tick = 0; tick < 60; tick++) {
          if (ffiService.canSaveState()) break;
          await Future<void>.delayed(const Duration(milliseconds: 50));
          ffiService.pollFrame();
          if (tick % 3 == 0) {
            ffiService.sendKeyEvent(down: true, keycode: 27, ascii: 27);
            ffiService.sendKeyEvent(down: true, keycode: 32, ascii: 32);
            ffiService.sendMouseButton(down: true, x: 160, y: 100, button: 1);
            await Future<void>.delayed(const Duration(milliseconds: 15));
            ffiService.sendKeyEvent(down: false, keycode: 27, ascii: 27);
            ffiService.sendKeyEvent(down: false, keycode: 32, ascii: 32);
            ffiService.sendMouseButton(down: false, x: 160, y: 100, button: 1);
          }
        }
        expect(
          ffiService.canSaveState(),
          isTrue,
          reason: 'kyra2 must reach a saveable gameplay state after skipping intro',
        );

        ffiService.setSessionPaused(true);
        await Future<void>.delayed(const Duration(milliseconds: 40));
        expect(
          ffiService.canSaveState(),
          isTrue,
          reason:
              'kyra2 must park inside checkInput() where _isSaveAllowed is true while paused',
        );

        ffiService.saveState(1, 'Kyra2 Paused Save');
        ffiService.stopSession();

        final kyraSaves = ffiService.listSavesForGame(
          kyraGame,
          customConfigPath: testIniPath,
        );
        expect(
          kyraSaves.where((s) => s.slot == 0),
          isEmpty,
          reason: 'kyra2 write-protected internal Slot 0 ("New Game") must be filtered out',
        );
        final kyraSlot1 = kyraSaves.where((s) => s.slot == 1).firstOrNull;
        expect(kyraSlot1, isNotNull);
        expect(kyraSlot1!.description, equals('Kyra2 Paused Save'));
      },
      timeout: const Timeout(Duration(seconds: 60)),
    );

    test(
      'Test 5: Auto Save Slot Verification (Slot 0 Persistence, Exit Autosave & Load)',
      () async {
        Future<void> pumpUntilFirstFrame() async {
          for (var i = 0; i < 60; i++) {
            await Future<void>.delayed(const Duration(milliseconds: 40));
            final f = ffiService.pollFrame();
            if (f != null && f.width > 0 && f.height > 0) return;
          }
        }

        final samSpec = installedGameSpecs.firstWhere((s) => s.id == 'samnmax');
        final samGame = Game(
          id: samSpec.id,
          engineId: samSpec.engineId,
          title: 'Sam & Max Hit the Road',
          path: samSpec.path,
          platform: samSpec.platform,
          extra: samSpec.extra,
        );

        // Step 1: Launch session and advance to saveable state
        expect(
          ffiService.startSession(
            game: samGame,
            globalSettings: const AppSettings(mute: true),
            customConfigPath: testIniPath,
          ),
          isTrue,
        );
        await pumpUntilFirstFrame();

        // Advance game through initial cutscene into gameplay
        for (var tick = 0; tick < 50; tick++) {
          await Future<void>.delayed(const Duration(milliseconds: 40));
          ffiService.pollFrame();
          if (tick % 3 == 0) {
            ffiService.sendKeyEvent(down: true, keycode: 27, ascii: 27);
            await Future<void>.delayed(const Duration(milliseconds: 15));
            ffiService.sendKeyEvent(down: false, keycode: 27, ascii: 27);
          }
        }
        expect(
          ffiService.canSaveState(),
          isTrue,
          reason: 'samnmax must reach a saveable state',
        );

        // Step 2: Test saveState(0, 'E2E Autosave Test')
        ffiService.saveState(0, 'E2E Autosave Test');
        // ignore: avoid_print
        print('=== TEST 5 savesDir contents: ${savesDir.listSync().map((f) => f.path).toList()} ===');

        // Step 3: Query saves and verify autosave is listed with correct properties
        var saves = ffiService.listSavesForGame(
          samGame,
          customConfigPath: testIniPath,
        );
        // ignore: avoid_print
        print('=== TEST 5 SAVES: ${saves.map((s) => "slot=${s.slot},desc=${s.description},isAuto=${s.isAutosave},path=${s.screenshotPath}").toList()} ===');
        var autoSaveEntry = saves.where((s) => s.isAutosave).firstOrNull;
        expect(
          autoSaveEntry,
          isNotNull,
          reason: 'Autosave slot must be found in listSavesForGame()',
        );
        expect(autoSaveEntry!.slot, equals(0));
        expect(autoSaveEntry.isAutosave, isTrue);
        expect(
          autoSaveEntry.description.toLowerCase(),
          contains('autosave'),
        );
        expect(
          autoSaveEntry.screenshotPath,
          isNotNull,
          reason: 'Autosave must have an associated .bmp thumbnail screenshot',
        );
        final autoBmp = File(autoSaveEntry.screenshotPath!);
        expect(
          autoBmp.existsSync(),
          isTrue,
          reason: 'Autosave .bmp thumbnail file must exist on disk',
        );

        // Step 4: Stop session and verify exit autosave preserves state cleanly
        ffiService.stopSession();
        expect(ffiService.isSessionRunning, isFalse);

        saves = ffiService.listSavesForGame(
          samGame,
          customConfigPath: testIniPath,
        );
        autoSaveEntry = saves.where((s) => s.isAutosave).firstOrNull;
        expect(autoSaveEntry, isNotNull);

        // Step 5: Start a new session loading from the Auto Save slot (slot 0)
        expect(
          ffiService.startSession(
            game: samGame,
            globalSettings: const AppSettings(mute: true),
            initialSaveSlot: 0,
            customConfigPath: testIniPath,
          ),
          isTrue,
          reason: 'Starting session with initialSaveSlot: 0 must succeed',
        );
        await pumpUntilFirstFrame();

        // Verify loaded state is running and rendering frames
        int loadedFrames = 0;
        for (var tick = 0; tick < 30; tick++) {
          await Future<void>.delayed(const Duration(milliseconds: 30));
          if (ffiService.pollFrame() != null) {
            loadedFrames++;
          }
        }
        expect(
          loadedFrames,
          greaterThan(0),
          reason: 'Resumed autosave session must render valid frames',
        );

        // Clean up
        ffiService.stopSession();
      },
      timeout: const Timeout(Duration(seconds: 60)),
    );
  });
}
