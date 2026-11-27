import 'package:flutter/material.dart';
import '../models/game.dart';
import '../theme/app_theme.dart';
import 'game_master_list_view.dart';
import 'game_detail_view.dart';

class AdaptiveMasterDetailScaffold extends StatelessWidget {
  final List<Game> games;
  final Game? selectedGame;
  final ValueChanged<Game> onSelectGame;
  final ValueChanged<Game>? onLaunchGame;
  final Function(Game)? onToggleFavorite;
  final VoidCallback? onOpenScanner;
  final VoidCallback? onOpenSettings;
  final String searchQuery;
  final ValueChanged<String>? onSearchChanged;
  final Widget? customDetailPane;

  const AdaptiveMasterDetailScaffold({
    super.key,
    required this.games,
    this.selectedGame,
    required this.onSelectGame,
    this.onLaunchGame,
    this.onToggleFavorite,
    this.onOpenScanner,
    this.onOpenSettings,
    this.searchQuery = '',
    this.onSearchChanged,
    this.customDetailPane,
  });

  @override
  Widget build(BuildContext context) {
    final screenWidth = MediaQuery.sizeOf(context).width;
    final isExpandedLayout = screenWidth >= 768;

    if (!isExpandedLayout) {
      // Single Pane Layout (Compact Phone)
      return GameMasterListView(
        games: games,
        selectedGame: selectedGame,
        searchQuery: searchQuery,
        onSearchChanged: onSearchChanged,
        onSelectGame: (game) {
          onSelectGame(game);
          // Push detail view onto navigation stack
          Navigator.of(context).push(
            MaterialPageRoute(
              builder: (ctx) => Scaffold(
                appBar: AppBar(
                  title: Text(game.title),
                ),
                body: GameDetailView(
                  game: game,
                  onLaunch: onLaunchGame,
                  onToggleFavorite: onToggleFavorite,
                  showHeaderBackButton: false,
                ),
              ),
            ),
          );
        },
        onLaunchGame: onLaunchGame,
        onToggleFavorite: onToggleFavorite,
      );
    }

    // Two-Pane Master-Detail Layout (Desktop / Tablet / Foldable)
    return Row(
      children: [
        // Left Master Pane (Sidebar)
        Container(
          width: 330,
          decoration: const BoxDecoration(
            color: AppTheme.surfaceDark,
            border: Border(
              right: BorderSide(color: AppTheme.cardBorder, width: 1.0),
            ),
          ),
          child: GameMasterListView(
            games: games,
            selectedGame: selectedGame,
            searchQuery: searchQuery,
            onSearchChanged: onSearchChanged,
            onSelectGame: onSelectGame,
            onLaunchGame: onLaunchGame,
            onToggleFavorite: onToggleFavorite,
            isDense: true,
          ),
        ),

        // Right Detail Canvas Pane
        Expanded(
          child: customDetailPane ??
              (selectedGame != null
                  ? GameDetailView(
                      key: ValueKey(selectedGame!.id),
                      game: selectedGame!,
                      onLaunch: onLaunchGame,
                      onToggleFavorite: onToggleFavorite,
                    )
                  : const Center(
                      child: Text(
                        'Select a game from the library to view details and launch.',
                        style: TextStyle(color: AppTheme.textMuted),
                      ),
                    )),
        ),
      ],
    );
  }
}
