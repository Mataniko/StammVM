import 'package:flutter/material.dart';
import 'package:flutter/cupertino.dart';
import '../models/game.dart';
import '../theme/app_theme.dart';
import '../widgets/adaptive_scaffold.dart';
import '../app/stammvm_app.dart';

class GameMasterListView extends StatelessWidget {
  final List<Game> games;
  final Game? selectedGame;
  final ValueChanged<Game> onSelectGame;
  final ValueChanged<Game>? onLaunchGame;
  final Function(Game)? onToggleFavorite;
  final String searchQuery;
  final ValueChanged<String>? onSearchChanged;
  final bool isDense;

  const GameMasterListView({
    super.key,
    required this.games,
    this.selectedGame,
    required this.onSelectGame,
    this.onLaunchGame,
    this.onToggleFavorite,
    this.searchQuery = '',
    this.onSearchChanged,
    this.isDense = false,
  });

  @override
  Widget build(BuildContext context) {
    final uiStyle = UiStyleScope.of(context);
    final isCupertino = AppTheme.isCupertino(context, uiStyle);

    final filtered = games.where((g) {
      if (searchQuery.isEmpty) return true;
      final query = searchQuery.toLowerCase();
      return g.title.toLowerCase().contains(query) ||
          g.engineId.toLowerCase().contains(query) ||
          g.id.toLowerCase().contains(query);
    }).toList();

    // Group games by engine
    final Map<String, List<Game>> engineGroups = {};
    for (final g in filtered) {
      engineGroups.putIfAbsent(g.engineId.toUpperCase(), () => []).add(g);
    }

    return Column(
      children: [
        if (onSearchChanged != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
            child: AdaptiveSearchField(
              hintText: 'Search titles...',
              onChanged: onSearchChanged!,
            ),
          ),
        Expanded(
          child: filtered.isEmpty
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24.0),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          isCupertino ? CupertinoIcons.search : Icons.search_off_rounded,
                          size: 42,
                          color: AppTheme.textMuted,
                        ),
                        const SizedBox(height: 12),
                        const Text(
                          'No games found',
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                            color: AppTheme.textMuted,
                          ),
                        ),
                      ],
                    ),
                  ),
                )
              : ListView.builder(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                  itemCount: engineGroups.length,
                  itemBuilder: (context, groupIdx) {
                    final engine = engineGroups.keys.elementAt(groupIdx);
                    final engineGames = engineGroups[engine]!;
                    final accentColor = AppTheme.getEngineAccent(engine.toLowerCase());

                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // Engine Header
                        Padding(
                          padding: const EdgeInsets.fromLTRB(12, 12, 12, 6),
                          child: Row(
                            children: [
                              Container(
                                width: 8,
                                height: 8,
                                decoration: BoxDecoration(
                                  color: accentColor,
                                  shape: BoxShape.circle,
                                ),
                              ),
                              const SizedBox(width: 8),
                              Text(
                                engine,
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.bold,
                                  letterSpacing: 0.8,
                                  color: accentColor,
                                ),
                              ),
                              const Spacer(),
                              Text(
                                '${engineGames.length}',
                                style: const TextStyle(
                                  fontSize: 11,
                                  color: AppTheme.textMuted,
                                ),
                              ),
                            ],
                          ),
                        ),
                        // Games in group
                        ...engineGames.map((game) {
                          final isSelected = selectedGame?.id == game.id;
                          return Padding(
                            padding: const EdgeInsets.only(bottom: 2.0),
                            child: AdaptiveListTile(
                              selected: isSelected,
                              leading: Container(
                                width: isDense ? 28 : 36,
                                height: isDense ? 28 : 36,
                                decoration: BoxDecoration(
                                  color: accentColor.withValues(alpha: 0.15),
                                  borderRadius: BorderRadius.circular(8),
                                  border: Border.all(
                                    color: isSelected ? accentColor : accentColor.withValues(alpha: 0.3),
                                  ),
                                ),
                                child: Center(
                                  child: Icon(
                                    AppTheme.getEngineIcon(game.engineId, isCupertino: isCupertino),
                                    size: isDense ? 16 : 20,
                                    color: accentColor,
                                  ),
                                ),
                              ),
                              title: Text(
                                game.title,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: isDense ? 13 : 14,
                                  fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
                                  color: isSelected ? AppTheme.textLight : const Color(0xFFE2E8F0),
                                ),
                              ),
                              subtitle: (game.developer != null || game.releaseYear != null)
                                  ? Text(
                                      [
                                        if (game.developer != null && game.developer!.isNotEmpty)
                                          game.developer!,
                                        if (game.releaseYear != null)
                                          game.releaseYear!.toString(),
                                      ].join(' • '),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        fontSize: 11,
                                        color: AppTheme.textMuted,
                                      ),
                                    )
                                  : Text(
                                      game.engineId.toUpperCase(),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        fontSize: 11,
                                        color: AppTheme.textMuted,
                                      ),
                                    ),
                              trailing: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  if (game.isFavorite)
                                    Icon(
                                      isCupertino ? CupertinoIcons.star_fill : Icons.star_rounded,
                                      size: 16,
                                      color: const Color(0xFFFFB020),
                                    ),
                                  if (onLaunchGame != null && isSelected) ...[
                                    const SizedBox(width: 6),
                                    IconButton(
                                      icon: Icon(
                                        isCupertino ? CupertinoIcons.play_circle_fill : Icons.play_circle_fill,
                                        size: 22,
                                        color: AppTheme.primaryAmber,
                                      ),
                                      onPressed: () => onLaunchGame!(game),
                                      tooltip: 'Launch ${game.title}',
                                    ),
                                  ],
                                ],
                              ),
                              onTap: () => onSelectGame(game),
                            ),
                          );
                        }),
                      ],
                    );
                  },
                ),
        ),
      ],
    );
  }
}
