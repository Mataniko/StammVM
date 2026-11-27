import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import '../../models/app_settings.dart';
import '../../models/game.dart';
import '../../theme/artwork_stage_palette.dart';
import 'widgets/game_settings_dialog.dart';
import 'widgets/hero_backdrop_banner.dart';
import 'widgets/save_polaroid_stack.dart';
import '../widgets/play_triangle_icon.dart';

class DesktopHeroDetailView extends StatefulWidget {
  final Game game;
  final AppSettings settings;
  final Color? accent;
  final ValueChanged<Game> onLaunchGame;
  final void Function(Game game, int slot)? onLaunchSaveSlot;
  final VoidCallback? onConfigure;
  final ValueChanged<Game>? onToggleFavorite;
  final void Function(String field, String value)? onUpdateGameOption;
  final VoidCallback? onResetCustomOverrides;
  final VoidCallback? onRemoveGame;
  final bool isRunning;
  final int? runningPid;
  final VoidCallback? onStopGame;
  final bool showHeaderBackButton;
  final VoidCallback? onBack;
  final bool isFetchingArtwork;
  final Future<bool> Function({bool forceRefresh})? onFetchArtwork;
  final VoidCallback? onArtworkChanged;

  const DesktopHeroDetailView({
    super.key,
    required this.game,
    this.settings = const AppSettings(),
    this.accent,
    required this.onLaunchGame,
    this.onLaunchSaveSlot,
    this.onConfigure,
    this.onToggleFavorite,
    this.onUpdateGameOption,
    this.onResetCustomOverrides,
    this.onRemoveGame,
    this.isRunning = false,
    this.runningPid,
    this.onStopGame,
    this.showHeaderBackButton = false,
    this.onBack,
    this.isFetchingArtwork = false,
    this.onFetchArtwork,
    this.onArtworkChanged,
  });

  @override
  State<DesktopHeroDetailView> createState() => _DesktopHeroDetailViewState();
}

class _DesktopHeroDetailViewState extends State<DesktopHeroDetailView> {
  late Game _localGame;
  bool _playHovered = false;
  bool _settingsHovered = false;

  @override
  void initState() {
    super.initState();
    _localGame = widget.game;
  }

