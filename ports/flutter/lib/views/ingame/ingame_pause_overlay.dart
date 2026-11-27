import 'package:flutter/material.dart';

/// Modal pause menu shell rendered above the paused game surface.
///
/// Provides the dimmed backdrop, Big-Box header (`Game Paused`, optional
/// `Game Menu` native menu trigger, and `Resume (Esc)`), `Save Game` /
/// `Load Game` / `Options` tab strip, save confirmation/warning banner,
/// animated tab body switcher, and `Quit to Library` footer bar.
class InGamePauseOverlay extends StatelessWidget {
  final String gameCleanTitle;
  final Color boxColor;
  final int selectedTab;
  final int saveSlotCount;
  final String? saveBannerMessage;
  final bool saveBannerIsError;
  final String? originalMenuKeyLabel;
  final VoidCallback? onOpenOriginalMenu;
  final ValueChanged<int> onSelectTab;
  final VoidCallback onResume;
  final VoidCallback onQuitToLibrary;
  final Widget saveTab;
  final Widget loadTab;
  final Widget optionsTab;

  const InGamePauseOverlay({
    super.key,
    required this.gameCleanTitle,
    required this.boxColor,
    required this.selectedTab,
    required this.saveSlotCount,
    required this.saveBannerMessage,
    required this.saveBannerIsError,
    this.originalMenuKeyLabel,
    this.onOpenOriginalMenu,
    required this.onSelectTab,
    required this.onResume,
    required this.onQuitToLibrary,
    required this.saveTab,
    required this.loadTab,
    required this.optionsTab,
  });

