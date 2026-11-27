import 'dart:io';
import 'package:flutter/material.dart';
import '../../../models/game.dart';
import 'artwork_picker_dialog.dart';
import 'extra_engine_options_band.dart';

/// Clean dark archival modal dialog for per-game settings.
///
/// Hosts capability-aware segmented controls for Video Filter, Sound Hardware,
/// Dialogue Mode, Display / Touch Mode, optional [ExtraEngineOptionsBand],
/// SteamGridDB artwork controls, folder reveal (desktop), and two-step
/// confirmed game removal.
class GameSettingsDialog extends StatefulWidget {
  final Game game;
  final bool isDesktop;
  final bool isPortraitMobile;
  final void Function(String field, String value) onStampOption;
  final VoidCallback onResetOverrides;
  final VoidCallback? onRemoveGame;
  final String steamGridDbApiKey;
  final bool isFetchingArtwork;
  final Future<bool> Function({bool forceRefresh})? onFetchArtwork;
  final VoidCallback? onArtworkChanged;

  const GameSettingsDialog({
    super.key,
    required this.game,
    required this.isDesktop,
    required this.isPortraitMobile,
    required this.onStampOption,
    required this.onResetOverrides,
    this.onRemoveGame,
    this.steamGridDbApiKey = '',
    this.isFetchingArtwork = false,
    this.onFetchArtwork,
    this.onArtworkChanged,
  });

  static Future<void> show(
    BuildContext context, {
    required Game game,
    required bool isDesktop,
    required bool isPortraitMobile,
    required void Function(String field, String value) onStampOption,
    required VoidCallback onResetOverrides,
    VoidCallback? onRemoveGame,
    String steamGridDbApiKey = '',
    bool isFetchingArtwork = false,
    Future<bool> Function({bool forceRefresh})? onFetchArtwork,
    VoidCallback? onArtworkChanged,
  }) {
    return showDialog<void>(
      context: context,
      barrierColor: const Color(0xB809090B),
      builder: (dialogContext) => GameSettingsDialog(
        game: game,
        isDesktop: isDesktop,
        isPortraitMobile: isPortraitMobile,
        onStampOption: onStampOption,
        onResetOverrides: onResetOverrides,
        onRemoveGame: onRemoveGame,
        steamGridDbApiKey: steamGridDbApiKey,
        isFetchingArtwork: isFetchingArtwork,
        onFetchArtwork: onFetchArtwork,
        onArtworkChanged: onArtworkChanged,
      ),
    );
  }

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
  State<GameSettingsDialog> createState() => _GameSettingsDialogState();
}

class _GameSettingsDialogState extends State<GameSettingsDialog> {
  static const Color _surfaceBg = Color(0xFF17171B);
  static const Color _sectionBg = Color(0xFF1F1F24);
  static const Color _borderColor = Color(0xFF2D2D34);
  static const Color _primaryInk = Color(0xFFFAF8F4);
  static const Color _mutedInk = Color(0xFFA09C96);
  static const Color _accentInk = Color(0xFFE5A46B);

  late Game _localGame;
  bool _confirmingRemove = false;
  late bool _isFetchingArtwork;
  String? _artworkStatus;

  @override
  void initState() {
    super.initState();
    _localGame = widget.game;
    _isFetchingArtwork = widget.isFetchingArtwork;
  }

  Future<void> _handleFetchArtwork() async {
    final cb = widget.onFetchArtwork;
    if (cb == null || _isFetchingArtwork) return;
    setState(() {
      _isFetchingArtwork = true;
      _artworkStatus = null;
    });
    try {
      final updated = await cb(forceRefresh: true);
      if (!mounted) return;
      setState(() {
        _isFetchingArtwork = false;
        _artworkStatus = updated ? 'Artwork updated' : 'No new artwork found';
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isFetchingArtwork = false;
        _artworkStatus = 'Artwork fetch failed';
      });
    }
  }

  void _openArtworkPicker() {
    ArtworkPickerDialog.show(
      context,
      game: _localGame,
      apiKey: widget.steamGridDbApiKey,
      onArtworkUpdated: () {
        widget.onArtworkChanged?.call();
        if (mounted) {
          setState(() {
            _artworkStatus = 'Artwork updated';
          });
        }
      },
    );
  }

