import 'package:fluent_ui/fluent_ui.dart';
import 'package:flutter/material.dart' as material show Theme;
import '../data/repositories/game_repository.dart';
import '../data/repositories/settings_repository.dart';
import '../models/app_settings.dart';
import '../models/game.dart';
import '../theme/app_theme.dart';
import '../view_models/library_view_model.dart';
import '../views/desktop/desktop_about_dialog.dart';
import '../views/desktop/desktop_hero_detail_view.dart';
import '../views/desktop/desktop_master_drawer.dart';
import '../views/ingame_viewport_view.dart';
import '../views/scanner_view.dart';
import '../views/settings_view.dart';
import '../views/widgets/directional_slide_viewport.dart';
import 'library_page.dart';

export '../view_models/library_view_model.dart'
    show GroupByMode, DesktopViewMode;

class StammVMWindowsRoot extends StatelessWidget {
  final Widget? homeOverride;

  const StammVMWindowsRoot({super.key, this.homeOverride});

  @override
  Widget build(BuildContext context) {
    return FluentApp(
      title: 'StammVM',
      debugShowCheckedModeBanner: false,
      themeMode: ThemeMode.dark,
      darkTheme: FluentThemeData(
        brightness: Brightness.dark,
        accentColor: Colors.orange,
        fontFamily: 'Segoe UI',
        visualDensity: VisualDensity.standard,
        scaffoldBackgroundColor: const Color(0xFF121212),
      ),
      builder: (context, child) => material.Theme(
        data: AppTheme.materialDarkTheme(),
        child: child ?? const SizedBox.shrink(),
      ),
      home: homeOverride ?? const StammVMWindowsMainPage(),
    );
  }
}

class StammVMWindowsMainPage extends StatefulWidget {
  final List<Game>? initialGames;
  final LibraryViewModel? viewModel;

  const StammVMWindowsMainPage({
    super.key,
    this.initialGames,
    this.viewModel,
  });

  @override
  State<StammVMWindowsMainPage> createState() => _StammVMWindowsMainPageState();
}

class _StammVMWindowsMainPageState extends State<StammVMWindowsMainPage> {
  late final LibraryViewModel _viewModel;
  bool _createdOwnViewModel = false;
  final TextEditingController _searchController = TextEditingController();

  // Navigation overlays
  bool _showScanner = false;
  bool _showSettings = false;
  bool _showAbout = false;

