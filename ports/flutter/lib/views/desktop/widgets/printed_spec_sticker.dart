import 'dart:io';
import 'package:flutter/material.dart';
import '../../../models/game.dart';
import 'extra_engine_options_band.dart';

/// Refined Big-Box Specification Card (`SYSTEM & EDITION SPECIFICATIONS`).
///
/// Displays per-game capability-aware segmented controls (`GRAPHICS & ASPECT`,
/// `SOUND HARDWARE`, `DIALOGUE`, and `DISPLAY MODE` or `TOUCH INPUT`) with
/// live override status in the header and safe action separation in the footer.
class PrintedSpecSticker extends StatefulWidget {
  final Game game;
  final bool isDesktop;
  final bool isLandscapeCompact;
  final bool isPortraitMobile;
  final void Function(String field, String value) onStampOption;
  final VoidCallback onResetOverrides;
  final VoidCallback? onRemoveGame;

  const PrintedSpecSticker({
    super.key,
    required this.game,
    required this.isDesktop,
    required this.isLandscapeCompact,
    required this.isPortraitMobile,
    required this.onStampOption,
    required this.onResetOverrides,
    this.onRemoveGame,
  });

  static const Color _overrideInk = Color(0xFF9E2B06);

  static void _openFolderInExplorer(String path) {
    if (path.isEmpty) return;
    try {
      final dir = Directory(path);
      if (dir.existsSync()) {
        if (Platform.isWindows) {
          Process.run('explorer.exe', [dir.path]);
        } else if (Platform.isMacOS) {
          Process.run('open', [dir.path]);
        } else if (Platform.isLinux) {
          Process.run('xdg-open', [dir.path]);
        }
      }
    } catch (_) {}
  }

  @override
  State<PrintedSpecSticker> createState() => _PrintedSpecStickerState();
}

class _PrintedSpecStickerState extends State<PrintedSpecSticker> {
  bool _confirmingRemove = false;