  @override
  void didUpdateWidget(covariant DesktopHeroDetailView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.game != widget.game) {
      _localGame = widget.game;
    }
  }

  void _handleStampOption(String field, String value) {
    widget.onUpdateGameOption?.call(field, value);
    setState(() {
      if (field.startsWith('extra:')) {
        final key = field.substring('extra:'.length);
        final boolVal = value.toLowerCase() == 'true' || value == '1';
        _localGame = _localGame.updateExtraGuiOption(key, boolVal);
        return;
      }
      final overridden = {..._localGame.overriddenFields, field};
      _localGame = switch (field) {
        'videoFilter' => _localGame.copyWith(
            videoFilter: value,
            overriddenFields: overridden,
          ),
        'soundHardware' => _localGame.copyWith(
            soundHardware: value,
            overriddenFields: overridden,
          ),
        'dialogueMode' => _localGame.copyWith(
            dialogueMode: value,
            overriddenFields: overridden,
          ),
        'windowOrTouchMode' => _localGame.copyWith(
            windowOrTouchMode: value,
            overriddenFields: overridden,
          ),
        _ => _localGame,
      };
    });
  }

  void _handleResetOverrides() {
    widget.onResetCustomOverrides?.call();
    setState(() => _localGame = _localGame.resetCustomOverrides());
  }

  void _openGameSettingsDialog({
    required bool isDesktop,
    required bool isPortraitMobile,
  }) {
    GameSettingsDialog.show(
      context,
      game: _localGame,
      isDesktop: isDesktop,
      isPortraitMobile: isPortraitMobile,
      onStampOption: _handleStampOption,
      onResetOverrides: _handleResetOverrides,
      onRemoveGame: widget.onRemoveGame,
      steamGridDbApiKey: widget.settings.steamGridDbApiKey,
      isFetchingArtwork: widget.isFetchingArtwork,
      onFetchArtwork: widget.onFetchArtwork,
      onArtworkChanged: widget.onArtworkChanged,
    );
  }

  @override
  Widget build(BuildContext context) {
    final game = _localGame;
    final viewportWidth = MediaQuery.sizeOf(context).width;
    final isDesktop = viewportWidth >= 900;
    final isLandscapeCompact = viewportWidth >= 640 && viewportWidth < 900;
    final isPortraitMobile = viewportWidth < 640;

    final heroExists =
        game.heroImagePath != null && File(game.heroImagePath!).existsSync();
    final boxExists =
        game.boxArtPath != null && File(game.boxArtPath!).existsSync();
    final artPath = heroExists
        ? game.heroImagePath
        : (boxExists ? game.boxArtPath : null);
    final hasArtwork = artPath != null;
    final hasSave = game.hasSaveState;

    return ValueListenableBuilder<int>(
      valueListenable: ArtworkStagePalette.revision,
      builder: (context, revision, child) {
        final palette = ArtworkStagePalette.resolve(
          artPath: artPath,
          fallbackId: game.id,
        );

        return DecoratedBox(
          key: ValueKey('stage_neutralBleed_${game.id}'),
          decoration: const BoxDecoration(
            color: ArtworkStagePalette.neutralStageBg,
          ),
          child: LayoutBuilder(
            builder: (context, constraints) {
              final detailWidth = constraints.maxWidth;
              final availH =
                  constraints.maxHeight.isFinite ? constraints.maxHeight : 820.0;
              final useStackedMobileDeck = isPortraitMobile || detailWidth < 520;
              final effectiveCompact = isLandscapeCompact || detailWidth < 780;

              final double desktopHeroH = hasArtwork
                  ? (availH * 0.58).clamp(320.0, 540.0)
                  : (availH * 0.36).clamp(220.0, 320.0);

              final double effectiveHeroHeight = useStackedMobileDeck
                  ? (hasArtwork ? 240.0 : 210.0)
                  : (effectiveCompact ? 200.0 : desktopHeroH);

              final deckPadH = useStackedMobileDeck
                  ? 18.0
                  : (effectiveCompact ? 22.0 : 36.0);

              final hasMultiSave = game.effectiveSaveSnapshots.length >= 2;
              final polaroidTop = useStackedMobileDeck
                  ? effectiveHeroHeight - (hasMultiSave ? 104.0 : 88.0)
                  : (effectiveCompact
                      ? effectiveHeroHeight - 130.0
                      : effectiveHeroHeight - (hasMultiSave ? 148.0 : 132.0));

              return Stack(
                fit: StackFit.expand,
                children: [
                  // Full-bleed subtle blurred ambient background across the entire stage
                  _buildFullStageAmbientBackground(
                    artPath: artPath,
                    palette: palette,
                  ),

                  // Foreground scrollable stage content
                  SingleChildScrollView(
                    padding: EdgeInsets.zero,
                    child: ConstrainedBox(
                      constraints: BoxConstraints(
                        minHeight: constraints.maxHeight,
                      ),
                      child: Stack(
                        clipBehavior: Clip.none,
                        children: [
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              HeroBackdropBanner(
                                game: game,
                                height: effectiveHeroHeight,
                                artPath: artPath,
                                palette: palette,
                                hasSave: hasSave,
                                isPortraitMobile: useStackedMobileDeck,
                                isLandscapeCompact: effectiveCompact,
                                showHeaderBackButton:
                                    widget.showHeaderBackButton,
                                onBack: widget.onBack,
                                stageColorMode: StageColorMode.neutralBleed,
                              ),
                              Padding(
                                padding: EdgeInsets.fromLTRB(
                                  deckPadH,
                                  useStackedMobileDeck ? 8 : 4,
                                  deckPadH,
                                  32,
                                ),
                                child: _buildMinimalLaunchDeck(
                                  game: game,
                                  hasSave: hasSave,
                                  isDesktop: isDesktop,
                                  isPortraitMobile: useStackedMobileDeck,
                                  isLandscapeCompact: effectiveCompact,
                                ),
                              ),
                            ],
                          ),
                          if (hasSave)
                            Positioned(
                              top: polaroidTop,
                              right: useStackedMobileDeck
                                  ? (hasMultiSave ? 18 : 16)
                                  : (effectiveCompact
                                      ? 22
                                      : (hasMultiSave ? 44 : 36)),
                              child: SavePolaroidStack(
                                game: game,
                                isDesktop: isDesktop &&
                                    !useStackedMobileDeck &&
                                    !effectiveCompact,
                                isLandscapeCompact: effectiveCompact,
                                isPortraitMobile: useStackedMobileDeck,
                                onLaunchGame: widget.onLaunchGame,
                                onLaunchSaveSlot: widget.onLaunchSaveSlot,
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                ],
              );
            },
          ),
        );
      },
    );
  }

  Widget _buildFullStageAmbientBackground({
    required String? artPath,
    required StagePalette palette,
  }) {
    if (artPath == null) {
      return Positioned.fill(
        child: IgnorePointer(
          key: const ValueKey('neutral_stage_ambient_bleed'),
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  palette.ambientTint.withValues(alpha: 0.18),
                  palette.ambientTint.withValues(alpha: 0.06),
                  const Color(0x00121215),
                ],
              ),
            ),
          ),
        ),
      );
    }

    return Positioned.fill(
      child: IgnorePointer(
        key: const ValueKey('neutral_stage_ambient_bleed'),
        child: RepaintBoundary(
          child: Opacity(
            opacity: 0.22,
            child: ClipRect(
              child: ImageFiltered(
                imageFilter: ui.ImageFilter.blur(
                  sigmaX: 48.0,
                  sigmaY: 48.0,
                  tileMode: TileMode.clamp,
                ),
                child: Image.file(
                  File(artPath),
                  fit: BoxFit.cover,
                  alignment: const Alignment(0.0, -0.25),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// Ultra-minimal launch deck: Clean Title + [Play] + [Settings] (+ optional ★)
  /// with nothing below.
  Widget _buildMinimalLaunchDeck({
    required Game game,
    required bool hasSave,
    required bool isDesktop,
    required bool isPortraitMobile,
    required bool isLandscapeCompact,
  }) {
    final hasMultiSave = game.effectiveSaveSnapshots.length >= 2;
    final double rightReservedForPolaroid = hasSave
        ? (isPortraitMobile
            ? 176.0
            : (isLandscapeCompact ? 210.0 : (hasMultiSave ? 352.0 : 320.0)))
        : 0.0;

    return Padding(
      padding: EdgeInsets.only(right: rightReservedForPolaroid),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            game.cleanTitle,
            maxLines: isPortraitMobile ? 3 : 2,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: isPortraitMobile
                  ? (hasSave ? 24 : 28)
                  : (isLandscapeCompact ? 24 : 32),
              fontWeight: FontWeight.w800,
              color: ArtworkStagePalette.stageTitleInk,
              height: 1.12,
              letterSpacing: -0.4,
            ),
          ),
          const SizedBox(height: 16),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              _buildTactilePlayButton(
                game: game,
                height: isPortraitMobile ? 46 : (isLandscapeCompact ? 44 : 48),
                fontSize:
                    isPortraitMobile ? 15 : (isLandscapeCompact ? 14 : 15.5),
              ),
              _buildGameSettingsButton(
                game: game,
                height: isPortraitMobile ? 46 : (isLandscapeCompact ? 44 : 48),
                isDesktop: isDesktop,
                isPortraitMobile: isPortraitMobile,
              ),
              if (widget.onToggleFavorite != null)
                _buildFavoriteIconButton(
                  game: game,
                  size: isPortraitMobile ? 46 : (isLandscapeCompact ? 44 : 48),
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildTactilePlayButton({
    required Game game,
    required double height,
    required double fontSize,
  }) {
    final isRunning = widget.isRunning;
    final bgColor = isRunning
        ? const Color(0xFF282624)
        : (_playHovered
            ? const Color(0xFFFFFFFF)
            : ArtworkStagePalette.playButtonBg);
    final fgColor = isRunning
        ? const Color(0xFFFAF8F4)
        : ArtworkStagePalette.playButtonFg;
    final iconSize = (fontSize * 0.72).roundToDouble();

    final semanticLabel = isRunning ? 'Stop Game' : 'Play ${game.cleanTitle}';
    final tooltipMessage = isRunning
        ? 'Stop running game'
        : (game.hasSaveState
            ? 'Launch ${game.cleanTitle} (Title Screen)'
            : 'Launch ${game.cleanTitle}');

    return Semantics(
      button: true,
      label: semanticLabel,
      child: Tooltip(
        message: tooltipMessage,
        child: MouseRegion(
          cursor: SystemMouseCursors.click,
          onEnter: (_) => setState(() => _playHovered = true),
          onExit: (_) => setState(() => _playHovered = false),
          child: GestureDetector(
            key: const ValueKey('hero_play_button'),
            onTap: () {
              if (isRunning && widget.onStopGame != null) {
                widget.onStopGame!();
              } else {
                widget.onLaunchGame(game);
              }
            },
            child: Container(
              height: height,
              padding: const EdgeInsets.symmetric(horizontal: 24),
              decoration: BoxDecoration(
                color: bgColor,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                  color: isRunning
                      ? const Color(0x40FFFFFF)
                      : const Color(0x28000000),
                  width: 1,
                ),
                boxShadow: const [
                  BoxShadow(
                    color: Color(0x52000000),
                    offset: Offset(0, 8),
                    blurRadius: 18,
                  ),
                ],
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  if (isRunning)
                    StopSquareIcon(size: iconSize, color: fgColor)
                  else
                    PlayTriangleIcon(size: iconSize, color: fgColor),
                  const SizedBox(width: 9),
                  Text(
                    isRunning ? 'Stop Game' : 'Play',
                    style: TextStyle(
                      fontSize: fontSize,
                      fontWeight: FontWeight.w800,
                      color: fgColor,
                      letterSpacing: 0.2,
                      height: 1.0,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildGameSettingsButton({
    required Game game,
    required double height,
    required bool isDesktop,
    required bool isPortraitMobile,
  }) {
    final hasOverrides = game.hasCustomOverrides;

    return Semantics(
      button: true,
      label: 'Settings for ${game.cleanTitle}',
      child: Tooltip(
        message: 'Game Settings',
        child: MouseRegion(
          cursor: SystemMouseCursors.click,
          onEnter: (_) => setState(() => _settingsHovered = true),
          onExit: (_) => setState(() => _settingsHovered = false),
          child: GestureDetector(
            key: const ValueKey('hero_game_settings_btn'),
            onTap: () => _openGameSettingsDialog(
              isDesktop: isDesktop,
              isPortraitMobile: isPortraitMobile,
            ),
            child: Container(
              height: height,
              padding: EdgeInsets.symmetric(
                horizontal: isPortraitMobile ? 12 : 18,
              ),
              decoration: BoxDecoration(
                color: _settingsHovered
                    ? const Color(0xFF2B2B31)
                    : const Color(0xCC202025),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                  color: hasOverrides
                      ? const Color(0x88E5A46B)
                      : const Color(0x30FFFFFF),
                  width: 1,
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  const Icon(
                    Icons.settings_outlined,
                    size: 17,
                    color: ArtworkStagePalette.stageTitleInk,
                  ),
                  const SizedBox(width: 7),
                  const Flexible(
                    child: Text(
                      'Settings',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: ArtworkStagePalette.stageTitleInk,
                        height: 1.0,
                      ),
                    ),
                  ),
                  if (hasOverrides) ...[
                    const SizedBox(width: 6),
                    Container(
                      width: 6,
                      height: 6,
                      decoration: const BoxDecoration(
                        color: Color(0xFFE5A46B),
                        shape: BoxShape.circle,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildFavoriteIconButton({
    required Game game,
    required double size,
  }) {
    final label = game.isFavorite ? 'Remove from Favorites' : 'Add to Favorites';
    return Semantics(
      button: true,
      toggled: game.isFavorite,
      label: label,
      child: Tooltip(
        message: label,
        child: MouseRegion(
          cursor: SystemMouseCursors.click,
          child: GestureDetector(
            key: const ValueKey('hero_favorite_toggle_btn'),
            behavior: HitTestBehavior.opaque,
            onTap: () {
              setState(() {
                _localGame = _localGame.copyWith(
                  isFavorite: !_localGame.isFavorite,
                );
              });
              widget.onToggleFavorite!(game);
            },
            child: Container(
              width: size,
              height: size,
              decoration: BoxDecoration(
                color: const Color(0xCC202025),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                  color: game.isFavorite
                      ? const Color(0x66E5C158)
                      : const Color(0x30FFFFFF),
                  width: 1,
                ),
              ),
              child: Center(
                child: Icon(
                  game.isFavorite
                      ? Icons.star_rounded
                      : Icons.star_border_rounded,
                  size: 20,
                  color: game.isFavorite
                      ? const Color(0xFFE5C158)
                      : ArtworkStagePalette.stageTitleInk,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
