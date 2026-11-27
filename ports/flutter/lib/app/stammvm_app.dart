import 'dart:ui' as ui show AppExitResponse;
import 'package:flutter/material.dart';
import '../data/repositories/game_repository.dart';
import '../data/repositories/settings_repository.dart';
import '../data/services/stammvm_ffi_service.dart';
import '../models/app_settings.dart';
import '../models/game.dart';
import '../theme/app_theme.dart';
import '../view_models/library_view_model.dart';
import '../view_models/scanner_view_model.dart';
import '../view_models/settings_view_model.dart';
import '../pages/library_page.dart';
import '../pages/scanner_page.dart';
import '../pages/settings_page.dart';

class UiStyleScope extends InheritedWidget {
  final UiStyle style;
  final ValueChanged<UiStyle> onStyleChanged;

  const UiStyleScope({
    super.key,
    required this.style,
    required this.onStyleChanged,
    required super.child,
  });

  static UiStyle of(BuildContext context) {
    return context.dependOnInheritedWidgetOfExactType<UiStyleScope>()?.style ??
        UiStyle.system;
  }

  static UiStyleScope? maybeOf(BuildContext context) {
    return context.dependOnInheritedWidgetOfExactType<UiStyleScope>();
  }

  @override
  bool updateShouldNotify(UiStyleScope oldWidget) => style != oldWidget.style;
}

class StammVMApp extends StatefulWidget {
  final List<Game>? initialGames;

  const StammVMApp({super.key, this.initialGames});

  @override
  State<StammVMApp> createState() => _StammVMAppState();
}

class _StammVMAppState extends State<StammVMApp> with WidgetsBindingObserver {
  UiStyle _uiStyle = UiStyle.system;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  late final GameRepository _gameRepository = () {
    final repo = GameRepository();
    if (widget.initialGames != null) {
      repo.setGames(widget.initialGames!);
    } else {
      repo.loadGames();
    }
    return repo;
  }();
  late final SettingsRepository _settingsRepository = SettingsRepository(
    initialSettings:
        widget.initialGames != null ? const AppSettings() : null,
  );
  late final LibraryViewModel _libraryViewModel = LibraryViewModel(
    gameRepository: _gameRepository,
    settingsRepository: _settingsRepository,
  );
  late final ScannerViewModel _scannerViewModel = ScannerViewModel(
    gameRepository: _gameRepository,
    settingsRepository: _settingsRepository,
  );
  late final SettingsViewModel _settingsViewModel = SettingsViewModel(
    settingsRepository: _settingsRepository,
  );

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _libraryViewModel.dispose();
    _scannerViewModel.dispose();
    _settingsViewModel.dispose();
    super.dispose();
  }

  @override
  Future<ui.AppExitResponse> didRequestAppExit() async {
    _libraryViewModel.stopRunningGame();
    return ui.AppExitResponse.exit;
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused &&
        _libraryViewModel.isInProcessSessionActive) {
      final activeGame = _libraryViewModel.runningGame;
      StammVMFfiService.instance.autoSaveGameState().then((_) {
        if (activeGame != null) {
          _libraryViewModel.refreshGameSaveMetadata(activeGame);
        }
      });
    }
  }

  void _launchGame(Game game, {int? initialSaveSlot}) async {
    final result = await _libraryViewModel.launchGame(
      game,
      initialSaveSlot: initialSaveSlot,
    );
    if (!mounted) return;
    if (result.success && _libraryViewModel.isInProcessSessionActive) {
      return;
    }

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog.adaptive(
        title: Text(
          result.success
              ? 'Launch ${game.title}'
              : 'Launch Notice: ${game.title}',
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(result.message),
            if (result.commandLine.isNotEmpty) ...[
              const SizedBox(height: 10),
              Text(
                result.commandLine,
                style: const TextStyle(fontSize: 11, fontFamily: 'monospace'),
              ),
            ],
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('OK'),
          ),
        ],
      ),
    );
  }

  void _openScanner() {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (routeContext) => ScannerPage(
          viewModel: _scannerViewModel,
          onCancel: () => Navigator.of(routeContext).maybePop(),
          onImportGames: (imported) {
            _libraryViewModel.addImportedGames(imported);
            Navigator.of(routeContext).maybePop();
          },
        ),
      ),
    );
  }

  void _openSettings() {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (routeContext) => SettingsPage(
          viewModel: _settingsViewModel,
          settings: _settingsViewModel.settings,
          onBack: () => Navigator.of(routeContext).maybePop(),
          onSettingsChanged: (s) {
            _settingsViewModel.updateSettings(s);
            _libraryViewModel.updateGlobalSettings(s);
          },
          onDownloadMissingArtwork:
              _libraryViewModel.fetchMissingArtworkForAllGames,
          onClearArtworkCache: () => _libraryViewModel.clearArtworkCache(),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _libraryViewModel,
      builder: (context, _) {
        return UiStyleScope(
          style: _uiStyle,
          onStyleChanged: (newStyle) {
            setState(() => _uiStyle = newStyle);
          },
          child: Scaffold(
            backgroundColor: const Color(0xFF151515),
            body: LibraryPage(
              viewModel: _libraryViewModel,
              onLaunchGame: _launchGame,
              onLaunchSaveSlot: (g, slot) =>
                  _launchGame(g, initialSaveSlot: slot),
              onOpenScanner: _openScanner,
              onOpenSettings: _openSettings,
              onToggleFavorite: _libraryViewModel.toggleFavorite,
            ),
          ),
        );
      },
    );
  }
}