  void _handleOptionChange(String field, String value) {
    widget.onStampOption(field, value);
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

  void _handleReset() {
    widget.onResetOverrides();
    setState(() {
      _localGame = _localGame.resetCustomOverrides();
    });
  }

  @override
  Widget build(BuildContext context) {
    final game = _localGame;
    final overrideCount = game.customOverrideCount;
    final isMobile = !widget.isDesktop;

    final String activeDisplayOrTouch = isMobile
        ? ((game.windowOrTouchMode == 'TRACKPAD' ||
                game.windowOrTouchMode == 'DRAG')
            ? 'TRACKPAD'
            : 'DIRECT')
        : (game.windowOrTouchMode == 'FULLSCREEN' ? 'FULLSCREEN' : 'WINDOWED');

    return Dialog(
      key: const ValueKey('game_settings_dialog'),
      backgroundColor: Colors.transparent,
      insetPadding: EdgeInsets.symmetric(
        horizontal: widget.isPortraitMobile ? 16 : 32,
        vertical: 24,
      ),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 560, maxHeight: 680),
        child: Container(
          decoration: BoxDecoration(
            color: _surfaceBg,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: _borderColor, width: 1),
            boxShadow: const [
              BoxShadow(
                color: Color(0x88000000),
                offset: Offset(0, 18),
                blurRadius: 42,
              ),
            ],
          ),
          clipBehavior: Clip.antiAlias,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Header
              Container(
                padding: const EdgeInsets.fromLTRB(20, 16, 14, 14),
                decoration: const BoxDecoration(
                  color: Color(0xFF131316),
                  border: Border(
                    bottom: BorderSide(color: _borderColor, width: 1),
                  ),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            game.cleanTitle,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w800,
                              color: _primaryInk,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            overrideCount > 0
                                ? '$overrideCount custom override${overrideCount == 1 ? '' : 's'}'
                                : 'Using global defaults',
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w600,
                              color: overrideCount > 0 ? _accentInk : _mutedInk,
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (overrideCount > 0) ...[
                      const SizedBox(width: 8),
                      Semantics(
                        button: true,
                        label: 'Reset custom overrides',
                        child: Tooltip(
                          message:
                              'Reset per-game overrides to global defaults',
                          child: MouseRegion(
                            cursor: SystemMouseCursors.click,
                            child: GestureDetector(
                              key: const ValueKey('reset_custom_overrides_btn'),
                              onTap: _handleReset,
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 6,
                                ),
                                decoration: BoxDecoration(
                                  color: _sectionBg,
                                  borderRadius: BorderRadius.circular(7),
                                  border: Border.all(color: _borderColor),
                                ),
                                child: const Text(
                                  '↺ Reset Custom',
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w700,
                                    color: _primaryInk,
                                    fontFamilyFallback: ['Segoe UI Symbol'],
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                    const SizedBox(width: 6),
                    Semantics(
                      button: true,
                      label: 'Close settings',
                      child: IconButton(
                        key: const ValueKey('close_game_settings_btn'),
                        tooltip: 'Close',
                        icon: const Icon(
                          Icons.close_rounded,
                          size: 20,
                          color: _mutedInk,
                        ),
                        onPressed: () => Navigator.of(context).pop(),
                      ),
                    ),
                  ],
                ),
              ),

              // Body
              Flexible(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(20, 16, 20, 18),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _buildSegmentedGroup(
                        title: 'VIDEO FILTER',
                        field: 'videoFilter',
                        options: const [
                          (label: '4:3 PIXEL', value: '4:3 PIXEL'),
                          (label: '4:3 CRT', value: '4:3 CRT'),
                          (label: 'STRETCH', value: 'STRETCH'),
                        ],
                        activeValue: game.videoFilter,
                        isOverridden: game.isFieldOverridden('videoFilter'),
                      ),
                      const SizedBox(height: 14),
                      _buildSegmentedGroup(
                        title: 'SOUND HARDWARE',
                        field: 'soundHardware',
                        options: const [
                          (label: 'AUTO', value: 'AUTO'),
                          (label: 'MT-32', value: 'MT-32'),
                          (label: 'ADLIB', value: 'ADLIB'),
                          (label: 'GM', value: 'GM'),
                        ],
                        activeValue: game.soundHardware,
                        isOverridden: game.isFieldOverridden('soundHardware'),
                      ),
                      const SizedBox(height: 14),
                      _buildDialogueGroup(game),
                      const SizedBox(height: 14),
                      _buildSegmentedGroup(
                        title: isMobile ? 'TOUCH MODE' : 'DISPLAY MODE',
                        field: 'windowOrTouchMode',
                        options: isMobile
                            ? const [
                                (label: 'DRAG', value: 'TRACKPAD'),
                                (label: 'DIRECT', value: 'DIRECT'),
                              ]
                            : const [
                                (label: 'WINDOWED', value: 'WINDOWED'),
                                (label: 'FULLSCREEN', value: 'FULLSCREEN'),
                              ],
                        activeValue: activeDisplayOrTouch,
                        isOverridden:
                            game.isFieldOverridden('windowOrTouchMode'),
                      ),
                      if (game.extraGuiOptions.isNotEmpty) ...[
                        const SizedBox(height: 16),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(10),
                          child: ExtraEngineOptionsBand(
                            game: game,
                            isPortraitMobile: widget.isPortraitMobile,
                            onStampOption: _handleOptionChange,
                          ),
                        ),
                      ],
                      const SizedBox(height: 14),
                      _buildArtworkSection(game),
                    ],
                  ),
                ),
              ),

              // Footer
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 20,
                  vertical: 12,
                ),
                decoration: const BoxDecoration(
                  color: Color(0xFF131316),
                  border: Border(
                    top: BorderSide(color: _borderColor, width: 1),
                  ),
                ),
                child: Row(
                  children: [
                    if (widget.isDesktop)
                      Semantics(
                        button: true,
                        label: 'Open Game Folder',
                        child: Tooltip(
                          message: game.path.isEmpty
                              ? 'Open game folder'
                              : game.path,
                          child: MouseRegion(
                            cursor: SystemMouseCursors.click,
                            child: GestureDetector(
                              key: const ValueKey('open_game_folder_btn'),
                              onTap: () => GameSettingsDialog
                                  ._openFolderInExplorer(game.path),
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 11,
                                  vertical: 7,
                                ),
                                decoration: BoxDecoration(
                                  color: _sectionBg,
                                  borderRadius: BorderRadius.circular(7),
                                  border: Border.all(color: _borderColor),
                                ),
                                child: const Text(
                                  'Open Folder ↗',
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w700,
                                    color: _primaryInk,
                                    fontFamilyFallback: ['Segoe UI Symbol'],
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    const Spacer(),
                    if (widget.onRemoveGame != null) _buildRemoveActionRow(),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSegmentedGroup({
    required String title,
    required String field,
    required List<({String label, String value})> options,
    required String activeValue,
    required bool isOverridden,
  }) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: _sectionBg,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: _borderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                title,
                style: const TextStyle(
                  fontSize: 10.5,
                  fontWeight: FontWeight.w800,
                  color: _mutedInk,
                  letterSpacing: 0.7,
                ),
              ),
              if (isOverridden) ...[
                const SizedBox(width: 8),
                const Text(
                  '● CUSTOM',
                  style: TextStyle(
                    fontSize: 9.5,
                    fontWeight: FontWeight.w800,
                    color: _accentInk,
                    fontFamilyFallback: ['Segoe UI Symbol'],
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: options.map((opt) {
              final isSelected =
                  opt.value.toUpperCase() == activeValue.toUpperCase();
              return Semantics(
                button: true,
                selected: isSelected,
                label: '$title: ${opt.label}',
                child: MouseRegion(
                  cursor: SystemMouseCursors.click,
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () => _handleOptionChange(field, opt.value),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 11,
                        vertical: 7,
                      ),
                      decoration: BoxDecoration(
                        color: isSelected
                            ? (isOverridden
                                ? const Color(0xFF9E2B06)
                                : _primaryInk)
                            : const Color(0xFF141418),
                        borderRadius: BorderRadius.circular(7),
                        border: Border.all(
                          color: isSelected
                              ? (isOverridden
                                  ? const Color(0xFFBF3B0F)
                                  : _primaryInk)
                              : _borderColor,
                        ),
                      ),
                      child: Text(
                        opt.label,
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight:
                              isSelected ? FontWeight.w800 : FontWeight.w600,
                          color: isSelected
                              ? (isOverridden
                                  ? _primaryInk
                                  : const Color(0xFF121215))
                              : const Color(0xFFD5D2CB),
                        ),
                      ),
                    ),
                  ),
                ),
              );
            }).toList(),
          ),
        ],
      ),
    );
  }

