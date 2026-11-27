import 'dart:io';
import 'package:flutter/material.dart';
import '../data/repositories/game_repository.dart';
import '../data/repositories/settings_repository.dart';
import '../models/game.dart';
import '../view_models/library_view_model.dart';
import '../views/desktop/desktop_hero_detail_view.dart';
import '../views/desktop/desktop_master_drawer.dart';
import '../views/game_detail_view.dart';
import '../views/ingame_viewport_view.dart';
import '../views/widgets/directional_slide_viewport.dart';
import '../views/widgets/stammvm_wordmark.dart';

class LibraryPage extends StatefulWidget {
  final List<Game>? games;
  final LibraryViewModel? viewModel;
  final Function(Game)? onLaunchGame;
  final void Function(Game game, int slot)? onLaunchSaveSlot;
  final VoidCallback? onOpenScanner;
  final VoidCallback? onOpenSettings;
  final VoidCallback? onOpenAbout;
  final Function(Game)? onToggleFavorite;

  const LibraryPage({
    super.key,
    this.games,
    this.viewModel,
    this.onLaunchGame,
    this.onLaunchSaveSlot,
    this.onOpenScanner,
    this.onOpenSettings,
    this.onOpenAbout,
    this.onToggleFavorite,
  });

  @override
  State<LibraryPage> createState() => _LibraryPageState();
}

class _LibraryPageState extends State<LibraryPage> {
  late final LibraryViewModel _viewModel;
  bool _createdOwnViewModel = false;
  final TextEditingController _searchController = TextEditingController();
  bool _showingMobileGameBox = false;

  @override
  void initState() {
    super.initState();
    if (widget.viewModel != null) {
      _viewModel = widget.viewModel!;
    } else {
      final gameRepo = GameRepository();
      if (widget.games != null) {
        gameRepo.setGames(widget.games!);
      } else {
        gameRepo.loadGames();
      }
      _viewModel = LibraryViewModel(
        gameRepository: gameRepo,
        settingsRepository: SettingsRepository(),
      );
      _createdOwnViewModel = true;
    }
  }

  @override
  void dispose() {
    _searchController.dispose();
    if (_createdOwnViewModel) {
      _viewModel.dispose();
    }
    super.dispose();
  }

  void _handleLaunch(Game game, {int? initialSaveSlot}) {
    if (initialSaveSlot != null && widget.onLaunchSaveSlot != null) {
      widget.onLaunchSaveSlot!(game, initialSaveSlot);
    } else if (widget.onLaunchGame != null) {
      widget.onLaunchGame!(game);
    } else {
      _viewModel.launchGame(game, initialSaveSlot: initialSaveSlot);
    }
  }

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    final isDesktop = width >= 900;
    final isLandscapeCompact = width >= 640 && width < 900;

