import 'dart:async';
import 'package:flutter/foundation.dart';
import '../data/repositories/game_repository.dart';
import '../data/repositories/settings_repository.dart';
import '../data/services/artwork_cache_service.dart';
import '../data/services/process_launcher_service.dart';
import '../data/services/stammvm_ffi_service.dart';
import '../domain/models/launch_result.dart';
import '../models/app_settings.dart';
import '../models/game.dart';
import '../theme/artwork_stage_palette.dart';

enum DesktopViewMode { hero, grid, table }

enum GroupByMode { engine, none, favorites }

typedef LibraryFilterChip = ({String key, String label});

class LibraryViewModel extends ChangeNotifier {
  final GameRepository _gameRepository;
  final SettingsRepository _settingsRepository;
  final ArtworkCacheService _artworkCacheService;
  final Set<String> _fetchingArtworkIds = <String>{};

  String _searchQuery = '';
  String _selectedFilter = 'All';
  Game? _selectedGame;
  bool _isGridView = false;
  DesktopViewMode _desktopViewMode = DesktopViewMode.hero;
  GroupByMode _groupByMode = GroupByMode.engine;
  Game? _runningGame;
  int? _runningPid;
  bool _isInProcessSessionActive = false;

  LibraryViewModel({
    required GameRepository gameRepository,
    required SettingsRepository settingsRepository,
    ArtworkCacheService? artworkCacheService,
  })  : _gameRepository = gameRepository,
        _settingsRepository = settingsRepository,
        _artworkCacheService =
            artworkCacheService ?? ArtworkCacheService.instance {
    final games = _gameRepository.games;
    if (games.isNotEmpty) {
      _selectedGame = games.first;
    }
  }

  // Getters
  List<Game> get allGames => _gameRepository.games;
  String get searchQuery => _searchQuery;
  String get selectedFilter => _selectedFilter;
  Game? get selectedGame => _selectedGame;
  bool get isGridView => _isGridView;
  DesktopViewMode get desktopViewMode => _desktopViewMode;
  GroupByMode get groupByMode => _groupByMode;
  AppSettings get settings => _settingsRepository.settings;
  Game? get runningGame => _runningGame;
  int? get runningPid => _runningPid;
  bool get isInProcessSessionActive =>
      _isInProcessSessionActive && _runningGame != null;
  bool isGameRunning(String gameId) =>
      _runningGame?.id == gameId &&
      (_isInProcessSessionActive || _runningPid != null);
  bool isFetchingArtwork(String gameId) =>
      _fetchingArtworkIds.contains(gameId) ||
      _artworkCacheService.isFetching(gameId);

  List<String> get availableFilterTags {
    final engineSet = <String>{};
    for (final game in _gameRepository.games) {
      if (game.engineId.isNotEmpty) {
        engineSet.add(game.engineId.toUpperCase());
      }
    }
    final sortedEngines = engineSet.toList()..sort();
    return ['All', 'Saved', 'Favorites', 'DOS', 'Windows', ...sortedEngines];
  }

  /// Computes coherent, count-accurate filter chips for [games]:
  /// - `All (N)`
  /// - `Saved (K)` when at least one game has saved progress
  /// - `Favorites (F)` when at least one game is favorited
  /// - Platform chips (e.g. `DOS (7)`, `Windows (2)`) only when 2+ platforms exist
  static List<LibraryFilterChip> computeFilterChips(List<Game> games) {
    final total = games.length;
    final chips = <LibraryFilterChip>[
      (key: 'All', label: 'All ($total)'),
    ];
    if (total == 0) return chips;

    final savedCount = games.where((g) => g.hasSaveState).length;
    if (savedCount > 0 && savedCount < total) {
      chips.add((key: 'Saved', label: 'Saved ($savedCount)'));
    } else if (savedCount == total && total > 0) {
      chips.add((key: 'Saved', label: 'Saved ($savedCount)'));
    }

    final favCount = games.where((g) => g.isFavorite).length;
    if (favCount > 0) {
      chips.add((key: 'Favorites', label: 'Favorites ($favCount)'));
    }

    final platformCounts = <String, int>{};
    for (final g in games) {
      final plat = g.platform.trim();
      if (plat.isNotEmpty) {
        platformCounts[plat] = (platformCounts[plat] ?? 0) + 1;
      }
    }
    if (platformCounts.length >= 2) {
      final sortedPlats = platformCounts.entries.toList()
        ..sort((a, b) {
          final cmp = b.value.compareTo(a.value);
          return cmp != 0 ? cmp : a.key.compareTo(b.key);
        });
      for (final entry in sortedPlats.take(3)) {
        chips.add((
          key: 'platform:${entry.key}',
          label: '${entry.key} (${entry.value})',
        ));
      }
    }

    return chips;
  }

