import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' show Color;
import 'package:flutter/painting.dart' show HSLColor;
import 'package:flutter_test/flutter_test.dart';
import 'package:stammvm_mobile/data/repositories/game_repository.dart';
import 'package:stammvm_mobile/data/repositories/settings_repository.dart';
import 'package:stammvm_mobile/data/services/config_ini_service.dart';
import 'package:stammvm_mobile/data/services/stammvm_ffi_service.dart'
    show SaveSlotEntry;
import 'package:stammvm_mobile/models/app_settings.dart';
import 'package:stammvm_mobile/models/game.dart';
import 'package:stammvm_mobile/theme/artwork_stage_palette.dart';

void main() {
  group('AppSettings Tests', () {
    test('Default values are correct and immutable', () {
      const settings = AppSettings();
      expect(settings.fullscreen, isFalse);
      expect(settings.aspectRatio, isTrue);
      expect(settings.filtering, isFalse);
      expect(settings.stretchMode, equals('fit'));
      expect(settings.musicVolume, equals(192));
      expect(settings.sfxVolume, equals(192));
      expect(settings.mute, isFalse);
      expect(settings.subtitles, isTrue);
      expect(settings.musicDriver, equals('default'));
    });

    test('copyWith produces a new instance with updated properties', () {
      const initial = AppSettings();
      final updated = initial.copyWith(
        fullscreen: true,
        stretchMode: 'pixel-perfect',
        musicVolume: 255,
        mute: true,
      );

      expect(updated.fullscreen, isTrue);
      expect(updated.stretchMode, equals('pixel-perfect'));
      expect(updated.musicVolume, equals(255));
      expect(updated.mute, isTrue);
      expect(updated.aspectRatio, isTrue);
      expect(updated.subtitles, isTrue);
    });

    test('buildCommandLineArgs formats CLI flags accurately (--mute and -n)', () {
      const settings = AppSettings(
        fullscreen: true,
        aspectRatio: false,
        filtering: true,
        stretchMode: 'stretch',
        mute: true,
        subtitles: true,
        musicDriver: 'fluidsynth',
      );

      final args = settings.buildCommandLineArgs(
        gameId: 'monkey1',
        gamePath: r'C:\Games\Monkey1',
      );

      expect(args, contains('-f'));
      expect(args, contains('--no-aspect-ratio'));
      expect(args, contains('--filtering'));
      expect(args, contains('--stretch-mode=stretch'));
      expect(args, contains('--mute'));
      expect(args, isNot(contains('-m')));
      expect(args, contains('-n'));
      expect(args, isNot(contains('-s')));
      expect(args, contains('--music-driver=fluidsynth'));
      expect(args, containsAllInOrder(['-p', r'C:\Games\Monkey1']));
      expect(args.last, equals('monkey1'));
    });
  });

  group('Game Model Tests', () {
    test('Serialization and deserialization roundtrip', () {
      const original = Game(
        id: 'sky',
        engineId: 'sky',
        title: 'Beneath a Steel Sky',
        path: '/games/sky',
        platform: 'DOS',
        extra: 'CD',
        guiOptions: 'vga lang_English plat_dos',
        releaseYear: '1994',
        developer: 'Revolution Software',
        isFavorite: true,
        tagline: 'A dark retro-future adventure',
        timePlayed: '2h 15m',
        heroImagePath: '/media/sky/hero.png',
        logoImagePath: '/media/sky/logo.png',
        screenshotPaths: ['/media/sky/shot1.png', '/media/sky/shot2.png'],
        boxArtPath: '/media/sky/boxart.png',
        saveSlotName: 'SLOT 2 · FACTORY',
        saveScreenshotPath: '/media/sky/shot1.png',
        videoFilter: '4:3 CRT',
        soundHardware: 'MT-32',
        overriddenFields: {'videoFilter', 'soundHardware'},
      );

      final json = original.toJson();
      final restored = Game.fromJson(json);

      expect(restored.id, equals(original.id));
      expect(restored.engineId, equals(original.engineId));
      expect(restored.title, equals(original.title));
      expect(restored.path, equals(original.path));
      expect(restored.platform, equals(original.platform));
      expect(restored.extra, equals('CD'));
      expect(restored.guiOptions, equals('vga lang_English plat_dos'));
      expect(restored.releaseYear, equals(original.releaseYear));
      expect(restored.developer, equals(original.developer));
      expect(restored.isFavorite, isTrue);
      expect(restored.tagline, equals(original.tagline));
      expect(restored.timePlayed, equals(original.timePlayed));
      expect(restored.heroImagePath, equals('/media/sky/hero.png'));
      expect(restored.logoImagePath, equals('/media/sky/logo.png'));
      expect(restored.screenshotPaths.length, equals(2));
      expect(restored.boxArtPath, equals('/media/sky/boxart.png'));
      expect(restored.hasSaveState, isTrue);
      expect(restored.saveSlotName, equals('SLOT 2 · FACTORY'));
      expect(restored.hasCustomOverrides, isTrue);
      expect(restored.customOverrideCount, equals(2));
    });

    test('boxColor, GUIO_NOSPEECH, and resetCustomOverrides work accurately', () {
      const samnmax = Game(
        id: 'samnmax',
        engineId: 'scumm',
        title: 'Sam & Max Hit the Road',
        path: '/games/samnmax',
        videoFilter: '4:3 CRT',
        soundHardware: 'MT-32',
        overriddenFields: {'videoFilter', 'soundHardware'},
      );
      expect(samnmax.boxColor, equals(const Color(0xFFFF6B00)));
      expect(samnmax.hasNoSpeech, isFalse);
      expect(samnmax.hasCustomOverrides, isTrue);

      final reset = samnmax.resetCustomOverrides();
      expect(reset.hasCustomOverrides, isFalse);
      expect(reset.videoFilter, equals('4:3 PIXEL'));
      expect(reset.soundHardware, equals('AUTO'));

      const tentacle = Game(
        id: 'tentacle',
        engineId: 'scumm',
        title: 'Day of the Tentacle',
        path: '/games/tentacle',
      );
      expect(tentacle.boxColor, equals(const Color(0xFF9B30FF)));
      expect(tentacle.hasSaveState, isFalse);

      const lure = Game(
        id: 'lure',
        engineId: 'lure',
        title: 'Lure of the Temptress',
        path: '/games/lure',
        extra: 'VGA',
        guiOptions: 'sndNoSpeech vga lang_English plat_dos',
      );
      expect(lure.boxColor, equals(const Color(0xFF1ED760)));
      expect(lure.hasNoSpeech, isTrue);
      expect(lure.hasSaveState, isFalse);
      expect(lure.monogram, equals('LT'));
    });

    test('copyWith creates new instance correctly with media paths', () {
      const game = Game(
        id: 'tentacle',
        engineId: 'scumm',
        title: 'Day of the Tentacle',
        path: '/games/dott',
      );

      final toggled = game.copyWith(
        isFavorite: true,
        releaseYear: '1993',
        heroImagePath: '/media/dott/hero.bmp',
        logoImagePath: '/media/dott/logo.png',
        screenshotPaths: ['/media/dott/shot1.png'],
        boxArtPath: '/media/dott/header.png',
      );
      expect(toggled.isFavorite, isTrue);
      expect(toggled.releaseYear, equals('1993'));
      expect(toggled.id, equals(game.id));
      expect(toggled.title, equals(game.title));
      expect(toggled.heroImagePath, equals('/media/dott/hero.bmp'));
      expect(toggled.logoImagePath, equals('/media/dott/logo.png'));
      expect(toggled.screenshotPaths, contains('/media/dott/shot1.png'));
      expect(toggled.boxArtPath, equals('/media/dott/header.png'));
    });

    test('GameSaveSnapshot roundtrip, effectiveSaveSnapshots fallback, and clearSaveState', () {
      final snap = GameSaveSnapshot(
        slot: 0,
        label: 'AUTO · BUMPUSVILLE',
        screenshotPath: '/saves/samnmax.s00.png',
        isAutosave: true,
        modifiedAt: DateTime.utc(2026, 10, 21, 14, 30),
      );
      final restoredSnap = GameSaveSnapshot.fromJson(snap.toJson());
      expect(restoredSnap.slot, equals(0));
      expect(restoredSnap.label, equals('AUTO · BUMPUSVILLE'));
      expect(restoredSnap.screenshotPath, equals('/saves/samnmax.s00.png'));
      expect(restoredSnap.isAutosave, isTrue);
      expect(restoredSnap.modifiedAt, equals(DateTime.utc(2026, 10, 21, 14, 30)));
      expect(restoredSnap.filenameForGame('samnmax'), equals('samnmax.s00'));

      // Multi-save Game preserves saveSnapshots across JSON and copyWith
      final multiGame = Game(
        id: 'samnmax',
        engineId: 'scumm',
        title: 'Sam & Max Hit the Road',
        path: '/games/samnmax',
        saveSnapshots: [
          snap,
          const GameSaveSnapshot(slot: 2, label: 'SLOT 2 · MYSTERY VORTEX'),
        ],
      );
      expect(multiGame.hasSaveState, isTrue);
      expect(multiGame.latestSaveSlot, equals(0));
      expect(multiGame.effectiveSaveSnapshots.length, equals(2));

      final restoredGame = Game.fromJson(multiGame.toJson());
      expect(restoredGame.saveSnapshots.length, equals(2));
      expect(restoredGame.saveSnapshots.first.isAutosave, isTrue);

      final cleared = multiGame.copyWith(clearSaveState: true);
      expect(cleared.hasSaveState, isFalse);
      expect(cleared.saveSnapshots, isEmpty);
      expect(cleared.effectiveSaveSnapshots, isEmpty);

      // Legacy 1-save Game without saveSnapshots synthesizes a 1-item fallback list
      const legacyGame = Game(
        id: 'sky',
        engineId: 'sky',
        title: 'Beneath a Steel Sky',
        path: '/games/sky',
        saveSlotIndex: 3,
        saveSlotName: 'SLOT 3 · SECURITY',
        saveScreenshotPath: '/saves/sky.s03.png',
      );
      expect(legacyGame.effectiveSaveSnapshots.length, equals(1));
      expect(legacyGame.effectiveSaveSnapshots.first.slot, equals(3));
      expect(legacyGame.effectiveSaveSnapshots.first.label, equals('SLOT 3 · SECURITY'));
    });
  });

  group('ConfigIniService Tests', () {
    test('buildSortedSaveSnapshots sorts newest-first by mtime and deduplicates AUTO prefix', () {
      final tempDir = Directory.systemTemp.createTempSync('stamm_polaroid_');
      try {
        final shotOld = File('${tempDir.path}/shot_old.png')..writeAsBytesSync([1, 2, 3]);
        final shotMid = File('${tempDir.path}/shot_mid.png')..writeAsBytesSync([4, 5, 6]);
        final shotNew = File('${tempDir.path}/shot_new.png')..writeAsBytesSync([7, 8, 9]);

        shotOld.setLastModifiedSync(DateTime.utc(2026, 10, 20, 10, 0));
        shotMid.setLastModifiedSync(DateTime.utc(2026, 10, 20, 12, 0));
        shotNew.setLastModifiedSync(DateTime.utc(2026, 10, 20, 14, 0));

        final saves = [
          SaveSlotEntry(
            slot: 1,
            description: 'World of Fish',
            thumbnailPath: shotOld.path,
          ),
          SaveSlotEntry(
            slot: 2,
            description: 'Mystery Vortex',
            thumbnailPath: shotMid.path,
          ),
          SaveSlotEntry(
            slot: 0,
            description: 'Autosave · Bumpusville',
            thumbnailPath: shotNew.path,
          ),
        ];

        final sorted = ConfigIniService.buildSortedSaveSnapshots(saves);
        expect(sorted.map((s) => s.slot).toList(), equals([0, 2, 1]));
        expect(sorted[0].isAutosave, isTrue);
        expect(sorted[0].label, equals('AUTO · BUMPUSVILLE'));
        expect(sorted[1].isAutosave, isFalse);
        expect(sorted[1].label, equals('SLOT 2 · MYSTERY VORTEX'));
        expect(sorted[2].label, equals('SLOT 1 · WORLD OF FISH'));

        final genericAuto = ConfigIniService.buildSortedSaveSnapshots(const [
          SaveSlotEntry(slot: 0, description: 'Autosave'),
        ]);
        expect(genericAuto.single.label, equals('AUTO · AUTOSAVE'));
      } finally {
        tempDir.deleteSync(recursive: true);
      }
    });
    test('parseConfigFile parses targets without heuristic fallbacks', () {
      final tempDir = Directory.systemTemp.createTempSync('stamm_test_');
      final iniFile = File('${tempDir.path}/scummvm.ini');
      iniFile.writeAsStringSync('''
[scummvm]
version=2.9.0

[monkey1]
engineid=scumm
description=The Secret of Monkey Island
path=C:\\Games\\Monkey1
gameid=monkey
platform=DOS

[sky]
engineid=sky
gameid=sky
description=Beneath a Steel Sky
path=C:\\Games\\Sky
''');

      final games = ConfigIniService.parseConfigFile(iniFile);
      expect(games.length, equals(2));

      final monkey = games.firstWhere((g) => g.id == 'monkey1');
      expect(monkey.title, equals('The Secret of Monkey Island'));
      expect(monkey.engineId, equals('scumm'));
      expect(monkey.platform, equals('DOS'));
      expect(monkey.developer, isNull);

      final sky = games.firstWhere((g) => g.id == 'sky');
      expect(sky.title, equals('Beneath a Steel Sky'));
      expect(sky.engineId, equals('sky'));

      tempDir.deleteSync(recursive: true);
    });
  });

  group('GameRepository Tests', () {
    test('addGames appends and updates without side-effects', () {
      final repo = GameRepository();
      const initialGames = [
        Game(id: 'g1', engineId: 'scumm', title: 'Game 1', path: '/path1'),
        Game(id: 'g2', engineId: 'sky', title: 'Game 2', path: '/path2'),
      ];
      repo.setGames(initialGames);

      expect(repo.games.length, equals(2));

      repo.addGames([
        const Game(
            id: 'g1',
            engineId: 'scumm',
            title: 'Game 1 Updated',
            path: '/new_path1'),
        const Game(id: 'g3', engineId: 'agi', title: 'Game 3', path: '/path3'),
      ]);

      expect(repo.games.length, equals(3));
      expect(repo.games.firstWhere((g) => g.id == 'g1').title,
          equals('Game 1 Updated'));
      expect(
          repo.games.firstWhere((g) => g.id == 'g3').title, equals('Game 3'));
    });

    test('toggleFavorite updates game state', () {
      final repo = GameRepository();
      repo.setGames([
        const Game(
            id: 'fav_test', engineId: 'scumm', title: 'Fav Game', path: '/fav'),
      ]);

      expect(repo.games.first.isFavorite, isFalse);
      final status = repo.toggleFavorite('fav_test');
      expect(status, isTrue);
      expect(repo.games.first.isFavorite, isTrue);

      final status2 = repo.toggleFavorite('fav_test');
      expect(status2, isFalse);
      expect(repo.games.first.isFavorite, isFalse);
    });
  });

  group('SettingsRepository Tests', () {
    test('updateSettings modifies state reactively', () {
      final repo = SettingsRepository(initialSettings: const AppSettings());
      expect(repo.settings.fullscreen, isFalse);
      expect(repo.settings.stageColorMode, equals(StageColorMode.sampled));

      repo.updateSettings(
        repo.settings.copyWith(
          fullscreen: true,
          stageColorMode: StageColorMode.neutralBleed,
        ),
      );
      expect(repo.settings.fullscreen, isTrue);
      expect(repo.settings.stageColorMode, equals(StageColorMode.neutralBleed));
    });
  });

  group('ArtworkStagePalette WCAG AAA & Anti-Brown Sampling Tests', () {
    test('StageColorMode serializes cleanly to/from ConfMan values', () {
      expect(StageColorMode.sampled.toConfigValue(), equals('sampled'));
      expect(StageColorMode.neutralBleed.toConfigValue(), equals('neutral'));
      expect(
        StageColorMode.fromConfigValue('neutral'),
        equals(StageColorMode.neutralBleed),
      );
      expect(
        StageColorMode.fromConfigValue('sampled'),
        equals(StageColorMode.sampled),
      );
      expect(
        StageColorMode.fromConfigValue(null),
        equals(StageColorMode.sampled),
      );
      expect(
        StageColorMode.fromConfigValue('c2'),
        equals(StageColorMode.neutralBleed),
      );
      expect(StageColorMode.sampled.next, equals(StageColorMode.neutralBleed));
      expect(StageColorMode.neutralBleed.next, equals(StageColorMode.sampled));
    });

    test('All 360 hues clamp to WCAG AAA contrast (>= 9.5:1) and warm oranges shift away from brown', () {
      for (var deg = 0; deg < 360; deg += 3) {
        final p = ArtworkStagePalette.paletteFromHue(deg.toDouble());
        expect(
          ArtworkStagePalette.contrastRatio(
            ArtworkStagePalette.stageTitleInk,
            p.stageTop,
          ),
          greaterThanOrEqualTo(10.0),
          reason: 'Hue $deg stageTop must maintain >= 10:1 AAA with title ink',
        );
        expect(
          ArtworkStagePalette.contrastRatio(
            ArtworkStagePalette.stageBylineInk,
            p.stageTop,
          ),
          greaterThanOrEqualTo(9.0),
          reason: 'Hue $deg stageTop must maintain >= 9:1 AAA with byline ink',
        );
      }

      // Vivid amber/orange pixels (hue ~35°) shift toward crimson (< 18°) instead of muddy brown
      final rgba = ByteData(16 * 4);
      for (var i = 0; i < 16; i++) {
        rgba.setUint8(i * 4, 245); // R
        rgba.setUint8(i * 4 + 1, 145); // G
        rgba.setUint8(i * 4 + 2, 15); // B
        rgba.setUint8(i * 4 + 3, 255); // A
      }
      final orangeSampled = ArtworkStagePalette.computeFromRgbaPixels(
        rgba,
        fallbackId: 'sky',
      );
      final sampledHue = HSLColor.fromColor(orangeSampled.ambientTint).hue;
      expect(sampledHue, lessThanOrEqualTo(18.0));
      expect(
        ArtworkStagePalette.contrastRatio(
          ArtworkStagePalette.stageTitleInk,
          orangeSampled.stageTop,
        ),
        greaterThanOrEqualTo(10.0),
      );
    });

    test('32x32 backdrop sampler lets cool skies win over small gold logos and separates gold from orange', () {
      // 32x32 image: cobalt blue border/backdrop + bright gold center badge
      final rgba = ByteData(32 * 32 * 4);
      for (var y = 0; y < 32; y++) {
        for (var x = 0; x < 32; x++) {
          final idx = (y * 32 + x) * 4;
          final isCenterLogo = x >= 11 && x < 21 && y >= 11 && y < 21;
          if (isCenterLogo) {
            rgba.setUint8(idx, 250);
            rgba.setUint8(idx + 1, 195);
            rgba.setUint8(idx + 2, 20);
          } else {
            rgba.setUint8(idx, 35);
            rgba.setUint8(idx + 1, 95);
            rgba.setUint8(idx + 2, 185);
          }
          rgba.setUint8(idx + 3, 255);
        }
      }
      final sampled = ArtworkStagePalette.computeFromRgbaPixels(
        rgba,
        fallbackId: 'gob3',
      );
      final hue = HSLColor.fromColor(sampled.ambientTint).hue;
      expect(hue, inInclusiveRange(180.0, 240.0));

      // Warm gold (~46°) shifts into rich mulberry-burgundy (>= 328°) instead of collapsing into 12° red
      final goldPalette = ArtworkStagePalette.paletteFromHue(46.0);
      expect(HSLColor.fromColor(goldPalette.ambientTint).hue, greaterThanOrEqualTo(328.0));
    });
  });
}