    return ListenableBuilder(
      listenable: _viewModel,
      builder: (context, _) {
        if (_viewModel.isInProcessSessionActive &&
            _viewModel.runningGame != null) {
          final activeGame = _viewModel.runningGame!;
          return InGameViewportView(
            key: ValueKey('ingame_${activeGame.id}'),
            game: activeGame,
            settings: _viewModel.settings,
            onExitToLibrary: _viewModel.stopRunningGame,
            onUpdateGameOption: (field, value) =>
                _viewModel.updateGameOption(activeGame, field, value),
            onUpdateGlobalSettings: _viewModel.updateGlobalSettings,
            onSaveCompleted: () =>
                _viewModel.refreshGameSaveMetadata(activeGame),
          );
        }

        final filteredGames = _viewModel.filteredGames;
        final selectedGame = _viewModel.selectedGame;

        // 1. Desktop (>= 900px) or Mobile Landscape / Compact Handheld (640..899px)
        if (isDesktop || isLandscapeCompact) {
          final sidebarWidth = isDesktop ? 300.0 : 235.0;
          return Material(
            color: const Color(0xFF141413),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Container(
                  width: sidebarWidth,
                  decoration: const BoxDecoration(
                    color: Color(0xFF141413),
                    border: Border(
                      right: BorderSide(color: Color(0xFF242321), width: 1),
                    ),
                  ),
                  child: DesktopMasterDrawer(
                    filteredGames: filteredGames,
                    filterChips: _viewModel.libraryFilterChips,
                    totalGameCount: _viewModel.allGames.length,
                    selectedGame: selectedGame,
                    searchController: _searchController,
                    groupByMode: _viewModel.groupByMode,
                    selectedFilter: _viewModel.selectedFilter,
                    onFilterChanged: _viewModel.setSelectedFilter,
                    onSearchChanged: _viewModel.setSearchQuery,
                    onClearSearch: () {
                      _searchController.clear();
                      _viewModel.setSearchQuery('');
                    },
                    onSelectGame: _viewModel.selectGame,
                    onLaunchGame: _handleLaunch,
                    isGameRunning: _viewModel.isGameRunning,
                    onGroupByChanged: _viewModel.setGroupByMode,
                    onOpenAbout: widget.onOpenAbout ?? () {},
                    onOpenSettings: widget.onOpenSettings ?? () {},
                    onOpenScanner: widget.onOpenScanner ?? () {},
                    isCompact: isLandscapeCompact,
                  ),
                ),
                Expanded(
                  child: AnimatedSwitcher(
                    duration: const Duration(milliseconds: 200),
                    switchInCurve: Curves.easeOutCubic,
                    switchOutCurve: Curves.easeInCubic,
                    child: selectedGame != null
                        ? DesktopHeroDetailView(
                            key: ValueKey(selectedGame.id),
                            game: selectedGame,
                            settings: _viewModel.settings,
                            isRunning: _viewModel.isGameRunning(selectedGame.id),
                            runningPid: _viewModel.runningPid,
                            onLaunchGame: _handleLaunch,
                            onLaunchSaveSlot: (g, slot) =>
                                _handleLaunch(g, initialSaveSlot: slot),
                            onStopGame: _viewModel.stopRunningGame,
                            onConfigure: widget.onOpenSettings,
                            onToggleFavorite: (g) {
                              if (widget.onToggleFavorite != null) {
                                widget.onToggleFavorite!(g);
                              } else {
                                _viewModel.toggleFavorite(g);
                              }
                            },
                            onUpdateGameOption: (field, value) =>
                                _viewModel.updateGameOption(
                              selectedGame,
                              field,
                              value,
                            ),
                            onResetCustomOverrides: () =>
                                _viewModel.resetCustomOverrides(selectedGame),
                            onRemoveGame: () =>
                                _viewModel.removeGame(selectedGame),
                            isFetchingArtwork:
                                _viewModel.isFetchingArtwork(selectedGame.id),
                            onFetchArtwork: ({bool forceRefresh = false}) =>
                                _viewModel.fetchArtworkForGame(
                              selectedGame,
                              forceRefresh: forceRefresh,
                            ),
                            onArtworkChanged: () =>
                                _viewModel.refreshGameMedia(selectedGame.id),
                          )
                        : const Center(
                            key: ValueKey('empty_selection'),
                            child: Text(
                              'Select a game from the library',
                              style: TextStyle(
                                color: Color(0xFF8E8E93),
                                fontSize: 14,
                              ),
                            ),
                          ),
                  ),
                ),
              ],
            ),
          );
        }

