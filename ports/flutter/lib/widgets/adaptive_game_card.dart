import 'package:flutter/material.dart';
import 'package:flutter/cupertino.dart';
import '../models/game.dart';
import '../theme/app_theme.dart';
import '../app/stammvm_app.dart';

class AdaptiveGameCard extends StatelessWidget {
  final Game game;
  final VoidCallback onPlay;
  final VoidCallback? onDetails;
  final VoidCallback? onToggleFavorite;

  const AdaptiveGameCard({
    super.key,
    required this.game,
    required this.onPlay,
    this.onDetails,
    this.onToggleFavorite,
  });

  @override
  Widget build(BuildContext context) {
    final isCupertino = AppTheme.isCupertino(context, UiStyleScope.of(context));
    final accentColor = game.coverAccent != null
        ? Color(game.coverAccent!)
        : AppTheme.getEngineAccent(game.engineId);

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onDetails ?? onPlay,
      child: Container(
        decoration: BoxDecoration(
          color: AppTheme.surfaceDark,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: AppTheme.cardBorder, width: 1.0),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.35),
              blurRadius: 10,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        clipBehavior: Clip.antiAlias,
        child: Stack(
          children: [
            // Background Artwork / Dynamic Engine Glow
            Positioned.fill(
              child: Container(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [
                      accentColor.withValues(alpha: 0.25),
                      AppTheme.surfaceElevated,
                      AppTheme.surfaceDark,
                    ],
                  ),
                ),
                child: Center(
                  child: Opacity(
                    opacity: 0.12,
                    child: Icon(
                      AppTheme.getEngineIcon(game.engineId, isCupertino: isCupertino),
                      size: 84,
                      color: accentColor,
                    ),
                  ),
                ),
              ),
            ),

            // Top Row (Engine Badge + Platform + Favorite Star)
            Positioned(
              top: 10,
              left: 10,
              right: 10,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(
                          color: accentColor.withValues(alpha: 0.85),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          game.engineId.toUpperCase(),
                          style: const TextStyle(
                            fontFamily: 'monospace',
                            fontSize: 10,
                            fontWeight: FontWeight.w700,
                            color: Colors.white,
                            letterSpacing: 0.5,
                          ),
                        ),
                      ),
                      const SizedBox(width: 6),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.4),
                          borderRadius: BorderRadius.circular(4),
                          border: Border.all(color: Colors.white.withValues(alpha: 0.1)),
                        ),
                        child: Text(
                          game.platform,
                          style: const TextStyle(
                            fontFamily: 'monospace',
                            fontSize: 9,
                            color: AppTheme.textMuted,
                            letterSpacing: 0.5,
                          ),
                        ),
                      ),
                    ],
                  ),
                  if (onToggleFavorite != null)
                    GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: onToggleFavorite,
                      child: Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.35),
                          shape: BoxShape.circle,
                        ),
                        child: Icon(
                          game.isFavorite
                              ? (isCupertino ? CupertinoIcons.star_fill : Icons.star_rounded)
                              : (isCupertino ? CupertinoIcons.star : Icons.star_outline_rounded),
                          size: 18,
                          color: game.isFavorite ? AppTheme.secondaryAmber : AppTheme.textMuted,
                        ),
                      ),
                    ),
                ],
              ),
            ),

            // Bottom Gradient Overlay & Title Block
            Positioned(
              bottom: 0,
              left: 0,
              right: 0,
              child: Container(
                padding: const EdgeInsets.fromLTRB(10, 24, 10, 10),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      Colors.transparent,
                      Colors.black.withValues(alpha: 0.7),
                      Colors.black.withValues(alpha: 0.95),
                    ],
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      game.title,
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: AppTheme.textLight,
                        height: 1.25,
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 6),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Text(
                            game.releaseYear ?? game.developer ?? '--',
                            style: const TextStyle(
                              fontSize: 11,
                              color: AppTheme.textMuted,
                              fontWeight: FontWeight.w500,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        // Micro Quick Play Action
                        GestureDetector(
                          onTap: onPlay,
                          child: Container(
                            width: 32,
                            height: 32,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              gradient: const LinearGradient(
                                colors: [
                                  AppTheme.primaryAmberBright,
                                  AppTheme.primaryAmber,
                                ],
                              ),
                              boxShadow: [
                                BoxShadow(
                                  color: AppTheme.primaryAmber.withValues(alpha: 0.4),
                                  blurRadius: 6,
                                  offset: const Offset(0, 2),
                                ),
                              ],
                            ),
                            child: Icon(
                              isCupertino ? CupertinoIcons.play_arrow_solid : Icons.play_arrow_rounded,
                              color: Colors.white,
                              size: 16,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