  @override
  void initState() {
    super.initState();
    if (widget.viewModel != null) {
      _viewModel = widget.viewModel!;
    } else {
      final gameRepo = GameRepository();
      if (widget.initialGames != null) {
        gameRepo.setGames(widget.initialGames!);
      } else {
        gameRepo.loadGames();
      }
      _viewModel = LibraryViewModel(
        gameRepository: gameRepo,
        settingsRepository: SettingsRepository(
          initialSettings:
              widget.initialGames != null ? const AppSettings() : null,
        ),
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

  String? _errorMessage;
  String? _statusBannerMessage;

  void _launchGame(Game game, {int? initialSaveSlot}) async {
    setState(() {
      _errorMessage = null;
      _statusBannerMessage = null;
    });

    final result = await _viewModel.launchGame(
      game,
      initialSaveSlot: initialSaveSlot,
    );
    if (!mounted) return;

    if (result.success) {
      if (!_viewModel.isInProcessSessionActive) {
        setState(() {
          _errorMessage = null;
          _statusBannerMessage =
              'Running ${game.title} (PID: ${result.pid ?? 'active'})';
        });
      }
    } else {
      setState(() {
        _errorMessage = result.message;
        _statusBannerMessage = null;
      });
    }
  }

  void _stopGame() {
    _viewModel.stopRunningGame();
    setState(() {
      _statusBannerMessage = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final viewportWidth = MediaQuery.sizeOf(context).width;
    final isDesktop = viewportWidth >= 900;
    final isLandscapeCompact = viewportWidth >= 640 && viewportWidth < 900;
    final isPortraitMobile = viewportWidth < 640;

    return ListenableBuilder(
      listenable: _viewModel,
      builder: (context, _) {
        final activeSessionGame =
            _viewModel.isInProcessSessionActive ? _viewModel.runningGame : null;

        return ScaffoldPage(
          padding: EdgeInsets.zero,
          content: AnimatedSwitcher(
            duration: const Duration(milliseconds: 220),
            switchInCurve: Curves.easeOutCubic,
            switchOutCurve: Curves.easeInCubic,
            child: activeSessionGame != null
                ? InGameViewportView(
                    key: ValueKey('ingame_${activeSessionGame.id}'),
                    game: activeSessionGame,
                    settings: _viewModel.settings,
                    onExitToLibrary: _stopGame,
                    onUpdateGameOption: (field, value) => _viewModel
                        .updateGameOption(activeSessionGame, field, value),
                    onUpdateGlobalSettings: _viewModel.updateGlobalSettings,
                    onSaveCompleted: () =>
                        _viewModel.refreshGameSaveMetadata(activeSessionGame),
                  )
                : KeyedSubtree(
                    key: const ValueKey('shell_body'),
                    child: _buildShellBody(
                      isDesktop: isDesktop,
                      isLandscapeCompact: isLandscapeCompact,
                      isPortraitMobile: isPortraitMobile,
                    ),
                  ),
          ),
        );
      },
    );
  }

  Widget _buildShellBody({
    required bool isDesktop,
    required bool isLandscapeCompact,
    required bool isPortraitMobile,
  }) {
    final filteredGames = _viewModel.filteredGames;
    final selectedGame = _viewModel.selectedGame;

    if (isPortraitMobile) {
      final isSubPage = _showScanner || _showSettings || _showAbout;
      return DirectionalSlideViewport(
        depth: isSubPage ? 1 : 0,
        child: _showScanner
            ? ScannerView(
                key: const ValueKey('scanner'),
                onCancel: () => setState(() => _showScanner = false),
                onImportGames: (imported) {
                  setState(() => _showScanner = false);
                  _viewModel.addImportedGames(imported);
                },
              )
            : _showSettings
                ? SettingsView(
                    key: const ValueKey('settings'),
                    settings: _viewModel.settings,
                    onSettingsChanged: _viewModel.updateGlobalSettings,
                    onDownloadMissingArtwork:
                        _viewModel.fetchMissingArtworkForAllGames,
                    onClearArtworkCache: () => _viewModel.clearArtworkCache(),
                    onBack: () => setState(() => _showSettings = false),
                  )
                : _showAbout
                    ? DesktopAboutDialog(
                        key: const ValueKey('about'),
                        onBack: () => setState(() => _showAbout = false),
                      )
                    : Column(
                        key: const ValueKey('mobile_library'),
                        children: [
                          if (_statusBannerMessage != null)
                            Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 6,
                              ),
                              child: InfoBar(
                                title: const Text('Game Active'),
                                content: Text(_statusBannerMessage!),
                                severity: InfoBarSeverity.success,
                                isLong: false,
                                action: selectedGame != null &&
                                        _viewModel
                                            .isGameRunning(selectedGame.id)
                                    ? Button(
                                        onPressed: _stopGame,
                                        child: const Text('Stop'),
                                      )
                                    : null,
                                onClose: () =>
                                    setState(() => _statusBannerMessage = null),
                              ),
                            ),
                          if (_errorMessage != null)
                            Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 6,
                              ),
                              child: InfoBar(
                                title: const Text('Launch Failed'),
                                content: Text(_errorMessage!),
                                severity: InfoBarSeverity.error,
                                isLong: true,
                                onClose: () =>
                                    setState(() => _errorMessage = null),
                              ),
                            ),
                          Expanded(
                            child: LibraryPage(
                              viewModel: _viewModel,
                              onLaunchGame: _launchGame,
                              onLaunchSaveSlot: (g, slot) =>
                                  _launchGame(g, initialSaveSlot: slot),
                              onOpenScanner: () => setState(() {
                                _showScanner = true;
                                _showSettings = false;
                                _showAbout = false;
                              }),
                              onOpenSettings: () => setState(() {
                                _showSettings = true;
                                _showScanner = false;
                                _showAbout = false;
                              }),
                              onOpenAbout: () => setState(() {
                                _showAbout = true;
                                _showScanner = false;
                                _showSettings = false;
                              }),
                              onToggleFavorite: _viewModel.toggleFavorite,
                            ),
                          ),
                        ],
                      ),
      );
    }

    final sidebarWidth = isDesktop ? 300.0 : 235.0;

    return Container(
      key: const ValueKey('desktop_shell'),
      color: const Color(0xFF141413),
      child: Row(
        children: [
          // 1. MASTER PANE: Left Dark Library Sidebar (300px Desktop / 235px Compact Rail)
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
              selectedGame: (_showScanner || _showSettings || _showAbout)
                  ? null
                  : selectedGame,
              searchController: _searchController,
              groupByMode: _viewModel.groupByMode,
              selectedFilter: _viewModel.selectedFilter,
              onFilterChanged: _viewModel.setSelectedFilter,
              onSearchChanged: _viewModel.setSearchQuery,
              onClearSearch: () {
                _searchController.clear();
                _viewModel.setSearchQuery('');
              },
              onSelectGame: (game) {
                _viewModel.selectGame(game);
                setState(() {
                  _showScanner = false;
                  _showSettings = false;
                  _showAbout = false;
                });
              },
              onLaunchGame: _launchGame,
              isGameRunning: _viewModel.isGameRunning,
              onGroupByChanged: _viewModel.setGroupByMode,
              onOpenAbout: () => setState(() {
                _showAbout = !_showAbout;
                _showScanner = false;
                _showSettings = false;
              }),
              onOpenSettings: () => setState(() {
                _showSettings = !_showSettings;
                _showScanner = false;
                _showAbout = false;
              }),
              onOpenScanner: () => setState(() {
                _showScanner = !_showScanner;
                _showSettings = false;
                _showAbout = false;
              }),
              isCompact: isLandscapeCompact,
            ),
          ),

          // 2. DETAIL CANVAS: Full-Bleed Big-Box Stage / Overlays
          Expanded(
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 200),
              switchInCurve: Curves.easeOutCubic,
              switchOutCurve: Curves.easeInCubic,
              child: _buildMainStage(selectedGame, filteredGames),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMainStage(Game? selectedGame, List<Game> filteredGames) {
    if (_showScanner) {
      return ScannerView(
        key: const ValueKey('scanner'),
        onCancel: () => setState(() => _showScanner = false),
        onImportGames: (imported) {
          setState(() {
            _showScanner = false;
          });
          _viewModel.addImportedGames(imported);
        },
      );
    }
    if (_showSettings) {
      return SettingsView(
        key: const ValueKey('settings'),
        settings: _viewModel.settings,
        onSettingsChanged: _viewModel.updateGlobalSettings,
        onDownloadMissingArtwork: _viewModel.fetchMissingArtworkForAllGames,
        onClearArtworkCache: () => _viewModel.clearArtworkCache(),
        onBack: () => setState(() => _showSettings = false),
      );
    }
    if (_showAbout) {
      return DesktopAboutDialog(
        key: const ValueKey('about'),
        onBack: () => setState(() => _showAbout = false),
      );
    }
    return _buildDetailCanvas(selectedGame, filteredGames);
  }

  Widget _buildDetailCanvas(Game? game, List<Game> allGames) {
    if (game == null) {
      return Center(
        key: const ValueKey('empty_hero'),
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 460),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 32),
              decoration: BoxDecoration(
                color: const Color(0xFF181715),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: const Color(0xFF2E2C29)),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text(
                    'Your Big-Box Collection Awaits',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: Color(0xFFFAF8F4),
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 10),
                  const Text(
                    'Select a game from the library drawer to view details, or scan a folder to import your classic adventure games.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: Color(0xFF9A958C),
                      fontSize: 13,
                      height: 1.4,
                    ),
                  ),
                  const SizedBox(height: 20),
                  Semantics(
                    button: true,
                    label: '+ Scan Game Folder',
                    child: MouseRegion(
                      cursor: SystemMouseCursors.click,
                      child: GestureDetector(
                        key: const ValueKey('empty_library_scan_btn'),
                        onTap: () => setState(() {
                          _showScanner = true;
                          _showSettings = false;
                          _showAbout = false;
                        }),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 20,
                            vertical: 11,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(0xFFFAF8F4),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: const Text(
                            '+ Scan Game Folder',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w800,
                              color: Color(0xFF141312),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }

    final isRunning = _viewModel.isGameRunning(game.id);

    return Column(
      key: ValueKey('hero_${game.id}'),
      children: [
        if (_statusBannerMessage != null)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 6),
            child: InfoBar(
              title: const Text('Game Active'),
              content: Text(_statusBannerMessage!),
              severity: InfoBarSeverity.success,
              isLong: false,
              action: isRunning
                  ? Button(
                      onPressed: _stopGame,
                      child: const Text('Stop Game'),
                    )
                  : null,
              onClose: () => setState(() => _statusBannerMessage = null),
            ),
          ),
        if (_errorMessage != null)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 6),
            child: InfoBar(
              title: const Text('Launch Failed'),
              content: Text(_errorMessage!),
              severity: InfoBarSeverity.error,
              isLong: true,
              onClose: () => setState(() => _errorMessage = null),
            ),
          ),
        Expanded(
          child: DesktopHeroDetailView(
            key: ValueKey('hero_${game.id}'),
            game: game,
            settings: _viewModel.settings,
            accent: game.boxColor,
            isRunning: isRunning,
            runningPid: _viewModel.runningPid,
            onLaunchGame: _launchGame,
            onLaunchSaveSlot: (g, slot) =>
                _launchGame(g, initialSaveSlot: slot),
            onStopGame: _stopGame,
            onConfigure: () => setState(() {
              _showSettings = true;
              _showScanner = false;
              _showAbout = false;
            }),
            onToggleFavorite: _viewModel.toggleFavorite,
            onUpdateGameOption: (field, value) =>
                _viewModel.updateGameOption(game, field, value),
            onResetCustomOverrides: () =>
                _viewModel.resetCustomOverrides(game),
            onRemoveGame: () => _viewModel.removeGame(game),
            isFetchingArtwork: _viewModel.isFetchingArtwork(game.id),
            onFetchArtwork: ({bool forceRefresh = false}) =>
                _viewModel.fetchArtworkForGame(
              game,
              forceRefresh: forceRefresh,
            ),
            onArtworkChanged: () => _viewModel.refreshGameMedia(game.id),
          ),
        ),
      ],
    );
  }
}