        // 2. Mobile Portrait (< 640px) — directional horizontal push/pop slide (zero fade)
        final isShowingDetail = _showingMobileGameBox && selectedGame != null;
        return DirectionalSlideViewport(
          key: const ValueKey('mobile_directional_viewport'),
          depth: isShowingDetail ? 1 : 0,
          child: isShowingDetail
              ? GestureDetector(
                  key: ValueKey('mobile_box_${selectedGame.id}'),
                  onHorizontalDragEnd: (details) {
                    if ((details.primaryVelocity ?? 0.0) > 280) {
                      setState(() {
                        _showingMobileGameBox = false;
                      });
                    }
                  },
                  child: Material(
                    color: const Color(0xFF141312),
                    child: SafeArea(
                      child: GameDetailView(
                        game: selectedGame,
                        settings: _viewModel.settings,
                        isRunning: _viewModel.isGameRunning(selectedGame.id),
                        onStopGame: _viewModel.stopRunningGame,
                        onLaunch: _handleLaunch,
                        onLaunchSaveSlot: (g, slot) =>
                            _handleLaunch(g, initialSaveSlot: slot),
                        onConfigure: widget.onOpenSettings,
                        onToggleFavorite:
                            widget.onToggleFavorite ?? _viewModel.toggleFavorite,
                        onUpdateGameOption: (field, value) =>
                            _viewModel.updateGameOption(
                          selectedGame,
                          field,
                          value,
                        ),
                        onResetCustomOverrides: () =>
                            _viewModel.resetCustomOverrides(selectedGame),
                        onRemoveGame: () {
                          _viewModel.removeGame(selectedGame);
                          setState(() {
                            _showingMobileGameBox = false;
                          });
                        },
                        showHeaderBackButton: true,
                        onBack: () {
                          setState(() {
                            _showingMobileGameBox = false;
                          });
                        },
                      ),
                    ),
                  ),
                )
              : KeyedSubtree(
                  key: const ValueKey('mobile_library_shelf'),
                  child: _buildMobileColorSpineShelf(
                    filteredGames,
                    selectedGame,
                  ),
                ),
        );
      },
    );
  }

  Widget _buildMobileColorSpineShelf(
    List<Game> filteredGames,
    Game? selectedGame,
  ) {
    return Material(
      color: const Color(0xFF151515),
      child: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Top Header: StammVM wordmark + white `+ Add Game` pill button + Settings icon button
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 10),
              child: Row(
                children: [
                  Expanded(
                    child: Semantics(
                      button: true,
                      label: 'About StammVM',
                      child: GestureDetector(
                        key: const ValueKey('mobile_stammvm_logo'),
                        onTap: widget.onOpenAbout,
                        child: const StammVMWordmark(fontSize: 22),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Semantics(
                    button: true,
                    label: '+ Add Game',
                    child: GestureDetector(
                      onTap: widget.onOpenScanner,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 8,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xFFFFFFFF),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: const Text(
                          '+ Add Game',
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w800,
                            color: Color(0xFF121212),
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Semantics(
                    button: true,
                    label: 'Engine Settings',
                    child: Tooltip(
                      message: 'Engine Settings',
                      child: GestureDetector(
                        onTap: widget.onOpenSettings,
                        child: Container(
                          width: 36,
                          height: 36,
                          decoration: BoxDecoration(
                            color: const Color(0xFF242424),
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(color: const Color(0xFF333333)),
                          ),
                          child: const Center(
                            child: Icon(
                              Icons.settings_outlined,
                              size: 18,
                              color: Color(0xFFE5E5E5),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),

            // Search bar (`Search games...`)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
              child: Container(
                constraints: const BoxConstraints(minHeight: 40),
                decoration: BoxDecoration(
                  color: const Color(0xFF1F1F1F),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: const Color(0xFF2C2C2E)),
                ),
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: Row(
                  children: [
                    const Icon(
                      Icons.search,
                      size: 16,
                      color: Color(0xFF8E8E93),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Stack(
                        alignment: Alignment.centerLeft,
                        children: [
                          if (_searchController.text.isEmpty)
                            const IgnorePointer(
                              child: Text(
                                'Search games...',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 13,
                                  color: Color(0xFF8E8E93),
                                ),
                              ),
                            ),
                          TextField(
                            controller: _searchController,
                            style: const TextStyle(
                              fontSize: 13,
                              color: Color(0xFFF5F5F5),
                            ),
                            decoration: const InputDecoration(
                              border: InputBorder.none,
                              isDense: true,
                              contentPadding: EdgeInsets.zero,
                            ),
                            onChanged: (value) {
                              setState(() {});
                              _viewModel.setSearchQuery(value);
                            },
                          ),
                        ],
                      ),
                    ),
                    if (_searchController.text.isNotEmpty)
                      Semantics(
                        button: true,
                        label: 'Clear search',
                        child: Tooltip(
                          message: 'Clear search',
                          child: GestureDetector(
                            behavior: HitTestBehavior.opaque,
                            onTap: () {
                              _searchController.clear();
                              _viewModel.setSearchQuery('');
                            },
                            child: const Padding(
                              padding: EdgeInsets.all(8),
                              child: Icon(
                                Icons.close,
                                size: 16,
                                color: Color(0xFF8E8E93),
                              ),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),

            const SizedBox(height: 10),

            // Clean Game Rows List
            Expanded(
              child: filteredGames.isEmpty
                  ? const Center(
                      child: Text(
                        'No games found',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          color: Color(0xFF8E8E93),
                        ),
                      ),
                    )
                  : ListView.separated(
                      padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
                      itemCount: filteredGames.length,
                      separatorBuilder: (context, index) =>
                          const SizedBox(height: 10),
                      itemBuilder: (context, index) {
                        final game = filteredGames[index];
                        final isSelected = selectedGame?.id == game.id;
                        return _buildColorSpineGameCard(game, isSelected);
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildColorSpineGameCard(Game game, bool isSelected) {
    final thumbPath = game.boxArtPath ?? game.heroImagePath;
    final hasThumb = thumbPath != null && File(thumbPath).existsSync();
    final isRunning = _viewModel.isGameRunning(game.id);

    return Semantics(
      button: true,
      selected: isSelected,
      label: game.cleanTitle,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () {
          _viewModel.selectGame(game);
          setState(() {
            _showingMobileGameBox = true;
          });
        },
        child: Container(
          constraints: const BoxConstraints(minHeight: 62),
          padding: const EdgeInsets.symmetric(vertical: 7),
          decoration: BoxDecoration(
            color: isSelected
                ? const Color(0xFF252321)
                : const Color(0xFF1B1A19),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: isSelected
                  ? const Color(0x28FFFFFF)
                  : const Color(0xFF2B2927),
              width: 1,
            ),
          ),
          clipBehavior: Clip.antiAlias,
          child: Row(
            children: [
              const SizedBox(width: 12),
              // 36x48 3:4 cover thumbnail or neutral monogram badge
              Container(
                width: 36,
                height: 48,
                decoration: BoxDecoration(
                  color: const Color(0xFF1E1D1B),
                  borderRadius: BorderRadius.circular(6),
                  border: Border.all(
                    color: const Color(0x22FFFFFF),
                    width: 1,
                  ),
                ),
                clipBehavior: Clip.antiAlias,
                child: hasThumb
                    ? Image.file(
                        File(thumbPath),
                        fit: BoxFit.cover,
                        filterQuality: FilterQuality.low,
                        errorBuilder: (context, error, stackTrace) => Center(
                          child: Text(
                            game.monogram,
                            style: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w800,
                              color: Color(0xFFEAE6DF),
                            ),
                          ),
                        ),
                      )
                    : Center(
                        child: Text(
                          game.monogram,
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w800,
                            color: Color(0xFFEAE6DF),
                          ),
                        ),
                      ),
              ),
              const SizedBox(width: 12),
              // Clean Title + optional running dot & favorite star
              Expanded(
                child: Row(
                  children: [
                    if (isRunning) ...[
                      Container(
                        width: 6,
                        height: 6,
                        decoration: const BoxDecoration(
                          color: Color(0xFF4ADE80),
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: 7),
                    ],
                    Expanded(
                      child: Text(
                        game.cleanTitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 14.5,
                          fontWeight:
                              isSelected ? FontWeight.w800 : FontWeight.w600,
                          color: isSelected
                              ? const Color(0xFFFAF8F4)
                              : const Color(0xFFEAE6DF),
                        ),
                      ),
                    ),
                    if (game.isFavorite) ...[
                      const SizedBox(width: 6),
                      const Icon(
                        Icons.star_rounded,
                        size: 14,
                        color: Color(0xFFC8BCA4),
                      ),
                    ],
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: Icon(
                  Icons.chevron_right,
                  size: 18,
                  color: isSelected
                      ? const Color(0xFFFAF8F4)
                      : const Color(0xFF8E8A82),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
