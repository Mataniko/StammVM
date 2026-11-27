import 'package:flutter/material.dart';
import '../models/app_settings.dart';
import '../models/game.dart';
import 'desktop/desktop_hero_detail_view.dart';

class GameDetailView extends StatelessWidget {
  final Game game;
  final AppSettings settings;
  final ValueChanged<Game>? onLaunch;
  final void Function(Game game, int slot)? onLaunchSaveSlot;
  final Function(Game)? onToggleFavorite;
  final VoidCallback? onConfigure;
  final void Function(String field, String value)? onUpdateGameOption;
  final VoidCallback? onResetCustomOverrides;
  final VoidCallback? onRemoveGame;
  final bool isRunning;
  final VoidCallback? onStopGame;
  final bool showHeaderBackButton;
  final VoidCallback? onBack;

  const GameDetailView({
    super.key,
    required this.game,
    this.settings = const AppSettings(),
    this.onLaunch,
    this.onLaunchSaveSlot,
    this.onToggleFavorite,
    this.onConfigure,
    this.onUpdateGameOption,
    this.onResetCustomOverrides,
    this.onRemoveGame,
    this.isRunning = false,
    this.onStopGame,
    this.showHeaderBackButton = false,
    this.onBack,
  });

  @override
  Widget build(BuildContext context) {
    return DesktopHeroDetailView(
      game: game,
      settings: settings,
      onLaunchGame: (g) => onLaunch?.call(g),
      onLaunchSaveSlot: onLaunchSaveSlot,
      onConfigure: onConfigure,
      onToggleFavorite:
          onToggleFavorite != null ? (g) => onToggleFavorite!(g) : null,
      onUpdateGameOption: onUpdateGameOption,
      onResetCustomOverrides: onResetCustomOverrides,
      onRemoveGame: onRemoveGame,
      isRunning: isRunning,
      onStopGame: onStopGame,
      showHeaderBackButton: showHeaderBackButton,
      onBack: onBack,
    );
  }
}