  @override
  void didUpdateWidget(covariant PrintedSpecSticker oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.game.id != widget.game.id) {
      _confirmingRemove = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final game = widget.game;
    final isDesktop = widget.isDesktop;
    final isLandscapeCompact = widget.isLandscapeCompact;
    final isPortraitMobile = widget.isPortraitMobile;

    final isMobileOrCompact = !isDesktop;
    final windowOrTouchValue = isMobileOrCompact
        ? ((game.windowOrTouchMode == 'TRACKPAD') ? 'TRACKPAD' : 'DIRECT')
        : ((game.windowOrTouchMode == 'FULLSCREEN')
            ? 'FULLSCREEN'
            : 'WINDOWED');

    final cell1 = _buildSpecCell(
      title: 'GRAPHICS & ASPECT',
      field: 'videoFilter',
      choices: const ['4:3 PIXEL', '4:3 CRT', 'STRETCH'],
      activeValue: game.videoFilter,
      isOverridden: game.isFieldOverridden('videoFilter'),
    );

    final cell2 = _buildSpecCell(
      title: 'SOUND HARDWARE',
      field: 'soundHardware',
      choices: const ['AUTO', 'MT-32', 'ADLIB', 'GM'],
      activeValue: game.soundHardware,
      isOverridden: game.isFieldOverridden('soundHardware'),
    );

    final cell3 = _buildDialogueSpecCell(game);

    final cell4 = _buildSpecCell(
      title: isMobileOrCompact ? 'TOUCH INPUT' : 'DISPLAY MODE',
      field: 'windowOrTouchMode',
      choices: isMobileOrCompact
          ? const ['DIRECT', 'TRACKPAD']
          : const ['WINDOWED', 'FULLSCREEN'],
      activeValue: windowOrTouchValue,
      isOverridden: game.isFieldOverridden('windowOrTouchMode'),
    );

    final overrideCount = game.customOverrideCount;

    return Container(
      decoration: BoxDecoration(
        color: const Color(0xFFFAF8F3),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: const Color(0x28FFFFFF), width: 1),
        boxShadow: const [
          BoxShadow(
            color: Color(0x47000000),
            offset: Offset(0, 8),
            blurRadius: 20,
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Dark Charcoal Header Strip (#181715): Title + Live Override Status
          Container(
            color: const Color(0xFF181715),
            padding: EdgeInsets.symmetric(
              horizontal: isPortraitMobile ? 12 : 16,
              vertical: isPortraitMobile ? 8 : 9,
            ),
            child: Row(
              children: [
                const Expanded(
                  flex: 3,
                  child: Text(
                    'SYSTEM & EDITION SPECIFICATIONS',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                      color: Color(0xFFFAF8F4),
                      letterSpacing: 0.7,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Flexible(
                  flex: 2,
                  fit: FlexFit.tight,
                  child: Align(
                    alignment: Alignment.centerRight,
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerRight,
                      child: game.hasCustomOverrides
                          ? Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                if (!isPortraitMobile) ...[
                                  Text(
                                    '● $overrideCount Custom',
                                    style: const TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w700,
                                      color: Color(0xFFFF9E7D),
                                      fontFamilyFallback: ['Segoe UI Symbol'],
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                ],
                                Semantics(
                                  button: true,
                                  label: 'Reset custom overrides',
                                  child: Tooltip(
                                    message:
                                        'Reset per-game overrides to global defaults',
                                    child: MouseRegion(
                                      cursor: SystemMouseCursors.click,
                                      child: GestureDetector(
                                        key: const ValueKey(
                                          'reset_custom_overrides_btn',
                                        ),
                                        onTap: widget.onResetOverrides,
                                        child: Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 8,
                                            vertical: 3,
                                          ),
                                          decoration: BoxDecoration(
                                            color: const Color(0xFF2B2926),
                                            borderRadius:
                                                BorderRadius.circular(4),
                                            border: Border.all(
                                              color: const Color(0xFF45413C),
                                            ),
                                          ),
                                          child: const Text(
                                            '↺ Reset Custom',
                                            style: TextStyle(
                                              fontSize: 10.5,
                                              fontWeight: FontWeight.w700,
                                              color: Color(0xFFFAF8F4),
                                              fontFamilyFallback: [
                                                'Segoe UI Symbol',
                                              ],
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            )
                          : const Text(
                              'Using Global Defaults',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              textAlign: TextAlign.right,
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                                color: Color(0xFFB3ADA2),
                              ),
                            ),
                    ),
                  ),
                ),
              ],
            ),
          ),

          // 4 Capability-Aware Spec Cells (4 columns on Desktop, 2x2 grid on Portrait Mobile & Compact Landscape)
          if (isPortraitMobile || isLandscapeCompact)
            Column(
              children: [
                IntrinsicHeight(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Expanded(child: cell1),
                      Container(width: 1, color: const Color(0xFFE3DDD0)),
                      Expanded(child: cell4),
                    ],
                  ),
                ),
                Container(height: 1, color: const Color(0xFFE3DDD0)),
                IntrinsicHeight(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Expanded(child: cell2),
                      Container(width: 1, color: const Color(0xFFE3DDD0)),
                      Expanded(child: cell3),
                    ],
                  ),
                ),
              ],
            )
          else
            IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(child: cell1),
                  Container(width: 1, color: const Color(0xFFE3DDD0)),
                  Expanded(child: cell2),
                  Container(width: 1, color: const Color(0xFFE3DDD0)),
                  Expanded(child: cell3),
                  Container(width: 1, color: const Color(0xFFE3DDD0)),
                  Expanded(child: cell4),
                ],
              ),
            ),

          // Per-Game Engine & Edition Extra Options (Original GUI, Modded Audio, Alt Intro)
          ExtraEngineOptionsBand(
            game: game,
            isPortraitMobile: isPortraitMobile,
            onStampOption: widget.onStampOption,
          ),

          // Footer Strip (#EDE8DC): Left Folder Path Chip | Far Right Remove Game
          Container(
            decoration: const BoxDecoration(
              color: Color(0xFFEDE8DC),
              border: Border(
                top: BorderSide(color: Color(0xFFDDD6C6), width: 1),
              ),
            ),
            padding: EdgeInsets.symmetric(
              horizontal: isPortraitMobile ? 12 : 16,
              vertical: 8,
            ),
            child: Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 12,
              runSpacing: 6,
              children: [
                _buildFolderPathChip(game, isPortraitMobile: isPortraitMobile),
                _buildRemoveActionRow(),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFolderPathChip(Game game, {required bool isPortraitMobile}) {
    final badgeContent = Container(
      padding: const EdgeInsets.symmetric(
        horizontal: 8,
        vertical: 4,
      ),
      decoration: BoxDecoration(
        color: const Color(0xFFF6F3EA),
        borderRadius: BorderRadius.circular(5),
        border: Border.all(color: const Color(0xFFD6CFC0)),
      ),
      child: FittedBox(
        fit: BoxFit.scaleDown,
        alignment: Alignment.centerLeft,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.folder_open_rounded,
              size: 13,
              color: Color(0xFF4A4640),
            ),
            const SizedBox(width: 6),
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 260),
              child: Text(
                game.path.isEmpty ? 'Auto' : game.path,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontFamily: 'monospace',
                  fontSize: 10.5,
                  fontWeight: FontWeight.w700,
                  color: Color(0xFF282623),
                ),
              ),
            ),
            if (!isPortraitMobile) ...[
              const SizedBox(width: 8),
              Container(
                width: 1,
                height: 11,
                color: const Color(0xFFD0C9B9),
              ),
              const SizedBox(width: 8),
              const Text(
                'Open Folder ↗',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 10.5,
                  fontWeight: FontWeight.w800,
                  color: Color(0xFF181715),
                  fontFamilyFallback: ['Segoe UI Symbol'],
                ),
              ),
            ],
          ],
        ),
      ),
    );

    if (isPortraitMobile) {
      return badgeContent;
    }

    return Semantics(
      button: true,
      label: 'Open Game Folder (${game.path.isEmpty ? 'Auto' : game.path})',
      child: Tooltip(
        message: 'Open game folder in file manager',
        child: MouseRegion(
          cursor: SystemMouseCursors.click,
          child: GestureDetector(
            onTap: () => PrintedSpecSticker._openFolderInExplorer(game.path),
            child: badgeContent,
          ),
        ),
      ),
    );
  }

  Widget _buildRemoveActionRow() {
    if (_confirmingRemove) {
      return Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Semantics(
            button: true,
            label: 'Confirm Remove Game',
            child: MouseRegion(
              cursor: SystemMouseCursors.click,
              child: GestureDetector(
                key: const ValueKey('confirm_remove_game_btn'),
                onTap: () {
                  setState(() => _confirmingRemove = false);
                  widget.onRemoveGame?.call();
                },
                child: const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 4, vertical: 3),
                  child: Text(
                    'Confirm Remove?',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                      color: Color(0xFFB91C1C),
                    ),
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(width: 8),
          Semantics(
            button: true,
            label: 'Cancel Remove Game',
            child: MouseRegion(
              cursor: SystemMouseCursors.click,
              child: GestureDetector(
                key: const ValueKey('cancel_remove_game_btn'),
                onTap: () => setState(() => _confirmingRemove = false),
                child: const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 4, vertical: 3),
                  child: Text(
                    'Cancel',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: Color(0xFF57534C),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      );
    }

    return Semantics(
      button: true,
      label: 'Remove Game',
      child: Tooltip(
        message: 'Remove game from library',
        child: MouseRegion(
          cursor: SystemMouseCursors.click,
          child: GestureDetector(
            key: const ValueKey('remove_game_btn'),
            onTap: () => setState(() => _confirmingRemove = true),
            child: const Padding(
              padding: EdgeInsets.symmetric(vertical: 3),
              child: Text(
                'Remove Game',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  color: Color(0xFF57534C),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildSpecCell({
    required String title,
    required String field,
    required List<String> choices,
    required String activeValue,
    required bool isOverridden,
  }) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 6,
            runSpacing: 2,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(
                title,
                style: const TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.w800,
                  color: Color(0xFF4A4640),
                  letterSpacing: 0.5,
                ),
              ),
              if (isOverridden)
                const Text(
                  '● CUSTOM',
                  style: TextStyle(
                    fontSize: 9.5,
                    fontWeight: FontWeight.w800,
                    color: PrintedSpecSticker._overrideInk,
                    fontFamilyFallback: ['Segoe UI Symbol'],
                  ),
                ),
            ],
          ),
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.all(2.5),
            decoration: BoxDecoration(
              color: const Color(0xFFEDE8DC),
              borderRadius: BorderRadius.circular(6),
              border: Border.all(color: const Color(0xFFDDD6C6)),
            ),
            child: Wrap(
              spacing: 3,
              runSpacing: 3,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: choices.map((choice) {
                final isSelected =
                    choice.toUpperCase() == activeValue.toUpperCase();
                final pillBg = isSelected
                    ? (isOverridden
                        ? PrintedSpecSticker._overrideInk
                        : const Color(0xFF181715))
                    : Colors.transparent;
                final pillFg = isSelected
                    ? const Color(0xFFFAF8F4)
                    : const Color(0xFF45413B);

                return Semantics(
                  button: true,
                  selected: isSelected,
                  label: '$title: $choice',
                  child: MouseRegion(
                    cursor: SystemMouseCursors.click,
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: () => widget.onStampOption(field, choice),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 7,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: pillBg,
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: Text(
                          choice,
                          style: TextStyle(
                            fontSize: 10.5,
                            fontWeight:
                                isSelected ? FontWeight.w800 : FontWeight.w700,
                            color: pillFg,
                          ),
                        ),
                      ),
                    ),
                  ),
                );
              }).toList(),
            ),
          ),
        ],
      ),
    );
  }

  /// Cell 3: `DIALOGUE` — hides technical C++ macro names and renders a clean
  /// locked pill when the edition has no recorded speech (`game.hasNoSpeech`).
  Widget _buildDialogueSpecCell(Game game) {
    if (game.hasNoSpeech) {
      return Padding(
        padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'DIALOGUE',
              style: TextStyle(
                fontSize: 10,
                fontWeight: FontWeight.w800,
                color: Color(0xFF4A4640),
                letterSpacing: 0.5,
              ),
            ),
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
              decoration: BoxDecoration(
                color: const Color(0xFFEDE8DC),
                borderRadius: BorderRadius.circular(6),
                border: Border.all(color: const Color(0xFFDDD6C6)),
              ),
              child: const Text(
                'Subtitles Only (Floppy)',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                  color: Color(0xFF282623),
                ),
              ),
            ),
          ],
        ),
      );
    }

    return _buildSpecCell(
      title: 'DIALOGUE',
      field: 'dialogueMode',
      choices: const ['VOICE + SUBS', 'VOICE', 'SUBS'],
      activeValue: game.dialogueMode,
      isOverridden: game.isFieldOverridden('dialogueMode'),
    );
  }
}