  List<LibraryFilterChip> get libraryFilterChips =>
      computeFilterChips(_gameRepository.games);

  Map<String, List<Game>> get groupedGames {
    final Map<String, List<Game>> groups = {};
    for (final g in filteredGames) {
      final key = _groupByMode == GroupByMode.favorites
          ? (g.isFavorite ? 'Favorites' : 'Others')
          : (_groupByMode == GroupByMode.engine
              ? g.engineId.toUpperCase()
              : 'All');
      groups.putIfAbsent(key, () => []).add(g);
    }
    return groups;
  }

  List<Game> get filteredGames {
    return _gameRepository.games.where((g) {
      final filterUpper = _selectedFilter.toUpperCase();
      if (_selectedFilter == 'Saved' || filterUpper == 'SAVED') {
        if (!g.hasSaveState) return false;
      } else if (_selectedFilter == 'Favorites' || filterUpper == 'FAVORITES') {
        if (!g.isFavorite) return false;
      } else if (_selectedFilter.toLowerCase().startsWith('platform:')) {
        final plat = _selectedFilter.substring('platform:'.length);
        if (g.platform.toLowerCase() != plat.toLowerCase()) return false;
      } else if (filterUpper == 'DOS' ||
          filterUpper == 'WINDOWS' ||
          filterUpper == 'MACINTOSH' ||
          filterUpper == 'AMIGA') {
        if (g.platform.toUpperCase() != filterUpper) return false;
      } else if (filterUpper == 'CD-ROM' || filterUpper == 'CD') {
        if (!g.mediaLabel.toUpperCase().contains('CD')) return false;
      } else if (_selectedFilter != 'All' &&
          !_selectedFilter.startsWith('All ')) {
        final targetEng = _selectedFilter.toLowerCase().startsWith('engine:')
            ? _selectedFilter.substring('engine:'.length)
            : _selectedFilter;
        if (g.engineId.toLowerCase() != targetEng.toLowerCase()) {
          return false;
        }
      }
      if (_searchQuery.isEmpty) return true;
      final q = _searchQuery.toLowerCase();
      return g.title.toLowerCase().contains(q) ||
          g.engineId.toLowerCase().contains(q) ||
          g.id.toLowerCase().contains(q) ||
          g.platform.toLowerCase().contains(q);
    }).toList();
  }

  void setSearchQuery(String query) {
    if (_searchQuery == query) return;
    _searchQuery = query;
    _ensureValidSelection();
    notifyListeners();
  }

  void setSelectedFilter(String filter) {
    if (_selectedFilter == filter) return;
    _selectedFilter = filter;
    _ensureValidSelection();
    notifyListeners();
  }

  void selectGame(Game? game) {
    if (_selectedGame == game) return;
    _selectedGame = game;
    notifyListeners();
    _maybeAutoFetchArtwork(game);
  }

  void selectGameByIndex(int index) {
    final list = filteredGames;
    if (index >= 0 && index < list.length) {
      _selectedGame = list[index];
      notifyListeners();
    }
  }

  void toggleFavorite(Game game) {
    _gameRepository.toggleFavorite(game.id);
    if (_selectedGame?.id == game.id) {
      _selectedGame =
          _selectedGame?.copyWith(isFavorite: !_selectedGame!.isFavorite);
    }
    notifyListeners();
  }

