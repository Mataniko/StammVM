import 'dart:io';
import '../../models/game.dart';
import '../services/config_ini_service.dart';
import '../services/stammvm_ffi_service.dart';

class GameRepository {
  List<Game> _games = [];
  bool _initialized = false;
  bool _isSeededInMemoryOnly = false;

  List<Game> get games => List.unmodifiable(_games);

  Game? getGameById(String id) {
    final idx = _games.indexWhere((g) => g.id == id);
    return idx != -1 ? _games[idx] : null;
  }

  /// Initializes library directly from ScummVM's C++ `ConfMan` (`stammvm_list_targets`).
  List<Game> loadGames({String? customConfigPath, String? customBinaryPath}) {
    if (_initialized && _games.isNotEmpty) {
      return games;
    }

    _isSeededInMemoryOnly = false;
    if (StammVMFfiService.instance.isAvailable) {
      final targets = StammVMFfiService.instance.listConfiguredTargets(
        customConfigPath: customConfigPath,
      );
      if (targets.isNotEmpty) {
        if (customConfigPath == null) {
          final validTargets = targets.where((g) => g.isValid).toList();
          _games = validTargets.isNotEmpty ? validTargets : targets;
        } else {
          _games = targets;
        }
        _initialized = true;
        return games;
      }
    }

    _games = [];
    _initialized = true;
    return games;
  }

  /// Explicitly sets games (used by widget/unit tests for deterministic state hydration).
  void setGames(List<Game> games) {
    _isSeededInMemoryOnly = true;
    _games = games.map((g) => ConfigIniService.populateGameMedia(g)).toList();
    _initialized = true;
  }

  /// Adds or updates games imported from scanning and persists to C++ `ConfMan`.
  List<Game> addGames(List<Game> newGames) {
    final storedGames = <Game>[];
    for (final rawGame in newGames) {
      final existingIdxByIdOrPath = _games.indexWhere((g) =>
          g.id == rawGame.id ||
          (g.path.isNotEmpty &&
              g.path == rawGame.path &&
              g.engineId == rawGame.engineId));
      var gameToStore = rawGame;
      if (existingIdxByIdOrPath == -1 &&
          !_isSeededInMemoryOnly &&
          rawGame.path.isNotEmpty &&
          Directory(rawGame.path).existsSync() &&
          StammVMFfiService.instance.isAvailable) {
        final assignedDomain =
            StammVMFfiService.instance.addGameTarget(rawGame);
        if (assignedDomain != null && assignedDomain.isNotEmpty) {
          gameToStore = rawGame.copyWith(id: assignedDomain);
        }
      } else if (existingIdxByIdOrPath != -1) {
        gameToStore = rawGame.copyWith(id: _games[existingIdxByIdOrPath].id);
      }
      final newGame = ConfigIniService.populateGameMedia(gameToStore);
      final existingIdx = _games.indexWhere((g) => g.id == newGame.id);
      if (existingIdx != -1) {
        _games[existingIdx] = newGame;
      } else {
        _games.add(newGame);
      }
      storedGames.add(newGame);
    }
    return storedGames;
  }

  /// Updates a game in the repository and persists any spec overrides via C++ `ConfMan`.
  void updateGame(Game updated) {
    final idx = _games.indexWhere((g) => g.id == updated.id);
    if (idx != -1) {
      _games[idx] = updated;
      if (!_isSeededInMemoryOnly) {
        ConfigIniService.saveGameOverrides(updated);
      }
    }
  }

  /// Refreshes a single game's save slot metadata from native save files.
  Game? refreshGameSaveMetadata(String gameId) {
    final idx = _games.indexWhere((g) => g.id == gameId);
    if (idx == -1) return null;
    final refreshed = ConfigIniService.refreshGameSaveMetadata(_games[idx]);
    _games[idx] = refreshed;
    return refreshed;
  }

  /// Re-resolves local media assets (`heroImagePath`, `logoImagePath`, `boxArtPath`)
  /// for [gameId] from the writable cache and bundled media directories.
  ///
  /// When [clearMissing] is `true`, assets that no longer exist on disk are
  /// cleared to `null` instead of retaining stale paths.
  Game? refreshGameMedia(String gameId, {bool clearMissing = false}) {
    final idx = _games.indexWhere((g) => g.id == gameId);
    if (idx == -1) return null;
    final g = _games[idx];
    final media = ConfigIniService.resolveMediaAssets(g.id, g.engineId);

    final Game updated;
    if (clearMissing) {
      updated = Game(
        id: g.id,
        engineId: g.engineId,
        title: g.title,
        path: g.path,
        platform: g.platform,
        extra: g.extra,
        guiOptions: g.guiOptions,
        releaseYear: g.releaseYear,
        developer: g.developer,
        lastPlayed: g.lastPlayed,
        isFavorite: g.isFavorite,
        coverAccent: g.coverAccent,
        tagline: g.tagline,
        synopsis: g.synopsis,
        timePlayed: g.timePlayed,
        isValid: g.isValid,
        heroImagePath: media.heroImagePath,
        logoImagePath: media.logoImagePath,
        screenshotPaths: media.screenshotPaths.isNotEmpty
            ? media.screenshotPaths
            : g.screenshotPaths,
        boxArtPath: media.boxArtPath,
        saveSlotName: g.saveSlotName,
        saveScreenshotPath: g.saveScreenshotPath,
        saveSlotIndex: g.saveSlotIndex,
        latestSaveSlot: g.latestSaveSlot,
        saveSnapshots: g.saveSnapshots,
        videoFilter: g.videoFilter,
        soundHardware: g.soundHardware,
        dialogueMode: g.dialogueMode,
        windowOrTouchMode: g.windowOrTouchMode,
        overriddenFields: g.overriddenFields,
        extraGuiOptions: g.extraGuiOptions,
      );
    } else {
      updated = g.copyWith(
        heroImagePath: media.heroImagePath ?? g.heroImagePath,
        logoImagePath: media.logoImagePath ?? g.logoImagePath,
        boxArtPath: media.boxArtPath ?? g.boxArtPath,
        screenshotPaths: media.screenshotPaths.isNotEmpty
            ? media.screenshotPaths
            : g.screenshotPaths,
      );
    }
    _games[idx] = updated;
    return updated;
  }

  /// Removes a game from the library and from C++ `ConfMan` by ID.
  void removeGame(String gameId) {
    _games.removeWhere((g) => g.id == gameId);
    if (!_isSeededInMemoryOnly && StammVMFfiService.instance.isAvailable) {
      StammVMFfiService.instance.removeGameTarget(gameId);
    }
  }

  /// Toggles favorite status for a given game ID.
  bool toggleFavorite(String gameId) {
    final idx = _games.indexWhere((g) => g.id == gameId);
    if (idx != -1) {
      final updated = _games[idx].copyWith(isFavorite: !_games[idx].isFavorite);
      _games[idx] = updated;
      return updated.isFavorite;
    }
    return false;
  }
}
