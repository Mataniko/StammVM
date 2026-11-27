import 'dart:io';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import '../../../models/game.dart';
import '../../widgets/play_triangle_icon.dart';

/// Tactile stacked Polaroid save-state resume deck.
///
/// Renders a warm archival Polaroid when 1 save exists, or up to 3 layered
/// Polaroids at natural counter-angles (ordered newest-first) with chin
/// `<` / `>` flippers, horizontal swipe gestures, mtime-keyed screenshot byte
/// caching, and direct save-slot launch dispatch.
class SavePolaroidStack extends StatefulWidget {
  final Game game;
  final bool isDesktop;
  final bool isLandscapeCompact;
  final bool isPortraitMobile;
  final ValueChanged<Game> onLaunchGame;
  final void Function(Game game, int slot)? onLaunchSaveSlot;

  const SavePolaroidStack({
    super.key,
    required this.game,
    required this.isDesktop,
    required this.isLandscapeCompact,
    required this.isPortraitMobile,
    required this.onLaunchGame,
    this.onLaunchSaveSlot,
  });

  @override
  State<SavePolaroidStack> createState() => _SavePolaroidStackState();
}

class _SavePolaroidStackState extends State<SavePolaroidStack> {
  int _activePolaroidIndex = 0;
  int _flipDirection = 1;
  String? _hoveredPolaroidControl;
  final Map<String, ({Uint8List bytes, int mtime})> _polaroidThumbCache = {};

