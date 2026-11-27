import 'dart:io';
import 'package:flutter/material.dart';
import '../../../models/game.dart';
import '../../../theme/artwork_stage_palette.dart';

/// Top hero banner for [DesktopHeroDetailView].
///
/// Renders a full-bleed hero artwork backdrop with a tall, seamless bottom
/// alpha dissolve (`ShaderMask`, `BlendMode.dstIn`) and zero bottom border
/// seam, or a subtle archival monogram cover band when no artwork exists.
class HeroBackdropBanner extends StatelessWidget {
  final Game game;
  final double height;
  final String? artPath;
  final StagePalette palette;
  final bool hasSave;
  final bool isPortraitMobile;
  final bool isLandscapeCompact;
  final bool showHeaderBackButton;
  final VoidCallback? onBack;
  final StageColorMode stageColorMode;

  const HeroBackdropBanner({
    super.key,
    required this.game,
    required this.height,
    required this.artPath,
    required this.palette,
    required this.hasSave,
    required this.isPortraitMobile,
    required this.isLandscapeCompact,
    this.showHeaderBackButton = false,
    this.onBack,
    this.stageColorMode = StageColorMode.neutralBleed,
  });

  @override
  Widget build(BuildContext context) {
    final resolvedArtPath = artPath;
    return SizedBox(
      height: height,
      child: resolvedArtPath != null
          ? _buildArtworkHeroBackdrop(resolvedArtPath)
          : _buildNoArtTypographicCoverBand(),
    );
  }

  /// Unframed full-bleed hero artwork with a tall, seamless vertical dissolve
  /// across the bottom ~48% and zero bottom border seam.
  Widget _buildArtworkHeroBackdrop(String resolvedArtPath) {
    final logoPath = game.logoImagePath;
    final hasLogoImage = logoPath != null && File(logoPath).existsSync();

    return Stack(
      fit: StackFit.expand,
      children: [
        ShaderMask(
          blendMode: BlendMode.dstIn,
          shaderCallback: (rect) => const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            stops: [0.0, 0.48, 0.70, 0.88, 1.0],
            colors: [
              Color(0xFFFFFFFF),
              Color(0xFFFFFFFF),
              Color(0xB8FFFFFF),
              Color(0x3DFFFFFF),
              Color(0x00FFFFFF),
            ],
          ).createShader(rect),
          child: Image.file(
            File(resolvedArtPath),
            fit: BoxFit.cover,
            alignment: const Alignment(0.0, -0.25),
          ),
        ),
        if (hasLogoImage)
          Positioned(
            left: isPortraitMobile ? 18 : (isLandscapeCompact ? 20 : 36),
            bottom: isPortraitMobile ? 16 : (isLandscapeCompact ? 16 : 28),
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxHeight:
                    isPortraitMobile ? 64 : (isLandscapeCompact ? 58 : 114),
                maxWidth:
                    isPortraitMobile ? 170 : (isLandscapeCompact ? 190 : 330),
              ),
              child: Image.file(
                File(logoPath),
                fit: BoxFit.contain,
                alignment: Alignment.bottomLeft,
              ),
            ),
          ),
        if (showHeaderBackButton && onBack != null)
          Positioned(
            top: 14,
            left: 16,
            child: _buildMobileBackPill(),
          ),
      ],
    );
  }

  /// Minimal deep-ink monogram band when no artwork exists, seamlessly
  /// dissolving into the dark stage below with zero bottom border seam.
  Widget _buildNoArtTypographicCoverBand() {
    final topBand = ArtworkStagePalette.clampLuminance(
      palette.ambientTint,
      targetMaxLuminance: 0.052,
    );
    final bottomBand = palette.stageTop;

    final double titleRightReserve = hasSave
        ? (isPortraitMobile ? 175.0 : (isLandscapeCompact ? 195.0 : 310.0))
        : 0.0;

    return Stack(
      fit: StackFit.expand,
      children: [
        ShaderMask(
          blendMode: BlendMode.dstIn,
          shaderCallback: (rect) => const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            stops: [0.0, 0.48, 0.78, 1.0],
            colors: [
              Color(0xFFFFFFFF),
              Color(0xFFFFFFFF),
              Color(0x70FFFFFF),
              Color(0x00FFFFFF),
            ],
          ).createShader(rect),
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [topBand, bottomBand],
              ),
            ),
          ),
        ),
        Padding(
          padding: EdgeInsets.fromLTRB(
            isPortraitMobile ? 18 : 36,
            isPortraitMobile ? 14 : 24,
            isPortraitMobile ? 18 : 36,
            isPortraitMobile ? 18 : 28,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              if (showHeaderBackButton && onBack != null)
                _buildMobileBackPill()
              else
                const SizedBox.shrink(),
              Padding(
                padding: EdgeInsets.only(right: titleRightReserve),
                child: Container(
                  width: isPortraitMobile ? 54 : 68,
                  height: isPortraitMobile ? 64 : 80,
                  decoration: BoxDecoration(
                    color: const Color(0x28000000),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: const Color(0x30FFFFFF),
                      width: 1.2,
                    ),
                  ),
                  alignment: Alignment.center,
                  child: Text(
                    game.monogram,
                    style: TextStyle(
                      fontSize: isPortraitMobile ? 22 : 28,
                      fontWeight: FontWeight.w900,
                      color: ArtworkStagePalette.stageTitleInk,
                      letterSpacing: 1.0,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildMobileBackPill() {
    return Semantics(
      button: true,
      label: 'Back to Library',
      child: GestureDetector(
        onTap: onBack,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
          decoration: BoxDecoration(
            color: const Color(0xD9141312),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: const Color(0x38FFFFFF), width: 1),
          ),
          child: const Text(
            '← Library',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w800,
              color: Color(0xFFFAF8F4),
              fontFamilyFallback: ['Segoe UI Symbol'],
            ),
          ),
        ),
      ),
    );
  }
}