  Widget _buildDialogueGroup(Game game) {
    if (game.hasNoSpeech) {
      return Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: _sectionBg,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: _borderColor),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'DIALOGUE MODE',
              style: TextStyle(
                fontSize: 10.5,
                fontWeight: FontWeight.w800,
                color: _mutedInk,
                letterSpacing: 0.7,
              ),
            ),
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
              decoration: BoxDecoration(
                color: const Color(0xFF141418),
                borderRadius: BorderRadius.circular(7),
                border: Border.all(color: _borderColor),
              ),
              child: const Text(
                'Subtitles Only (Floppy)',
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w700,
                  color: _mutedInk,
                ),
              ),
            ),
          ],
        ),
      );
    }

    return _buildSegmentedGroup(
      title: 'DIALOGUE MODE',
      field: 'dialogueMode',
      options: const [
        (label: 'VOICE + SUBS', value: 'VOICE + SUBS'),
        (label: 'VOICE', value: 'VOICE'),
        (label: 'SUBS', value: 'SUBS'),
      ],
      activeValue: game.dialogueMode,
      isOverridden: game.isFieldOverridden('dialogueMode'),
    );
  }

  Widget _buildArtworkSection(Game game) {
    final hasApiKey = widget.steamGridDbApiKey.trim().isNotEmpty;
    final hasExistingArt =
        game.heroImagePath != null || game.boxArtPath != null;

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: _sectionBg,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: _borderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'ARTWORK (STEAMGRIDDB)',
            style: TextStyle(
              fontSize: 10.5,
              fontWeight: FontWeight.w800,
              color: _mutedInk,
              letterSpacing: 0.7,
            ),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              OutlinedButton.icon(
                key: const ValueKey('game_settings_fetch_art_btn'),
                onPressed:
                    (!hasApiKey || _isFetchingArtwork || widget.onFetchArtwork == null)
                        ? null
                        : _handleFetchArtwork,
                icon: _isFetchingArtwork
                    ? const SizedBox(
                        width: 13,
                        height: 13,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: _accentInk,
                        ),
                      )
                    : const Icon(Icons.refresh_rounded, size: 15),
                label: Text(
                  hasExistingArt ? 'Refresh Artwork' : 'Fetch Artwork',
                  style: const TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                style: OutlinedButton.styleFrom(
                  foregroundColor: _primaryInk,
                  disabledForegroundColor: _mutedInk,
                  backgroundColor: const Color(0xFF141418),
                  side: const BorderSide(color: _borderColor),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 11,
                    vertical: 8,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(7),
                  ),
                ),
              ),
              OutlinedButton.icon(
                key: const ValueKey('game_settings_choose_art_btn'),
                onPressed: hasApiKey ? _openArtworkPicker : null,
                icon: const Icon(Icons.photo_library_outlined, size: 15),
                label: const Text(
                  'Choose Artwork…',
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                style: OutlinedButton.styleFrom(
                  foregroundColor: _primaryInk,
                  disabledForegroundColor: _mutedInk,
                  backgroundColor: const Color(0xFF141418),
                  side: const BorderSide(color: _borderColor),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 11,
                    vertical: 8,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(7),
                  ),
                ),
              ),
            ],
          ),
          if (!hasApiKey) ...[
            const SizedBox(height: 8),
            const Text(
              'Add SteamGridDB API key in Global Settings',
              key: ValueKey('game_settings_sgdb_hint'),
              style: TextStyle(
                fontSize: 11,
                color: _mutedInk,
              ),
            ),
          ] else if (_artworkStatus != null) ...[
            const SizedBox(height: 8),
            Text(
              _artworkStatus!,
              style: const TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: _accentInk,
              ),
            ),
          ],
        ],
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
                  Navigator.of(context).pop();
                  widget.onRemoveGame?.call();
                },
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xFF7F1D1D),
                    borderRadius: BorderRadius.circular(7),
                    border: Border.all(color: const Color(0xFFB91C1C)),
                  ),
                  child: const Text(
                    'Confirm Remove?',
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w800,
                      color: _primaryInk,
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
                  padding: EdgeInsets.symmetric(horizontal: 6, vertical: 6),
                  child: Text(
                    'Cancel',
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                      color: _mutedInk,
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
              padding: EdgeInsets.symmetric(horizontal: 6, vertical: 6),
              child: Text(
                'Remove Game',
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w700,
                  color: Color(0xFFE07A7A),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