  /// Updates global [AppSettings], persists to `ConfMan`, and pushes live into any active session.
  void updateGlobalSettings(AppSettings newSettings) {
    _settingsRepository.updateSettings(newSettings);
    if (_isInProcessSessionActive && _runningGame != null) {
      StammVMFfiService.instance.applySettingsToActiveSession(
        game: _runningGame!,
        globalSettings: newSettings,
      );
    }
    notifyListeners();
  }

  /// Updates a Printed Spec Sticker option on [game], persists it via `ConfMan`,
  /// and pushes live into any active session for [game].
  void updateGameOption(Game game, String field, String value) {
    final newOverridden = Set<String>.from(game.overriddenFields)..add(field);
    Game updated;
    switch (field) {
      case 'videoFilter':
        updated = game.copyWith(
          videoFilter: value,
          overriddenFields: newOverridden,
        );
        break;
      case 'soundHardware':
        updated = game.copyWith(
          soundHardware: value,
          overriddenFields: newOverridden,
        );
        break;
      case 'dialogueMode':
        updated = game.copyWith(
          dialogueMode: value,
          overriddenFields: newOverridden,
        );
        break;
      case 'windowOrTouchMode':
        updated = game.copyWith(
          windowOrTouchMode: value,
          overriddenFields: newOverridden,
        );
        break;
      default:
        if (!field.startsWith('extra:')) return;
        final configKey = field.substring('extra:'.length);
        final boolVal = value.toLowerCase() == 'true' || value == '1';
        updated = game.updateExtraGuiOption(configKey, boolVal);
        break;
    }
    _gameRepository.updateGame(updated);
    if (_selectedGame?.id == game.id) {
      _selectedGame = updated;
    }
    if (_runningGame?.id == game.id) {
      _runningGame = updated;
      if (_isInProcessSessionActive) {
        StammVMFfiService.instance.applySettingsToActiveSession(
          game: updated,
          globalSettings: _settingsRepository.settings,
        );
      }
    }
    notifyListeners();
  }

  /// Resets all custom Printed Spec Sticker overrides on [game] to global defaults.
  void resetCustomOverrides(Game game) {
    final reset = game.resetCustomOverrides();
    _gameRepository.updateGame(reset);
    if (_selectedGame?.id == game.id) {
      _selectedGame = reset;
    }
    if (_runningGame?.id == game.id) {
      _runningGame = reset;
      if (_isInProcessSessionActive) {
        StammVMFfiService.instance.applySettingsToActiveSession(
          game: reset,
          globalSettings: _settingsRepository.settings,
        );
      }
    }
    notifyListeners();
  }

  void resetGameOverrides(Game game) => resetCustomOverrides(game);

  /// Refreshes [game]'s save slot metadata from native save files (e.g., after saving in-game).
  void refreshGameSaveMetadata(Game game) {
    final refreshed = _gameRepository.refreshGameSaveMetadata(game.id);
    if (refreshed != null) {
      if (_selectedGame?.id == game.id) {
        _selectedGame = refreshed;
      }
      if (_runningGame?.id == game.id) {
        _runningGame = refreshed;
      }
      notifyListeners();
    }
  }

  /// Removes [game] from the library.
  void removeGame(Game game) {
    _gameRepository.removeGame(game.id);
    _ensureValidSelection();
    notifyListeners();
  }

  void setGridView(bool isGrid) {
    if (_isGridView == isGrid) return;
    _isGridView = isGrid;
    notifyListeners();
  }

  void setDesktopViewMode(DesktopViewMode mode) {
    if (_desktopViewMode == mode) return;
    _desktopViewMode = mode;
    notifyListeners();
  }

  void setGroupByMode(GroupByMode mode) {
    if (_groupByMode == mode) return;
    _groupByMode = mode;
    notifyListeners();
  }

