import 'dart:io';
import 'package:flutter/painting.dart';
import '../../models/app_settings.dart';
import '../../models/game.dart';
import 'artwork_cache_service.dart';
import 'stammvm_ffi_service.dart';

/// Pure facade over ScummVM's C++ `ConfMan` and `SaveFileManager` via [StammVMFfiService],
/// paired with UI media cache asset resolution (user writable cache first,
/// falling back per-asset to bundled `data/media_cache/<gameId>/`).
class ConfigIniService {
  /// Resolves media assets for a given game ID and engine ID from the writable
  /// user media cache and bundled `data/media_cache`, and queries C++
  /// `SaveFileManager` (`stammvm_list_saves`) for real save slot metadata.
  static Game populateGameMedia(
    Game game, {
    String? customConfigPath,
  }) {
    final lowerId = game.id.toLowerCase();
    final isLureGame = lowerId == 'lure' || lowerId.startsWith('lure-');
    final userMedia = _resolveMediaAssetsFromRoot(
      ArtworkCacheService.resolveWritableCacheRoot(),
      game.id,
      game.engineId,
      preferUserHeroFirst: true,
    );
    final hasUserCachedArt = userMedia.heroImagePath != null ||
        userMedia.logoImagePath != null ||
        userMedia.boxArtPath != null;
    final isNoArtGame = isLureGame && !hasUserCachedArt;
    final media = isNoArtGame
        ? (
            heroImagePath: null,
            logoImagePath: null,
            screenshotPaths: <String>[],
            boxArtPath: null,
          )
        : resolveMediaAssets(game.id, game.engineId);

    final effectiveScreenshots = media.screenshotPaths.isNotEmpty
        ? media.screenshotPaths
        : game.screenshotPaths;

    String? saveSlotName = game.saveSlotName;
    String? saveScreenshotPath = game.saveScreenshotPath;
    int? saveSlotIndex = game.saveSlotIndex;
    List<GameSaveSnapshot>? saveSnapshots;

    // Query real save states & engine extra options via C++ MetaEngine when game path exists on disk.
    bool shouldClearSaveState = false;
    List<ExtraGuiOption> extraGuiOptions = game.extraGuiOptions;
    Set<String> overriddenFields = game.overriddenFields;
    if (game.path.isNotEmpty &&
        Directory(game.path).existsSync() &&
        StammVMFfiService.instance.isAvailable) {
      final realSaves = StammVMFfiService.instance.listSavesForGame(
        game,
        customConfigPath: customConfigPath,
      );
      if (realSaves.isNotEmpty) {
        final snapshots = buildSortedSaveSnapshots(realSaves);
        saveSnapshots = snapshots;
        final mostRecent = snapshots.first;
        saveSlotIndex = mostRecent.slot;
        saveSlotName = mostRecent.label;
        saveScreenshotPath = mostRecent.screenshotPath;
      } else {
        saveSlotIndex = null;
        saveSlotName = null;
        saveScreenshotPath = null;
        saveSnapshots = const [];
        shouldClearSaveState = true;
      }

      if (extraGuiOptions.isEmpty) {
        extraGuiOptions = StammVMFfiService.instance.getExtraGuiOptionsForGame(
          game,
          customConfigPath: customConfigPath,
        );
      }
      if (extraGuiOptions.any((o) => o.isOverridden)) {
        overriddenFields = {
          ...overriddenFields,
          for (final o in extraGuiOptions)
            if (o.isOverridden) 'extra:${o.configKey}',
        };
      }
    }

    var guiOptions = game.guiOptions;
    if (guiOptions.isEmpty &&
        (isLureGame ||
            (game.extra.toUpperCase().contains('VGA') &&
                !game.extra.toUpperCase().contains('CD')) ||
            game.extra.toUpperCase().contains('FLOPPY'))) {
      guiOptions = 'sndNoSpeech vga lang_English plat_dos';
    }

    return game.copyWith(
      guiOptions: guiOptions,
      heroImagePath: game.heroImagePath ?? media.heroImagePath,
      logoImagePath: game.logoImagePath ?? media.logoImagePath,
      screenshotPaths: effectiveScreenshots,
      boxArtPath: game.boxArtPath ?? media.boxArtPath,
      saveSlotName: saveSlotName,
      saveScreenshotPath: saveScreenshotPath,
      saveSlotIndex: saveSlotIndex,
      latestSaveSlot: saveSlotIndex,
      saveSnapshots: saveSnapshots,
      clearSaveState: shouldClearSaveState,
      overriddenFields: overriddenFields,
      extraGuiOptions: extraGuiOptions,
    );
  }

