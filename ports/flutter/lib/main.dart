import 'package:flutter/foundation.dart'
    show TargetPlatform, defaultTargetPlatform, kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show SystemChrome, SystemUiMode;

import 'app/stammvm_app.dart'
    if (dart.library.js_interop) 'data/services/stammvm_core_wasm.dart';
import 'data/services/stammvm_ffi_service.dart'
    if (dart.library.js_interop) 'data/services/stammvm_core_wasm.dart';
import 'models/app_settings.dart';
import 'models/game.dart';
import 'pages/fluent_desktop_app.dart'
    if (dart.library.js_interop) 'data/services/stammvm_core_wasm.dart';
import 'theme/app_theme.dart';
import 'views/ingame_viewport_view.dart'
    if (dart.library.js_interop) 'data/services/stammvm_core_wasm.dart';

// Compile-time flags for chromeless single-game deployments (`--dart-define`).
const bool _envChromeless = bool.fromEnvironment('STAMMVM_CHROMELESS');
const String _envGameId = String.fromEnvironment('STAMMVM_GAME_ID');
const String _envEngineId = String.fromEnvironment('STAMMVM_ENGINE_ID');
const String _envGamePath =
    String.fromEnvironment('STAMMVM_GAME_PATH', defaultValue: '/game');
const String _envGameTitle = String.fromEnvironment('STAMMVM_GAME_TITLE');

/// Resolved straight-to-game launch configuration (compile-time `--dart-define`
/// or Web URL query parameters such as `?chromeless=1&game=sky&engine=sky&path=/game`).
class ChromelessLaunchConfig {
  final bool enabled;
  final String gameId;
  final String engineId;
  final String gamePath;
  final String gameTitle;

  const ChromelessLaunchConfig({
    required this.enabled,
    required this.gameId,
    required this.engineId,
    required this.gamePath,
    required this.gameTitle,
  });

  factory ChromelessLaunchConfig.resolve() {
    var enabled = _envChromeless;
    var gameId = _envGameId;
    var engineId = _envEngineId;
    var gamePath = _envGamePath;
    var gameTitle = _envGameTitle;

    if (kIsWeb) {
      final params = Uri.base.queryParameters;
      final qChromeless = params['chromeless']?.toLowerCase();
      if (qChromeless == '1' || qChromeless == 'true') {
        enabled = true;
      } else if (qChromeless == '0' || qChromeless == 'false') {
        enabled = false;
      }
      if ((params['game'] ?? '').isNotEmpty) {
        gameId = params['game']!;
      }
      if ((params['engine'] ?? '').isNotEmpty) {
        engineId = params['engine']!;
      }
      if ((params['path'] ?? '').isNotEmpty) {
        gamePath = params['path']!;
      }
      if ((params['title'] ?? '').isNotEmpty) {
        gameTitle = params['title']!;
      }
    }

    if (engineId.isEmpty && gameId.isNotEmpty) {
      engineId = gameId;
    }
    if (gameTitle.isEmpty && gameId.isNotEmpty) {
      gameTitle = gameId;
    }

    return ChromelessLaunchConfig(
      enabled: enabled && gameId.isNotEmpty,
      gameId: gameId,
      engineId: engineId,
      gamePath: gamePath.isNotEmpty ? gamePath : '/game',
      gameTitle: gameTitle,
    );
  }

  Game toGame() => Game(
        id: gameId,
        engineId: engineId,
        title: gameTitle,
        path: gamePath,
      );
}

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  if (!kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS)) {
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
  }
  final chromeless = ChromelessLaunchConfig.resolve();

  if (chromeless.enabled) {
    runApp(StammVMChromelessRoot(config: chromeless));
    return;
  }

  if (!kIsWeb && defaultTargetPlatform == TargetPlatform.windows) {
    runApp(const StammVMWindowsRoot());
  } else {
    runApp(const StammVMMobileRoot());
  }
}

class StammVMMobileRoot extends StatelessWidget {
  const StammVMMobileRoot({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'StammVM',
      debugShowCheckedModeBanner: false,
      themeMode: ThemeMode.dark,
      theme: AppTheme.materialDarkTheme(),
      darkTheme: AppTheme.materialDarkTheme(),
      home: const StammVMApp(),
    );
  }
}

/// Chromeless straight-to-game root bypassing all launcher chrome while
/// preserving the F5 / Ctrl+F5 pause overlay for saves and runtime options.
class StammVMChromelessRoot extends StatefulWidget {
  final ChromelessLaunchConfig config;

  const StammVMChromelessRoot({super.key, required this.config});

  @override
  State<StammVMChromelessRoot> createState() => _StammVMChromelessRootState();
}

class _StammVMChromelessRootState extends State<StammVMChromelessRoot> {
  late Game _game;
  AppSettings _settings = const AppSettings();

  @override
  void initState() {
    super.initState();
    _game = widget.config.toGame();
    if (!kIsWeb) {
      StammVMFfiService.instance.startSession(
        game: _game,
        globalSettings: _settings,
      );
    }
  }

  @override
  void dispose() {
    if (!kIsWeb) {
      StammVMFfiService.instance.stopSession();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: _game.cleanTitle,
      debugShowCheckedModeBanner: false,
      themeMode: ThemeMode.dark,
      theme: AppTheme.materialDarkTheme(),
      darkTheme: AppTheme.materialDarkTheme(),
      home: InGameViewportView(
        game: _game,
        settings: _settings,
        onExitToLibrary: () {
          if (!kIsWeb) {
            StammVMFfiService.instance.stopSession();
          }
        },
        onUpdateGlobalSettings: (next) => setState(() => _settings = next),
      ),
    );
  }
}