  /// Launches [game] in-process via `dart:ffi` (`stammvm_core.dll` / `.so` / `.dylib`),
  /// optionally booting directly into [initialSaveSlot].
  Future<LaunchResult> launchGame(Game game, {int? initialSaveSlot}) async {
    if (StammVMFfiService.instance.isAvailable) {
      final started = StammVMFfiService.instance.startSession(
        game: game,
        globalSettings: _settingsRepository.settings,
        initialSaveSlot: initialSaveSlot,
      );
      if (started) {
        _runningGame = game;
        _runningPid = null;
        _isInProcessSessionActive = true;
        notifyListeners();
        return LaunchResult(
          success: true,
          message:
              'Running ${game.cleanTitle} in-process via native FFI engine.',
          commandLine: 'stammvm_core ${game.id}',
          pid: 1,
        );
      }
      return LaunchResult(
        success: false,
        message:
            'Failed to initialize ${game.cleanTitle} at "${game.path}". Verify game data files exist.',
        commandLine: 'stammvm_core ${game.id}',
      );
    }

    final result = await ProcessLauncherService.launchGame(
      game,
      _settingsRepository.settings,
    );
    if (result.success && result.pid != null) {
      _runningGame = game;
      _runningPid = result.pid;
      _isInProcessSessionActive = false;
      notifyListeners();
    }
    return result;
  }

  void stopRunningGame() {
    final prevGame = _runningGame;
    if (_isInProcessSessionActive) {
      StammVMFfiService.instance.stopSession();
      _isInProcessSessionActive = false;
      _runningGame = null;
      _runningPid = null;
      if (prevGame != null) {
        refreshGameSaveMetadata(prevGame);
      }
      notifyListeners();
      return;
    }
    if (_runningPid != null) {
      ProcessLauncherService.stopProcess(_runningPid!);
      _runningGame = null;
      _runningPid = null;
      notifyListeners();
    }
  }

  void clearRunningGame() {
    _isInProcessSessionActive = false;
    _runningGame = null;
    _runningPid = null;
    notifyListeners();
  }

  void refreshGames() {
    _ensureValidSelection();
    notifyListeners();
  }

  void addImportedGames(List<Game> imported) {
    List<Game> stored = const [];
    if (imported.isNotEmpty) {
      stored = _gameRepository.addGames(imported);
      final firstId = stored.isNotEmpty ? stored.first.id : imported.first.id;
      _selectedGame = _gameRepository.getGameById(firstId) ??
          (stored.isNotEmpty ? stored.first : imported.first);
    }
    _ensureValidSelection();
    notifyListeners();
    for (final game in stored) {
      _maybeAutoFetchArtwork(game);
    }
  }

  /// Refreshes local media paths for [gameId] (e.g. after picking custom artwork)
  /// and invalidates cached [ArtworkStagePalette] colors for its hero image.
  void refreshGameMedia(String gameId, {bool clearMissing = false}) {
    final prevHero = _gameRepository.getGameById(gameId)?.heroImagePath;
    final refreshed = _gameRepository.refreshGameMedia(
      gameId,
      clearMissing: clearMissing,
    );
    if (prevHero != null && prevHero.isNotEmpty) {
      ArtworkStagePalette.invalidate(prevHero);
    }
    if (refreshed != null) {
      if (_selectedGame?.id == gameId) {
        _selectedGame = refreshed;
      }
      if (_runningGame?.id == gameId) {
        _runningGame = refreshed;
      }
      final newHero = refreshed.heroImagePath;
      if (newHero != null && newHero.isNotEmpty) {
        ArtworkStagePalette.invalidate(newHero);
      }
      notifyListeners();
    }
  }