  /// Refreshes a game's save slot metadata from native C++ save files after saving in-game.
  static Game refreshGameSaveMetadata(Game game) {
    if (!StammVMFfiService.instance.isAvailable) return game;
    final realSaves = StammVMFfiService.instance.listSavesForGame(game);
    if (realSaves.isEmpty) {
      return game.copyWith(clearSaveState: true);
    }
    final snapshots = buildSortedSaveSnapshots(realSaves);
    final latest = snapshots.first;
    return game.copyWith(
      saveSlotIndex: latest.slot,
      latestSaveSlot: latest.slot,
      saveSlotName: latest.label,
      saveScreenshotPath: latest.screenshotPath,
      saveSnapshots: snapshots,
    );
  }

  /// Builds [GameSaveSnapshot] entries sorted newest-first by screenshot modification timestamp.
  static List<GameSaveSnapshot> buildSortedSaveSnapshots(
    List<SaveSlotEntry> saves,
  ) {
    if (saves.isEmpty) return const [];

    final snapshots = <GameSaveSnapshot>[];
    for (final s in saves) {
      final path = s.screenshotPath;
      DateTime? mtime;
      if (path != null && path.isNotEmpty) {
        try {
          final file = File(path);
          if (file.existsSync()) {
            mtime = file.lastModifiedSync();
            try {
              FileImage(file).evict().ignore();
            } catch (_) {}
          }
        } catch (_) {}
      }

      snapshots.add(
        GameSaveSnapshot(
          slot: s.slot,
          label: _formatSnapshotLabel(s),
          screenshotPath: (path != null && path.isNotEmpty) ? path : null,
          isAutosave: s.isAutosave,
          modifiedAt: mtime,
        ),
      );
    }

    snapshots.sort((a, b) {
      final aTime = a.modifiedAt;
      final bTime = b.modifiedAt;
      if (aTime != null && bTime != null) {
        final cmp = bTime.compareTo(aTime);
        if (cmp != 0) return cmp;
      } else if (aTime != null) {
        return -1;
      } else if (bTime != null) {
        return 1;
      }
      if (a.isAutosave != b.isAutosave) {
        return a.isAutosave ? -1 : 1;
      }
      return b.slot.compareTo(a.slot);
    });

    return snapshots;
  }

  static String _formatSnapshotLabel(SaveSlotEntry s) {
    final raw = s.description.trim();
    if (s.isAutosave) {
      final stripped = raw
          .replaceFirst(
            RegExp(r'^autosave\s*[·\-:]\s*', caseSensitive: false),
            '',
          )
          .trim();
      if (stripped.isEmpty || stripped.toLowerCase() == 'autosave') {
        return 'AUTO · AUTOSAVE';
      }
      return 'AUTO · ${stripped.toUpperCase()}';
    }
    final cleanDesc = raw.isEmpty ? 'SAVED STATE' : raw.toUpperCase();
    return 'SLOT ${s.slot} · $cleanDesc';
  }

  static String _tryResolveExeDir() {
    try {
      return File(Platform.resolvedExecutable).parent.path;
    } catch (_) {
      return '';
    }
  }

  /// Finds available media assets for a game ID, checking the writable user
  /// media cache first and falling back per-asset to bundled `data/media_cache/`.
  static ({
    String? heroImagePath,
    String? logoImagePath,
    List<String> screenshotPaths,
    String? boxArtPath,
  }) resolveMediaAssets(String gameId, [String engineId = '']) {
    final userMedia = _resolveMediaAssetsFromRoot(
      ArtworkCacheService.resolveWritableCacheRoot(),
      gameId,
      engineId,
      preferUserHeroFirst: true,
    );

    final exeDir = _tryResolveExeDir();
    final exeParentDir = exeDir.isNotEmpty ? Directory(exeDir).parent.path : '';
    final candidatesDirs = <String>{
      if (exeParentDir.isNotEmpty) exeParentDir,
      if (exeDir.isNotEmpty) exeDir,
      Directory.current.path,
      Directory.current.parent.path,
      Directory.current.parent.parent.path,
    };

    Directory? bundledCacheDir;
    for (final base in candidatesDirs) {
      final d = Directory(
          '$base${Platform.pathSeparator}data${Platform.pathSeparator}media_cache');
      if (d.existsSync()) {
        bundledCacheDir = d;
        break;
      }
    }

    final bundledMedia = _resolveMediaAssetsFromRoot(
      bundledCacheDir,
      gameId,
      engineId,
      preferUserHeroFirst: false,
    );

    return (
      heroImagePath: userMedia.heroImagePath ?? bundledMedia.heroImagePath,
      logoImagePath: userMedia.logoImagePath ?? bundledMedia.logoImagePath,
      screenshotPaths: userMedia.screenshotPaths.isNotEmpty
          ? userMedia.screenshotPaths
          : bundledMedia.screenshotPaths,
      boxArtPath: userMedia.boxArtPath ?? bundledMedia.boxArtPath,
    );
  }