  @override
  Widget build(BuildContext context) {
    final hasOriginalMenu =
        originalMenuKeyLabel != null && onOpenOriginalMenu != null;

    return LayoutBuilder(
      builder: (context, constraints) {
        final isCompactWidth = constraints.maxWidth < 460;
        final isCompactHeight = constraints.maxHeight < 440;
        final outerPad = (isCompactWidth || isCompactHeight) ? 8.0 : 16.0;
        final headerHPad = isCompactWidth ? 12.0 : 18.0;
        final headerVPad = isCompactHeight ? 8.0 : 14.0;
        final tabHPad = isCompactWidth ? 12.0 : 18.0;
        final tabVPad = isCompactHeight ? 6.0 : 10.0;
        final bodyPad = (isCompactWidth || isCompactHeight) ? 10.0 : 16.0;
        final footerVPad = isCompactHeight ? 6.0 : 10.0;

        return Container(
          key: const ValueKey('f5_overlay_menu'),
          color: const Color(0xBD000000),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 680, maxHeight: 560),
              child: Padding(
                padding: EdgeInsets.all(outerPad),
                child: Container(
                  decoration: BoxDecoration(
                    color: const Color(0xFFFFFDF7),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: const Color(0xFF121212),
                      width: 3.5,
                    ),
                    boxShadow: const [
                      BoxShadow(
                        color: Color(0xFF121212),
                        offset: Offset(8, 8),
                        blurRadius: 0,
                      ),
                    ],
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      // Header: Game Title + Subtitle ("Game Paused") + optional Game Menu + Resume (Esc)
                      Container(
                        padding: EdgeInsets.symmetric(
                          horizontal: headerHPad,
                          vertical: headerVPad,
                        ),
                        color: const Color(0xFF121212),
                        child: Row(
                          children: [
                            Container(
                              width: 12,
                              height: 12,
                              decoration: BoxDecoration(
                                color: boxColor,
                                shape: BoxShape.circle,
                              ),
                            ),
                            SizedBox(width: isCompactWidth ? 8 : 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    gameCleanTitle,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: isCompactWidth ? 14 : 16,
                                      fontWeight: FontWeight.w900,
                                      color: const Color(0xFFFFFDF7),
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  const Text(
                                    'Game Paused',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w600,
                                      color: Color(0xFFB5B5B5),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 8),
                            if (hasOriginalMenu) ...[
                              Semantics(
                                button: true,
                                label: 'Game Menu (${originalMenuKeyLabel!})',
                                child: Tooltip(
                                  message:
                                      'Open original in-game menu (${originalMenuKeyLabel!})',
                                  child: MouseRegion(
                                    cursor: SystemMouseCursors.click,
                                    child: GestureDetector(
                                      key: const ValueKey(
                                        'overlay_original_menu_btn',
                                      ),
                                      onTap: onOpenOriginalMenu,
                                      child: Container(
                                        padding: EdgeInsets.symmetric(
                                          horizontal: isCompactWidth ? 8 : 11,
                                          vertical: isCompactHeight ? 5 : 7,
                                        ),
                                        decoration: BoxDecoration(
                                          color: const Color(0xFF242426),
                                          borderRadius:
                                              BorderRadius.circular(6),
                                          border: Border.all(
                                            color: const Color(0xFF555558),
                                            width: 1.5,
                                          ),
                                        ),
                                        child: Text(
                                          'Game Menu (${originalMenuKeyLabel!})',
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            fontSize:
                                                isCompactWidth ? 10.5 : 11.5,
                                            fontWeight: FontWeight.w800,
                                            color: const Color(0xFFFFFDF7),
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                              SizedBox(width: isCompactWidth ? 6 : 8),
                            ],
                            Semantics(
                              button: true,
                              label: 'Resume (Esc)',
                              child: Tooltip(
                                message: 'Resume game (Esc)',
                                child: MouseRegion(
                                  cursor: SystemMouseCursors.click,
                                  child: GestureDetector(
                                    onTap: onResume,
                                    child: Container(
                                      padding: EdgeInsets.symmetric(
                                        horizontal: isCompactWidth ? 10 : 14,
                                        vertical: isCompactHeight ? 5 : 7,
                                      ),
                                      decoration: BoxDecoration(
                                        color: boxColor,
                                        borderRadius: BorderRadius.circular(6),
                                      ),
                                      child: Text(
                                        'Resume (Esc)',
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          fontSize: isCompactWidth ? 11 : 12,
                                          fontWeight: FontWeight.w900,
                                          color: const Color(0xFF121212),
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),

                      // 3 Clean Tabs: Save Game | Load Game | Options
                      Container(
                        padding: EdgeInsets.symmetric(
                          horizontal: tabHPad,
                          vertical: tabVPad,
                        ),
                        decoration: const BoxDecoration(
                          color: Color(0xFFF4F1E8),
                          border: Border(
                            bottom: BorderSide(
                              color: Color(0xFF121212),
                              width: 2,
                            ),
                          ),
                        ),
                        child: Wrap(
                          spacing: isCompactWidth ? 6 : 8,
                          runSpacing: 6,
                          children: [
                            _OverlayTabButton(
                              label: 'Save Game',
                              isSelected: selectedTab == 0,
                              compact: isCompactWidth || isCompactHeight,
                              onTap: () => onSelectTab(0),
                            ),
                            _OverlayTabButton(
                              label: 'Load Game ($saveSlotCount)',
                              isSelected: selectedTab == 1,
                              compact: isCompactWidth || isCompactHeight,
                              onTap: () => onSelectTab(1),
                            ),
                            _OverlayTabButton(
                              label: 'Options',
                              isSelected: selectedTab == 2,
                              compact: isCompactWidth || isCompactHeight,
                              onTap: () => onSelectTab(2),
                            ),
                          ],
                        ),
                      ),

                      // Live Save Confirmation / Warning Banner (when a slot save was attempted)
                      if (saveBannerMessage != null && selectedTab == 0)
                        Container(
                          padding: EdgeInsets.symmetric(
                            horizontal: tabHPad,
                            vertical: isCompactHeight ? 5 : 8,
                          ),
                          decoration: BoxDecoration(
                            color: saveBannerIsError
                                ? const Color(0xFFFFB000)
                                : const Color(0xFF1ED760),
                            border: const Border(
                              bottom: BorderSide(
                                color: Color(0xFF121212),
                                width: 2,
                              ),
                            ),
                          ),
                          child: Row(
                            children: [
                              Expanded(
                                child: Text(
                                  saveBannerMessage!,
                                  style: const TextStyle(
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w900,
                                    color: Color(0xFF121212),
                                  ),
                                ),
                              ),
                              Semantics(
                                button: true,
                                label: 'Resume Game',
                                child: MouseRegion(
                                  cursor: SystemMouseCursors.click,
                                  child: GestureDetector(
                                    onTap: onResume,
                                    child: const Text(
                                      'Resume Game →',
                                      style: TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w900,
                                        color: Color(0xFF121212),
                                        decoration: TextDecoration.underline,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),

                      // Tab Body
                      Expanded(
                        child: Padding(
                          padding: EdgeInsets.all(bodyPad),
                          child: AnimatedSwitcher(
                            duration: const Duration(milliseconds: 150),
                            child: switch (selectedTab) {
                              0 => saveTab,
                              1 => loadTab,
                              _ => optionsTab,
                            },
                          ),
                        ),
                      ),

                      // Footer Bar: Resume (Esc) & Quit to Library
                      Container(
                        padding: EdgeInsets.symmetric(
                          horizontal: headerHPad,
                          vertical: footerVPad,
                        ),
                        decoration: const BoxDecoration(
                          color: Color(0xFFF4F1E8),
                          border: Border(
                            top: BorderSide(color: Color(0xFF121212), width: 2),
                          ),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Flexible(
                              child: Semantics(
                                button: true,
                                label: 'Resume (Esc)',
                                child: Tooltip(
                                  message: 'Resume game (Esc)',
                                  child: MouseRegion(
                                    cursor: SystemMouseCursors.click,
                                    child: GestureDetector(
                                      onTap: onResume,
                                      child: const Text(
                                        'Resume (Esc)',
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w800,
                                          color: Color(0xFF333333),
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Semantics(
                              button: true,
                              label: 'Quit to Library',
                              child: Tooltip(
                                message:
                                    'Auto-save and return to game library',
                                child: MouseRegion(
                                  cursor: SystemMouseCursors.click,
                                  child: GestureDetector(
                                    onTap: onQuitToLibrary,
                                    child: Container(
                                      padding: EdgeInsets.symmetric(
                                        horizontal: 14,
                                        vertical: isCompactHeight ? 5 : 7,
                                      ),
                                      decoration: BoxDecoration(
                                        color: const Color(0xFFE6192E),
                                        borderRadius: BorderRadius.circular(6),
                                        border: Border.all(
                                          color: const Color(0xFF121212),
                                          width: 2,
                                        ),
                                      ),
                                      child: const Text(
                                        'Quit to Library',
                                        style: TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w900,
                                          color: Color(0xFFFFFFFF),
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

/// Auto-dimming floating top-right menu HUD pill shown while unpaused.
///
/// Encapsulates its own hover opacity state so mouse hover transitions do not
/// trigger rebuilds of the active video frame surface.
/// When [originalMenuKeyLabel] and [onOpenOriginalMenu] are provided, exposes
/// both `Game Menu (F5)` (dispatched directly to the live engine) and
/// `Menu (Ctrl+F5)` (StammVM pause/save/options overlay) for 1-click/tap access.
class InGameMenuPill extends StatefulWidget {
  final Color accentColor;
  final VoidCallback onTap;
  final bool usesOriginalMenu;
  final String? originalMenuKeyLabel;
  final VoidCallback? onOpenOriginalMenu;
  final bool showMobileControls;
  final bool isTrackpadActive;
  final VoidCallback? onToggleTrackpad;
  final bool isGamepadVisible;
  final VoidCallback? onToggleGamepad;
  final bool isKeyboardVisible;
  final VoidCallback? onToggleKeyboard;

  const InGameMenuPill({
    super.key,
    required this.accentColor,
    required this.onTap,
    this.usesOriginalMenu = false,
    this.originalMenuKeyLabel,
    this.onOpenOriginalMenu,
    this.showMobileControls = false,
    this.isTrackpadActive = false,
    this.onToggleTrackpad,
    this.isGamepadVisible = false,
    this.onToggleGamepad,
    this.isKeyboardVisible = false,
    this.onToggleKeyboard,
  });

  @override
  State<InGameMenuPill> createState() => _InGameMenuPillState();
}

class _InGameMenuPillState extends State<InGameMenuPill> {
  String? _hoveredPart;

  @override
  Widget build(BuildContext context) {
    final hasOriginal = widget.originalMenuKeyLabel != null &&
        widget.onOpenOriginalMenu != null;
    final hasMobileTrackpad =
        widget.showMobileControls && widget.onToggleTrackpad != null;
    final hasMobileKeyboard =
        widget.showMobileControls && widget.onToggleKeyboard != null;
    final hasMobileGamepad =
        widget.showMobileControls && widget.onToggleGamepad != null;
    final stammLabel =
        (hasOriginal || widget.usesOriginalMenu) ? 'Menu (Ctrl+F5)' : 'Menu (F5)';
    final isHoveringAny = _hoveredPart != null;

    return Positioned(
      top: 10,
      right: 10,
      child: AnimatedOpacity(
        duration: const Duration(milliseconds: 150),
        opacity: isHoveringAny ? 1.0 : 0.72,
        child: Container(
          decoration: BoxDecoration(
            color: const Color(0xE6121212),
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color: isHoveringAny
                  ? widget.accentColor
                  : const Color(0x66FFFFFF),
              width: 1.5,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (hasMobileTrackpad) ...[
                Semantics(
                  button: true,
                  toggled: widget.isTrackpadActive,
                  label: 'Toggle Trackpad Mode',
                  child: Tooltip(
                    message: widget.isTrackpadActive
                        ? 'Trackpad mode ON (tap for Direct touch)'
                        : 'Direct touch (tap for fine Trackpad mode)',
                    child: MouseRegion(
                      cursor: SystemMouseCursors.click,
                      onEnter: (_) => setState(() => _hoveredPart = 'trk'),
                      onExit: (_) {
                        if (_hoveredPart == 'trk') {
                          setState(() => _hoveredPart = null);
                        }
                      },
                      child: GestureDetector(
                        key: const ValueKey('hud_trackpad_toggle_btn'),
                        behavior: HitTestBehavior.opaque,
                        onTap: widget.onToggleTrackpad,
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(10, 6, 8, 6),
                          child: Icon(
                            Icons.mouse_rounded,
                            size: 16,
                            color: (widget.isTrackpadActive ||
                                    _hoveredPart == 'trk')
                                ? widget.accentColor
                                : const Color(0xFFF5F5F5),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                Container(
                  width: 1,
                  height: 15,
                  color: const Color(0x44FFFFFF),
                ),
              ],
              if (hasMobileKeyboard) ...[
                Semantics(
                  button: true,
                  toggled: widget.isKeyboardVisible,
                  label: 'Toggle Soft Keyboard',
                  child: Tooltip(
                    message: widget.isKeyboardVisible
                        ? 'Hide keyboard'
                        : 'Show keyboard',
                    child: MouseRegion(
                      cursor: SystemMouseCursors.click,
                      onEnter: (_) => setState(() => _hoveredPart = 'kbd'),
                      onExit: (_) {
                        if (_hoveredPart == 'kbd') {
                          setState(() => _hoveredPart = null);
                        }
                      },
                      child: GestureDetector(
                        key: const ValueKey('hud_keyboard_toggle_btn'),
                        behavior: HitTestBehavior.opaque,
                        onTap: widget.onToggleKeyboard,
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(10, 6, 8, 6),
                          child: Icon(
                            Icons.keyboard_rounded,
                            size: 16,
                            color: (widget.isKeyboardVisible ||
                                    _hoveredPart == 'kbd')
                                ? widget.accentColor
                                : const Color(0xFFF5F5F5),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                Container(
                  width: 1,
                  height: 15,
                  color: const Color(0x44FFFFFF),
                ),
              ],
              if (hasMobileGamepad) ...[
                Semantics(
                  button: true,
                  toggled: widget.isGamepadVisible,
                  label: 'Toggle Virtual Gamepad',
                  child: Tooltip(
                    message: widget.isGamepadVisible
                        ? 'Hide virtual gamepad'
                        : 'Show virtual gamepad',
                    child: MouseRegion(
                      cursor: SystemMouseCursors.click,
                      onEnter: (_) => setState(() => _hoveredPart = 'pad'),
                      onExit: (_) {
                        if (_hoveredPart == 'pad') {
                          setState(() => _hoveredPart = null);
                        }
                      },
                      child: GestureDetector(
                        key: const ValueKey('hud_gamepad_toggle_btn'),
                        behavior: HitTestBehavior.opaque,
                        onTap: widget.onToggleGamepad,
                        child: Padding(
                          padding: EdgeInsets.fromLTRB(
                            hasMobileKeyboard ? 8 : 10,
                            6,
                            8,
                            6,
                          ),
                          child: Icon(
                            Icons.sports_esports_rounded,
                            size: 16,
                            color: (widget.isGamepadVisible ||
                                    _hoveredPart == 'pad')
                                ? widget.accentColor
                                : const Color(0xFFF5F5F5),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                Container(
                  width: 1,
                  height: 15,
                  color: const Color(0x44FFFFFF),
                ),
              ],
              if (hasOriginal) ...[
                Semantics(
                  button: true,
                  label: 'Game Menu (${widget.originalMenuKeyLabel!})',
                  child: Tooltip(
                    message:
                        'Open original in-game menu (${widget.originalMenuKeyLabel!})',
                    child: MouseRegion(
                      cursor: SystemMouseCursors.click,
                      onEnter: (_) => setState(() => _hoveredPart = 'orig'),
                      onExit: (_) {
                        if (_hoveredPart == 'orig') {
                          setState(() => _hoveredPart = null);
                        }
                      },
                      child: GestureDetector(
                        key: const ValueKey('hud_original_menu_btn'),
                        behavior: HitTestBehavior.opaque,
                        onTap: widget.onOpenOriginalMenu,
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(12, 6, 10, 6),
                          child: Text(
                            'Game Menu (${widget.originalMenuKeyLabel!})',
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w800,
                              color: _hoveredPart == 'orig'
                                  ? widget.accentColor
                                  : const Color(0xFFF5F5F5),
                              letterSpacing: 0.2,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                Container(
                  width: 1,
                  height: 15,
                  color: const Color(0x44FFFFFF),
                ),
              ],
              Semantics(
                button: true,
                label: stammLabel,
                child: Tooltip(
                  message: 'Open StammVM pause & save overlay',
                  child: MouseRegion(
                    cursor: SystemMouseCursors.click,
                    onEnter: (_) => setState(() => _hoveredPart = 'stamm'),
                    onExit: (_) {
                      if (_hoveredPart == 'stamm') {
                        setState(() => _hoveredPart = null);
                      }
                    },
                    child: GestureDetector(
                      key: const ValueKey('hud_stammvm_menu_btn'),
                      behavior: HitTestBehavior.opaque,
                      onTap: widget.onTap,
                      child: Padding(
                        padding: EdgeInsets.fromLTRB(
                          hasOriginal ? 10 : 12,
                          6,
                          12,
                          6,
                        ),
                        child: Text(
                          stammLabel,
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                            color: _hoveredPart == 'stamm'
                                ? widget.accentColor
                                : const Color(0xFFF5F5F5),
                            letterSpacing: 0.2,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Top-centered confirmation toast banner shown briefly after save/load actions.
class InGameToastBanner extends StatelessWidget {
  final String message;

  const InGameToastBanner({
    super.key,
    required this.message,
  });

  @override
  Widget build(BuildContext context) {
    return Positioned(
      top: 16,
      left: 0,
      right: 0,
      child: Center(
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          decoration: BoxDecoration(
            color: const Color(0xFF1ED760),
            borderRadius: BorderRadius.circular(6),
            border: Border.all(color: const Color(0xFF121212), width: 2.5),
            boxShadow: const [
              BoxShadow(
                color: Color(0xFF121212),
                offset: Offset(3, 3),
                blurRadius: 0,
              ),
            ],
          ),
          child: Text(
            message,
            style: const TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w900,
              color: Color(0xFF121212),
            ),
          ),
        ),
      ),
    );
  }
}

class _OverlayTabButton extends StatelessWidget {
  final String label;
  final bool isSelected;
  final bool compact;
  final VoidCallback onTap;

  const _OverlayTabButton({
    required this.label,
    required this.isSelected,
    this.compact = false,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: isSelected,
      label: label,
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        child: GestureDetector(
          onTap: onTap,
          child: Container(
            padding: EdgeInsets.symmetric(
              horizontal: compact ? 10 : 14,
              vertical: compact ? 5 : 7,
            ),
            decoration: BoxDecoration(
              color: isSelected
                  ? const Color(0xFF121212)
                  : const Color(0xFFFFFDF7),
              borderRadius: BorderRadius.circular(6),
              border: Border.all(color: const Color(0xFF121212), width: 2),
            ),
            child: Text(
              label,
              style: TextStyle(
                fontSize: compact ? 11 : 12,
                fontWeight: FontWeight.w800,
                color: isSelected
                    ? const Color(0xFFFFFDF7)
                    : const Color(0xFF121212),
              ),
            ),
          ),
        ),
      ),
    );
  }
}