  @override
  void didUpdateWidget(covariant SavePolaroidStack oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.game != widget.game) {
      final oldSnapshots = oldWidget.game.effectiveSaveSnapshots;
      final newSnapshots = widget.game.effectiveSaveSnapshots;
      final oldTopSlot =
          oldWidget.game.latestSaveSlot ?? oldSnapshots.firstOrNull?.slot;
      final newTopSlot =
          widget.game.latestSaveSlot ?? newSnapshots.firstOrNull?.slot;
      final oldTopModified = oldSnapshots.firstOrNull?.modifiedAt;
      final newTopModified = newSnapshots.firstOrNull?.modifiedAt;

      _polaroidThumbCache.clear();
      if (oldWidget.game.id != widget.game.id ||
          oldTopSlot != newTopSlot ||
          oldTopModified != newTopModified) {
        _activePolaroidIndex = 0;
      } else if (newSnapshots.isNotEmpty) {
        _activePolaroidIndex =
            _activePolaroidIndex.clamp(0, newSnapshots.length - 1);
      } else {
        _activePolaroidIndex = 0;
      }
    }
  }

  void _cyclePolaroid(int delta, int total) {
    if (total < 2) return;
    setState(() {
      _flipDirection = delta >= 0 ? 1 : -1;
      _activePolaroidIndex =
          ((_activePolaroidIndex + delta) % total + total) % total;
    });
  }

  ({Uint8List bytes, int mtime})? _loadCachedPolaroidBytes(String? shotPath) {
    if (shotPath == null || shotPath.isEmpty) return null;
    try {
      final shotFile = File(shotPath);
      if (!shotFile.existsSync()) return null;
      final mtime = shotFile.lastModifiedSync().microsecondsSinceEpoch;
      final cached = _polaroidThumbCache[shotPath];
      if (cached != null && cached.mtime == mtime) {
        return cached;
      }
      FileImage(shotFile).evict().ignore();
      final bytes = shotFile.readAsBytesSync();
      final entry = (bytes: bytes, mtime: mtime);
      _polaroidThumbCache[shotPath] = entry;
      return entry;
    } catch (_) {
      return null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final game = widget.game;
    final snapshots = game.effectiveSaveSnapshots;
    if (snapshots.isEmpty) return const SizedBox.shrink();

    final isDesktop = widget.isDesktop;
    final isLandscapeCompact = widget.isLandscapeCompact;
    final isPortraitMobile = widget.isPortraitMobile;

    final total = snapshots.length;
    final hasMultiple = total >= 2;
    final idx = _activePolaroidIndex.clamp(0, total - 1);
    final activeSnap = snapshots[idx];

    final double cardWidth = isPortraitMobile
        ? 166.0
        : (isLandscapeCompact ? 182.0 : 292.0);
    final double imageHeight = isPortraitMobile
        ? (hasMultiple ? 92.0 : 102.0)
        : (isLandscapeCompact ? 100.0 : 182.0);

    // Subtle natural resting angle per card in the deck
    const restingAngles = <double>[0.018, -0.014, 0.022, -0.010];
    final double activeAngle =
        hasMultiple ? restingAngles[idx % restingAngles.length] : 0.018;

    final stackChildren = <Widget>[];

    // Deepest peeking back-card (3+ saves)
    if (total >= 3) {
      final back2Snap = snapshots[(idx + 2) % total];
      final isBack2Hovered = _hoveredPolaroidControl == 'back2';
      stackChildren.add(
        Positioned(
          top: 0,
          left: 0,
          child: _buildPeekingBackPolaroid(
            key: const ValueKey('polaroid_back_card_2'),
            game: game,
            snapshot: back2Snap,
            cardWidth: cardWidth,
            imageHeight: imageHeight,
            isDesktop: isDesktop,
            angle: isBack2Hovered ? 0.092 : 0.078,
            offset: Offset(
              isDesktop ? (isBack2Hovered ? 20 : 16) : 10,
              isDesktop ? (isBack2Hovered ? -11 : -8) : -5,
            ),
            paperColor: const Color(0xFFE5DFD0),
            dimAlpha: 0.24,
            controlId: 'back2',
            tooltip: 'Older save: ${back2Snap.label}',
            onTap: () => _cyclePolaroid(2, total),
          ),
        ),
      );
    }

    // Immediate peeking back-card underneath (2+ saves)
    if (total >= 2) {
      final back1Snap = snapshots[(idx + 1) % total];
      final isBack1Hovered = _hoveredPolaroidControl == 'back1';
      final baseLeftDx = isDesktop ? -18.0 : -11.0;
      final baseTopDy = isDesktop ? -9.0 : -6.0;
      stackChildren.add(
        Positioned(
          top: 0,
          left: 0,
          child: _buildPeekingBackPolaroid(
            key: const ValueKey('polaroid_back_card_1'),
            game: game,
            snapshot: back1Snap,
            cardWidth: cardWidth,
            imageHeight: imageHeight,
            isDesktop: isDesktop,
            angle: isBack1Hovered ? -0.088 : -0.072,
            offset: Offset(
              isBack1Hovered ? baseLeftDx - 4 : baseLeftDx,
              isBack1Hovered ? baseTopDy - 3 : baseTopDy,
            ),
            paperColor: const Color(0xFFEFEBE0),
            dimAlpha: 0.14,
            controlId: 'back1',
            tooltip: 'Next save: ${back1Snap.label}',
            onTap: () => _cyclePolaroid(1, total),
          ),
        ),
      );
    }

    // Active top Polaroid with smooth shuffle settle motion
    stackChildren.add(
      TweenAnimationBuilder<double>(
        key: ValueKey<String>('polaroid_${game.id}_$idx'),
        tween: Tween<double>(begin: hasMultiple ? 0.0 : 1.0, end: 1.0),
        duration: const Duration(milliseconds: 185),
        curve: Curves.easeOutCubic,
        builder: (context, t, child) {
          final slideDx =
              (1.0 - t) * (_flipDirection * (isDesktop ? 12.0 : 8.0));
          final slideDy = (1.0 - t) * -3.0;
          final animAngle =
              activeAngle + ((1.0 - t) * (_flipDirection * 0.022));
          return Transform.translate(
            offset: Offset(slideDx, slideDy),
            child: Transform.rotate(
              angle: animAngle,
              child: child,
            ),
          );
        },
        child: _buildActiveFrontPolaroidCard(
          game: game,
          snapshot: activeSnap,
          index: idx,
          total: total,
          cardWidth: cardWidth,
          imageHeight: imageHeight,
          isDesktop: isDesktop,
        ),
      ),
    );

    return GestureDetector(
      key: const ValueKey('polaroid_save_stack'),
      behavior: HitTestBehavior.deferToChild,
      onHorizontalDragEnd: hasMultiple
          ? (details) {
              final vx = details.primaryVelocity ?? 0.0;
              if (vx < -120) {
                _cyclePolaroid(1, total);
              } else if (vx > 120) {
                _cyclePolaroid(-1, total);
              }
            }
          : null,
      child: Stack(
        clipBehavior: Clip.none,
        children: stackChildren,
      ),
    );
  }

  Widget _buildPeekingBackPolaroid({
    Key? key,
    required Game game,
    required GameSaveSnapshot snapshot,
    required double cardWidth,
    required double imageHeight,
    required bool isDesktop,
    required double angle,
    required Offset offset,
    required Color paperColor,
    required double dimAlpha,
    required String controlId,
    required VoidCallback onTap,
    String? tooltip,
  }) {
    final cachedShot = _loadCachedPolaroidBytes(snapshot.screenshotPath);
    Widget card = Transform.translate(
      offset: offset,
      child: Transform.rotate(
        angle: angle,
        child: Container(
          key: key,
          width: cardWidth,
          padding: EdgeInsets.fromLTRB(
            isDesktop ? 10 : 7,
            isDesktop ? 10 : 7,
            isDesktop ? 10 : 7,
            isDesktop ? 14 : 10,
          ),
          decoration: BoxDecoration(
            color: paperColor,
            borderRadius: BorderRadius.circular(4),
            border: Border.all(color: const Color(0x38000000), width: 1),
            boxShadow: const [
              BoxShadow(
                color: Color(0x47000000),
                offset: Offset(0, 6),
                blurRadius: 14,
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                height: imageHeight,
                decoration: BoxDecoration(
                  color: const Color(0xFF1A1918),
                  borderRadius: BorderRadius.circular(2),
                  border: Border.all(color: const Color(0x28000000), width: 1),
                ),
                clipBehavior: Clip.antiAlias,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    if (cachedShot != null)
                      Image.memory(
                        cachedShot.bytes,
                        fit: BoxFit.cover,
                        gaplessPlayback: true,
                        filterQuality: FilterQuality.none,
                      )
                    else
                      Center(
                        child: Text(
                          game.monogram,
                          style: TextStyle(
                            fontFamily: 'monospace',
                            fontSize: isDesktop ? 20 : 15,
                            fontWeight: FontWeight.w800,
                            color: const Color(0xFFD5CFC4),
                          ),
                        ),
                      ),
                    Container(
                      color: Color.fromRGBO(0, 0, 0, dimAlpha),
                    ),
                  ],
                ),
              ),
              SizedBox(height: isDesktop ? 34 : 22),
            ],
          ),
        ),
      ),
    );

    if (tooltip != null) {
      card = Tooltip(message: tooltip, child: card);
    }

    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hoveredPolaroidControl = controlId),
      onExit: (_) {
        if (_hoveredPolaroidControl == controlId) {
          setState(() => _hoveredPolaroidControl = null);
        }
      },
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: card,
      ),
    );
  }

  Widget _buildActiveFrontPolaroidCard({
    required Game game,
    required GameSaveSnapshot snapshot,
    required int index,
    required int total,
    required double cardWidth,
    required double imageHeight,
    required bool isDesktop,
  }) {
    final hasMultiple = total >= 2;
    final cachedShot = _loadCachedPolaroidBytes(snapshot.screenshotPath);
    final isActionHovered = _hoveredPolaroidControl == 'action';
    final buttonLabel = (isDesktop && index == 0) ? 'CONTINUE' : 'LOAD';
    final slotFileLabel = snapshot.filenameForGame(game.id);

    return Container(
      width: cardWidth,
      padding: EdgeInsets.fromLTRB(
        isDesktop ? 10 : 7,
        isDesktop ? 10 : 7,
        isDesktop ? 10 : 7,
        isDesktop ? (hasMultiple ? 9 : 12) : (hasMultiple ? 7 : 9),
      ),
      decoration: BoxDecoration(
        color: const Color(0xFFFAF8F3),
        borderRadius: BorderRadius.circular(5),
        border: Border.all(color: const Color(0x33000000), width: 1),
        boxShadow: const [
          BoxShadow(
            color: Color(0x5E000000),
            offset: Offset(0, 10),
            blurRadius: 24,
          ),
          BoxShadow(
            color: Color(0x28000000),
            offset: Offset(0, 2),
            blurRadius: 4,
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          // Save Screenshot Image Window
          Container(
            height: imageHeight,
            decoration: BoxDecoration(
              color: const Color(0xFF1A1918),
              borderRadius: BorderRadius.circular(2.5),
              border: Border.all(color: const Color(0x26000000), width: 1),
            ),
            clipBehavior: Clip.antiAlias,
            child: Stack(
              fit: StackFit.expand,
              children: [
                if (cachedShot != null)
                  Image.memory(
                    cachedShot.bytes,
                    key: ValueKey(
                      '${snapshot.screenshotPath}_${cachedShot.bytes.length}_${cachedShot.mtime}',
                    ),
                    fit: BoxFit.cover,
                    gaplessPlayback: true,
                    filterQuality: FilterQuality.none,
                  )
                else
                  Center(
                    child: Text(
                      game.monogram,
                      style: const TextStyle(
                        fontFamily: 'monospace',
                        fontSize: 22,
                        fontWeight: FontWeight.w800,
                        color: Color(0xFFEAE6DF),
                      ),
                    ),
                  ),
                if (snapshot.isAutosave)
                  Positioned(
                    top: 6,
                    left: 6,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 2.5,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xEB141312),
                        borderRadius: BorderRadius.circular(4),
                        border: Border.all(
                          color: const Color(0x52FFFFFF),
                          width: 1,
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            width: 5,
                            height: 5,
                            decoration: const BoxDecoration(
                              color: Color(0xFF4ADE80),
                              shape: BoxShape.circle,
                            ),
                          ),
                          const SizedBox(width: 4),
                          const Text(
                            'AUTO',
                            style: TextStyle(
                              fontFamily: 'monospace',
                              fontSize: 8.5,
                              fontWeight: FontWeight.w900,
                              color: Color(0xFFFAF8F4),
                              letterSpacing: 0.5,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          ),
          SizedBox(height: isDesktop ? 9 : 6),
          // Chin Row 1: Polaroid Caption + CONTINUE / LOAD button
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      snapshot.label.toUpperCase(),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: isDesktop ? 12 : 10,
                        fontWeight: FontWeight.w800,
                        color: const Color(0xFF181715),
                        height: 1.12,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      snapshot.filenameForGame(game.id),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontFamily: 'monospace',
                        fontSize: isDesktop ? 10 : 8.5,
                        fontWeight: FontWeight.w600,
                        color: const Color(0xFF57534C),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 6),
              Semantics(
                button: true,
                label: '$buttonLabel (${snapshot.label})',
                child: Tooltip(
                  message: '$buttonLabel — ${snapshot.label} ($slotFileLabel)',
                  child: MouseRegion(
                    cursor: SystemMouseCursors.click,
                    onEnter: (_) =>
                        setState(() => _hoveredPolaroidControl = 'action'),
                    onExit: (_) {
                      if (_hoveredPolaroidControl == 'action') {
                        setState(() => _hoveredPolaroidControl = null);
                      }
                    },
                    child: GestureDetector(
                      key: const ValueKey('polaroid_launch_btn'),
                      onTap: () {
                        if (widget.onLaunchSaveSlot != null) {
                          widget.onLaunchSaveSlot!(
                            game,
                            snapshot.slot,
                          );
                        } else {
                          widget.onLaunchGame(game);
                        }
                      },
                      child: Container(
                        padding: EdgeInsets.symmetric(
                          horizontal: isDesktop ? 12 : 8,
                          vertical: isDesktop ? 8 : 5,
                        ),
                        decoration: BoxDecoration(
                          color: isActionHovered
                              ? const Color(0xFF9E2B06)
                              : const Color(0xFF181715),
                          borderRadius: BorderRadius.circular(5),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            PlayTriangleIcon(
                              size: isDesktop ? 10 : 8.5,
                              color: const Color(0xFFFAF8F4),
                            ),
                            SizedBox(width: isDesktop ? 5 : 4),
                            Text(
                              buttonLabel,
                              style: TextStyle(
                                fontSize: isDesktop ? 11 : 9.5,
                                fontWeight: FontWeight.w800,
                                color: const Color(0xFFFAF8F4),
                                letterSpacing: 0.4,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
          // Chin Row 2: Tactile Polaroid Stack Flipper (ONLY when 2+ saves exist)
          if (hasMultiple) ...[
            SizedBox(height: isDesktop ? 7 : 5),
            Container(
              height: 1,
              color: const Color(0xFFE3DDD0),
            ),
            SizedBox(height: isDesktop ? 6 : 4),
            Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                _buildPolaroidStepButton(
                  key: const ValueKey('polaroid_prev_btn'),
                  controlId: 'prev',
                  tooltip: 'Newer save',
                  icon: Icons.chevron_left_rounded,
                  isDesktop: isDesktop,
                  onTap: () => _cyclePolaroid(-1, total),
                ),
                Expanded(
                  child: Text(
                    isDesktop
                        ? '${index + 1} / $total${index == 0 ? ' · LATEST' : ''}'
                        : '${index + 1} / $total',
                    textAlign: TextAlign.center,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontFamily: 'monospace',
                      fontSize: isDesktop ? 10.5 : 9.5,
                      fontWeight: FontWeight.w800,
                      color: const Color(0xFF282623),
                      letterSpacing: 0.4,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ),
                _buildPolaroidStepButton(
                  key: const ValueKey('polaroid_next_btn'),
                  controlId: 'next',
                  tooltip: 'Older save',
                  icon: Icons.chevron_right_rounded,
                  isDesktop: isDesktop,
                  onTap: () => _cyclePolaroid(1, total),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildPolaroidStepButton({
    required Key key,
    required String controlId,
    required String tooltip,
    required IconData icon,
    required bool isDesktop,
    required VoidCallback onTap,
  }) {
    final isHovered = _hoveredPolaroidControl == controlId;
    return Semantics(
      button: true,
      label: tooltip,
      child: Tooltip(
        message: tooltip,
        child: MouseRegion(
          cursor: SystemMouseCursors.click,
          onEnter: (_) => setState(() => _hoveredPolaroidControl = controlId),
          onExit: (_) {
            if (_hoveredPolaroidControl == controlId) {
              setState(() => _hoveredPolaroidControl = null);
            }
          },
          child: GestureDetector(
            key: key,
            behavior: HitTestBehavior.opaque,
            onTap: onTap,
            child: Container(
              width: isDesktop ? 30 : 32,
              height: isDesktop ? 22 : 24,
              decoration: BoxDecoration(
                color: isHovered
                    ? const Color(0xFF181715)
                    : const Color(0xFFEDE8DC),
                borderRadius: BorderRadius.circular(4),
                border: Border.all(
                  color: const Color(0xFFD5CFC1),
                  width: 1,
                ),
              ),
              child: Center(
                child: Icon(
                  icon,
                  size: isDesktop ? 16 : 17,
                  color: isHovered
                      ? const Color(0xFFFAF8F4)
                      : const Color(0xFF181715),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