  static ({
    String? heroImagePath,
    String? logoImagePath,
    List<String> screenshotPaths,
    String? boxArtPath,
  }) _resolveMediaAssetsFromRoot(
    Directory? mediaCacheDir,
    String gameId,
    String engineId, {
    required bool preferUserHeroFirst,
  }) {
    if (mediaCacheDir == null || !mediaCacheDir.existsSync()) {
      return (
        heroImagePath: null,
        logoImagePath: null,
        screenshotPaths: <String>[],
        boxArtPath: null
      );
    }

    final lowerGameId = gameId.toLowerCase();
    final searchIds = <String>{
      lowerGameId,
      if (lowerGameId.contains('-')) lowerGameId.split('-').first,
      if (lowerGameId == 'monkey1') 'monkey',
      if (lowerGameId == 'beneath') 'sky',
      if (engineId.isNotEmpty) engineId.toLowerCase(),
    };

    Directory? targetGameDir;
    for (final id in searchIds) {
      final dir = Directory('${mediaCacheDir.path}${Platform.pathSeparator}$id');
      if (dir.existsSync()) {
        targetGameDir = dir;
        break;
      }
    }

    if (targetGameDir == null) {
      return (
        heroImagePath: null,
        logoImagePath: null,
        screenshotPaths: <String>[],
        boxArtPath: null
      );
    }

    String? findFirstExisting(List<String> filenames) {
      for (final fn in filenames) {
        final f = File('${targetGameDir!.path}${Platform.pathSeparator}$fn');
        if (f.existsSync()) return f.absolute.path;
      }
      return null;
    }

    final heroImagePath = findFirstExisting(
      preferUserHeroFirst
          ? const [
              'hero.png',
              'hero.jpg',
              'hero.webp',
              'hero.bmp',
              'fanart.jpg',
              'fanart.png',
              'fanart.webp',
              'header.jpg',
              'header.png',
              'header.webp',
              'fanart.bmp',
              'header.bmp',
            ]
          : const [
              'fanart.jpg',
              'fanart.png',
              'header.jpg',
              'header.png',
              'hero.png',
              'hero.jpg',
              'hero.webp',
              'hero.bmp',
              'fanart.bmp',
              'header.bmp',
            ],
    );

    final logoImagePath = findFirstExisting(const [
      'logo.png',
      'logo.webp',
      'logo.jpg',
      'logo.bmp',
    ]);

    final boxArtPath = findFirstExisting(const [
      'cover.png',
      'cover.jpg',
      'cover.webp',
      'cover.bmp',
      'header.png',
      'header.jpg',
      'header.webp',
      'header.bmp',
      'hero.png',
      'hero.jpg',
      'hero.webp',
      'hero.bmp',
    ]);

    final List<String> screenshotPaths = [];
    for (int i = 1; i <= 10; i++) {
      final shot = findFirstExisting([
        'screenshot_$i.png',
        'screenshot_$i.bmp',
        'screenshot_$i.jpg',
        'screenshot_$i.webp',
      ]);
      if (shot != null) {
        screenshotPaths.add(shot);
      }
    }

    return (
      heroImagePath: heroImagePath,
      logoImagePath: logoImagePath,
      screenshotPaths: screenshotPaths,
      boxArtPath: boxArtPath,
    );
  }

  /// Loads configured game targets directly through ScummVM's C++ `ConfMan` (`stammvm_list_targets`).
  static List<Game> parseConfigFile([File? configFile]) {
    if (configFile != null && !configFile.existsSync()) return const [];
    return StammVMFfiService.instance.listConfiguredTargets(
      customConfigPath: configFile?.path,
    );
  }

  /// Persists per-game Printed Spec Sticker overrides via ScummVM's C++ `ConfMan`.
  static void saveGameOverrides(Game game) {
    StammVMFfiService.instance.saveGameOverrides(game);
  }

  /// Loads global [AppSettings] via ScummVM's C++ `ConfMan` (`[scummvm]`).
  static AppSettings loadGlobalSettings() {
    return StammVMFfiService.instance.loadGlobalSettings();
  }

  /// Persists global [AppSettings] via ScummVM's C++ `ConfMan` (`[scummvm]`).
  static void saveGlobalSettings(AppSettings settings) {
    StammVMFfiService.instance.saveGlobalSettings(settings);
  }
}