  /// Downloads and caches SteamGridDB artwork for [game] if an API key is configured.
  Future<bool> fetchArtworkForGame(
    Game game, {
    bool forceRefresh = false,
    int? pinnedSgdbGameId,
  }) async {
    final apiKey = settings.steamGridDbApiKey.trim();
    if (apiKey.isEmpty) return false;
    if (_fetchingArtworkIds.contains(game.id)) return false;

    final prevHero =
        _gameRepository.getGameById(game.id)?.heroImagePath ??
            game.heroImagePath;

    _fetchingArtworkIds.add(game.id);
    notifyListeners();
    try {
      final updated = await _artworkCacheService.fetchAndCacheArtwork(
        game: game,
        apiKey: apiKey,
        forceRefresh: forceRefresh,
        pinnedSgdbGameId: pinnedSgdbGameId,
      );
      if (updated) {
        if (prevHero != null && prevHero.isNotEmpty) {
          ArtworkStagePalette.invalidate(prevHero);
        }
        final refreshed = _gameRepository.refreshGameMedia(game.id);
        if (refreshed != null) {
          if (_selectedGame?.id == game.id) {
            _selectedGame = refreshed;
          }
          if (_runningGame?.id == game.id) {
            _runningGame = refreshed;
          }
          final newHero = refreshed.heroImagePath;
          if (newHero != null && newHero.isNotEmpty) {
            ArtworkStagePalette.invalidate(newHero);
          }
        }
      }
      return updated;
    } finally {
      _fetchingArtworkIds.remove(game.id);
      notifyListeners();
    }
  }

  /// Sequentially downloads missing SteamGridDB artwork across the library
  /// (or refreshes all games if none are missing), reporting progress via [onProgress].
  Future<int> fetchMissingArtworkForAllGames({
    void Function(int done, int total)? onProgress,
  }) async {
    if (settings.steamGridDbApiKey.trim().isEmpty) return 0;
    final games = List<Game>.of(allGames);
    if (games.isEmpty) return 0;

    final missing = games
        .where((g) => g.heroImagePath == null || g.boxArtPath == null)
        .toList();
    final targets = missing.isNotEmpty ? missing : games;
    final forceRefresh = missing.isEmpty;

    var updatedCount = 0;
    final total = targets.length;
    onProgress?.call(0, total);
    for (var i = 0; i < total; i++) {
      final ok = await fetchArtworkForGame(
        targets[i],
        forceRefresh: forceRefresh,
      );
      if (ok) updatedCount++;
      onProgress?.call(i + 1, total);
    }
    return updatedCount;
  }

  /// Clears cached SteamGridDB artwork for [gameId] (or all games when `null`)
  /// and re-resolves local media paths.
  Future<void> clearArtworkCache({String? gameId}) async {
    if (gameId != null) {
      final prevHero = _gameRepository.getGameById(gameId)?.heroImagePath;
      await _artworkCacheService.clearCacheForGame(gameId);
      if (prevHero != null && prevHero.isNotEmpty) {
        ArtworkStagePalette.invalidate(prevHero);
      }
      refreshGameMedia(gameId, clearMissing: true);
      return;
    }

    final snapshot = List<Game>.of(allGames);
    await _artworkCacheService.clearAllCache();
    for (final g in snapshot) {
      if (g.heroImagePath != null && g.heroImagePath!.isNotEmpty) {
        ArtworkStagePalette.invalidate(g.heroImagePath!);
      }
      _gameRepository.refreshGameMedia(g.id, clearMissing: true);
    }
    if (_selectedGame != null) {
      _selectedGame = _gameRepository.getGameById(_selectedGame!.id);
    }
    if (_runningGame != null) {
      _runningGame = _gameRepository.getGameById(_runningGame!.id);
    }
    notifyListeners();
  }

  void _maybeAutoFetchArtwork(Game? game) {
    if (game == null) return;
    if (!settings.autoFetchArtwork ||
        settings.steamGridDbApiKey.trim().isEmpty) {
      return;
    }
    if (game.heroImagePath == null &&
        game.boxArtPath == null &&
        !isFetchingArtwork(game.id)) {
      unawaited(fetchArtworkForGame(game));
    }
  }

  void _ensureValidSelection() {
    final list = filteredGames;
    if (_selectedGame == null || !list.any((g) => g.id == _selectedGame!.id)) {
      _selectedGame = list.isNotEmpty ? list.first : null;
    } else {
      _selectedGame = list.firstWhere((g) => g.id == _selectedGame!.id);
    }
  }
}
