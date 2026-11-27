import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../data/services/stammvm_ffi_service.dart';
import '../data/services/window_manager_helper.dart';
import '../models/app_settings.dart';
import '../models/game.dart';
import 'ingame/ingame_canvas_surface.dart';
import 'ingame/ingame_options_tab.dart';
import 'ingame/ingame_pause_overlay.dart';
import 'ingame/ingame_save_load_tabs.dart';
import 'ingame/mobile_gamepad_overlay.dart';

class InGameViewportView extends StatefulWidget {
  final Game game;
  final AppSettings settings;
  final VoidCallback onExitToLibrary;
  final void Function(String field, String value)? onUpdateGameOption;
  final void Function(String field, String value)? onOptionChanged;
  final ValueChanged<AppSettings>? onUpdateGlobalSettings;
  final VoidCallback? onSaveCompleted;

  const InGameViewportView({
    super.key,
    required this.game,
    required this.settings,
    required this.onExitToLibrary,
    this.onUpdateGameOption,
    this.onOptionChanged,
    this.onUpdateGlobalSettings,
    this.onSaveCompleted,
  });

  @override
  State<InGameViewportView> createState() => _InGameViewportViewState();
}

class _InGameViewportViewState extends State<InGameViewportView> {
  static const String _softKbSentinel = ' ';

  final FocusNode _keyboardFocusNode = FocusNode();
  final FocusNode _saveDescFocusNode = FocusNode();
  final TextEditingController _saveDescController = TextEditingController();
  final FocusNode _softKeyboardFocusNode = FocusNode();
  final TextEditingController _softKeyboardController =
      TextEditingController(text: _softKbSentinel);

  late Game _localGame;
  Timer? _frameTimer;
  ui.Image? _currentFrameImage;
  int _frameWidth = 320;
  int _frameHeight = 200;
  bool _decodingFrame = false;
  bool _exiting = false;
  bool _isFullscreen = false;
  bool _isTrackpadMode = false;
  bool _showGamepadOverlay = false;
  bool _userToggledGamepad = false;
  bool _gamepadAutoChecked = false;
  bool _showSoftKeyboard = false;
  bool _resettingSoftKb = false;

  // Overlay menu (F5) state
  bool _showOverlayMenu = false;
  int _menuTab = 0; // 0 = Save Game, 1 = Load Game, 2 = Options
  EngineModalRequest _pendingModalRequest = EngineModalRequest.none;
  List<SaveSlotEntry> _saveSlots = const [];
  int _selectedSaveSlot = 1;
  int? _confirmingOverwriteSlot;
  int _saveRefreshGen = 0;
  bool _userEditedSaveDesc = false;
  bool _canSaveCurrently = true;
  String? _saveBannerMessage;
  bool _saveBannerIsError = false;
  String? _toastMessage;
  Timer? _toastTimer;
  bool _mobileHudExpanded = true;
  Timer? _hudAutoHideTimer;

  static bool get _isMobilePlatform => Platform.isAndroid || Platform.isIOS;

  void _scheduleHudAutoHide() {
    _hudAutoHideTimer?.cancel();
    if (!_isMobilePlatform || _showOverlayMenu || _showSoftKeyboard) return;
    _hudAutoHideTimer = Timer(const Duration(milliseconds: 3500), () {
      if (!mounted || _showOverlayMenu || _showSoftKeyboard) return;
      setState(() => _mobileHudExpanded = false);
    });
  }

  void _revealMobileHud() {
    setState(() => _mobileHudExpanded = true);
    _scheduleHudAutoHide();
  }

  @override
  void initState() {
    super.initState();
    _bootEngineSession();
  }

  void _bootEngineSession() {
    _localGame = widget.game;
    _saveDescController.text = '${widget.game.cleanTitle} Save';
    _isTrackpadMode = widget.game.windowOrTouchMode == 'TRACKPAD';
    _isFullscreen = widget.game.isFieldOverridden('windowOrTouchMode')
        ? widget.game.windowOrTouchMode == 'FULLSCREEN'
        : widget.settings.fullscreen;

    WindowManagerHelper.enterGameMode(
      gameTitle: widget.game.title,
      fullscreen: _isFullscreen,
      iconBitmapPath: widget.game.saveScreenshotPath ??
          widget.game.screenshotPaths.firstOrNull ??
          widget.game.boxArtPath ??
          widget.game.heroImagePath,
    );
    if (_isMobilePlatform) {
      SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
      _scheduleHudAutoHide();
    }

    _softKeyboardFocusNode.addListener(_onSoftKeyboardFocusChanged);
    _resetSoftKeyboardSentinel();

    _refreshSaveSlots();
    _frameTimer = Timer.periodic(
      const Duration(milliseconds: 16),
      (_) => _onFrameTick(),
    );
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _keyboardFocusNode.requestFocus();
      _maybeAutoEnableGamepadOverlay();
    });
  }

  void _onSoftKeyboardFocusChanged() {
    if (!mounted) return;
    if (!_softKeyboardFocusNode.hasFocus && _showSoftKeyboard) {
      setState(() => _showSoftKeyboard = false);
      if (!_showOverlayMenu) {
        _keyboardFocusNode.requestFocus();
      }
    }
  }

  void _resetSoftKeyboardSentinel() {
    _resettingSoftKb = true;
    _softKeyboardController.value = const TextEditingValue(
      text: _softKbSentinel,
      selection: TextSelection.collapsed(offset: 1),
    );
    _resettingSoftKb = false;
  }

  void _maybeAutoEnableGamepadOverlay() {
    if (!mounted || _userToggledGamepad) return;
    final isCompactViewport = MediaQuery.sizeOf(context).width < 900;
    if (!isCompactViewport) return;
    if (StammVMFfiService.instance.prefersGamepad()) {
      _gamepadAutoChecked = true;
      if (!_showGamepadOverlay) {
        setState(() => _showGamepadOverlay = true);
      }
    }
  }

  void _toggleGamepadOverlay() {
    setState(() {
      _userToggledGamepad = true;
      _showGamepadOverlay = !_showGamepadOverlay;
    });
  }

  void _toggleSoftKeyboard() {
    if (_showSoftKeyboard) {
      setState(() => _showSoftKeyboard = false);
      _softKeyboardFocusNode.unfocus();
      SystemChannels.textInput.invokeMethod<void>('TextInput.hide');
      if (!_showOverlayMenu) {
        _keyboardFocusNode.requestFocus();
      }
      return;
    }
    _resetSoftKeyboardSentinel();
    setState(() => _showSoftKeyboard = true);
    _softKeyboardFocusNode.requestFocus();
    SystemChannels.textInput.invokeMethod<void>('TextInput.show');
  }

  void _emitSoftKeyPulse({
    required int keycode,
    required int ascii,
    int modifiers = 0,
  }) {
    final ffi = StammVMFfiService.instance;
    ffi.pushKey(
      down: true,
      keycode: keycode,
      ascii: ascii,
      modifiers: modifiers,
    );
    Future<void>.delayed(const Duration(milliseconds: 30), () {
      ffi.pushKey(
        down: false,
        keycode: keycode,
        ascii: ascii,
        modifiers: modifiers,
      );
    });
  }

  void _handleSoftKeyboardChanged(String value) {
    if (_resettingSoftKb) return;
    if (value.isEmpty) {
      // Sentinel space was deleted -> Backspace
      _emitSoftKeyPulse(keycode: 8, ascii: 8);
    } else if (value.length > 1) {
      final added = value.startsWith(_softKbSentinel)
          ? value.substring(_softKbSentinel.length)
          : value;
      for (final codeUnit in added.codeUnits) {
        if (codeUnit == 10 || codeUnit == 13) {
          _emitSoftKeyPulse(keycode: 13, ascii: 13);
        } else {
          final isUpper = codeUnit >= 65 && codeUnit <= 90;
          final keycode = isUpper ? codeUnit + 32 : codeUnit;
          final mods = isUpper ? FfiKeymapperTranslator.modShift : 0;
          _emitSoftKeyPulse(
            keycode: keycode,
            ascii: codeUnit,
            modifiers: mods,
          );
        }
      }
    }
    _resetSoftKeyboardSentinel();
  }

  void _handleSoftKeyboardSubmitted(String _) {
    _emitSoftKeyPulse(keycode: 13, ascii: 13);
    _resetSoftKeyboardSentinel();
    if (mounted && _showSoftKeyboard) {
      _softKeyboardFocusNode.requestFocus();
    }
  }

  @override
  void didUpdateWidget(covariant InGameViewportView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.game != widget.game) {
      _localGame = widget.game;
    }
    final nextMode = widget.game.windowOrTouchMode;
    if (oldWidget.game.windowOrTouchMode != nextMode) {
      if (nextMode == 'TRACKPAD' || nextMode == 'DIRECT') {
        _isTrackpadMode = nextMode == 'TRACKPAD';
      } else if (nextMode == 'FULLSCREEN' || nextMode == 'WINDOWED') {
        final nextFs = nextMode == 'FULLSCREEN';
        if (nextFs != _isFullscreen) {
          _isFullscreen = nextFs;
          WindowManagerHelper.setFullscreen(_isFullscreen);
        }
      }
    }
  }

  @override
  void dispose() {
    _frameTimer?.cancel();
    _toastTimer?.cancel();
    _hudAutoHideTimer?.cancel();
    _currentFrameImage?.dispose();
    _saveDescController.dispose();
    _saveDescFocusNode.dispose();
    _softKeyboardFocusNode.removeListener(_onSoftKeyboardFocusChanged);
    _softKeyboardController.dispose();
    _softKeyboardFocusNode.dispose();
    _keyboardFocusNode.dispose();
    WindowManagerHelper.restoreLauncherMode();
    super.dispose();
  }

  void _applyLiveGameOption(String field, String value) {
    setState(() {
      if (field.startsWith('extra:')) {
        final configKey = field.substring('extra:'.length);
        final boolVal = value.toLowerCase() == 'true' || value == '1';
        _localGame = _localGame.updateExtraGuiOption(configKey, boolVal);
        return;
      }
      final overrides = {..._localGame.overriddenFields, field};
      _localGame = switch (field) {
        'videoFilter' =>
          _localGame.copyWith(videoFilter: value, overriddenFields: overrides),
        'soundHardware' => _localGame.copyWith(
            soundHardware: value,
            overriddenFields: overrides,
          ),
        'dialogueMode' =>
          _localGame.copyWith(dialogueMode: value, overriddenFields: overrides),
        'windowOrTouchMode' => _localGame.copyWith(
            windowOrTouchMode: value,
            overriddenFields: overrides,
          ),
        _ => _localGame,
      };
    });
    widget.onUpdateGameOption?.call(field, value);
    widget.onOptionChanged?.call(field, value);
  }

  void _toggleFullscreen([bool? target, bool fromOptionsStamp = false]) {
    final next = target ?? !_isFullscreen;
    setState(() => _isFullscreen = next);
    WindowManagerHelper.setFullscreen(_isFullscreen);
    if (fromOptionsStamp && !_isTrackpadMode) {
      _applyLiveGameOption(
        'windowOrTouchMode',
        _isFullscreen ? 'FULLSCREEN' : 'WINDOWED',
      );
    }
  }

  void _selectPointerMode(String val) {
    setState(() => _isTrackpadMode = val == 'TRACKPAD');
    _applyLiveGameOption('windowOrTouchMode', val);
  }

  void _toggleLiveMute() {
    widget.onUpdateGlobalSettings?.call(
      widget.settings.copyWith(mute: !widget.settings.mute),
    );
  }

  void _updateLiveVolume({int? musicVolume, int? sfxVolume}) {
    widget.onUpdateGlobalSettings?.call(
      widget.settings.copyWith(
        musicVolume: musicVolume,
        sfxVolume: sfxVolume,
      ),
    );
  }

  void _showToast(String message) {
    _toastTimer?.cancel();
    if (!mounted) return;
    setState(() => _toastMessage = message);
    _toastTimer = Timer(const Duration(seconds: 3), () {
      if (mounted) setState(() => _toastMessage = null);
    });
  }

  void _refreshSaveSlots() {
    final slots = StammVMFfiService.instance.listSavesForGame(widget.game);
    for (final s in slots) {
      final thumb = s.screenshotPath;
      if (thumb != null && thumb.isNotEmpty) {
        FileImage(File(thumb)).evict();
      }
    }
    if (!mounted) return;
    setState(() {
      _saveRefreshGen++;
      _saveSlots = slots;
    });
  }

  void _exitSessionCleanly() {
    if (_exiting) return;
    _exiting = true;
    widget.onSaveCompleted?.call();
    WindowManagerHelper.restoreLauncherMode();
    widget.onExitToLibrary();
  }

  void _onFrameTick() {
    if (!mounted || _exiting) return;

    final ffi = StammVMFfiService.instance;
    if (!ffi.isSessionRunning) {
      _exitSessionCleanly();
      return;
    }

    // Check if C++ engine requested an in-game modal dialog (F5 MainMenuDialog / SaveLoadChooser)
    final modalReq = ffi.pollModalRequest();
    if (modalReq != EngineModalRequest.none && !_showOverlayMenu) {
      _refreshSaveSlots();
      final canSave = ffi.canSaveGameState();
      setState(() {
        _pendingModalRequest = modalReq;
        _canSaveCurrently = canSave;
        _confirmingOverwriteSlot = null;
        _saveBannerMessage = null;
        _saveBannerIsError = false;
        _showOverlayMenu = true;
        _menuTab = modalReq == EngineModalRequest.loadGame ? 1 : 0;
      });
    }

    if (_decodingFrame) return;
    final frame = ffi.pollFrame();
    if (frame == null) return;

    _decodingFrame = true;
    _frameWidth = frame.width;
    _frameHeight = frame.height;
    if (!_gamepadAutoChecked && !_userToggledGamepad) {
      _gamepadAutoChecked = true;
      _maybeAutoEnableGamepadOverlay();
    }

    ui.decodeImageFromPixels(
      frame.rgbaBytes,
      frame.width,
      frame.height,
      ui.PixelFormat.rgba8888,
      (ui.Image img) {
        _decodingFrame = false;
        if (!mounted) {
          img.dispose();
          return;
        }
        final oldImg = _currentFrameImage;
        setState(() => _currentFrameImage = img);
        oldImg?.dispose();
      },
    );
  }

  void _openOverlayMenu([int initialTab = 0]) {
    if (_showSoftKeyboard) {
      _softKeyboardFocusNode.unfocus();
      SystemChannels.textInput.invokeMethod<void>('TextInput.hide');
    }
    _refreshSaveSlots();
    final canSave = StammVMFfiService.instance.canSaveGameState();
    StammVMFfiService.instance.setSessionPaused(true);
    setState(() {
      _showSoftKeyboard = false;
      _menuTab = initialTab;
      _canSaveCurrently = canSave;
      _confirmingOverwriteSlot = null;
      _saveBannerMessage = null;
      _saveBannerIsError = false;
      _showOverlayMenu = true;
    });
  }

  void _closeOverlayMenu() {
    if (_pendingModalRequest != EngineModalRequest.none) {
      StammVMFfiService.instance.resolveModalRequest(selectedSlot: -1);
      _pendingModalRequest = EngineModalRequest.none;
    }
    StammVMFfiService.instance.setSessionPaused(false);
    setState(() {
      _showOverlayMenu = false;
      _confirmingOverwriteSlot = null;
      _saveBannerMessage = null;
      _saveBannerIsError = false;
    });
    _keyboardFocusNode.requestFocus();
  }

  void _handleTapSaveSlotCard(int slotNum, SaveSlotEntry? existing) {
    setState(() {
      _selectedSaveSlot = slotNum;
      _confirmingOverwriteSlot = null;
      if (!_userEditedSaveDesc || _saveDescController.text.trim().isEmpty) {
        _saveDescController.text =
            (existing != null && existing.description.isNotEmpty)
                ? existing.description
                : '${widget.game.cleanTitle} — Slot $slotNum';
      }
    });
    _saveDescFocusNode.requestFocus();
  }

  void _handleRequestSaveToSlot(int slot) {
    final existing = _saveSlots.where((s) => s.slot == slot).firstOrNull;
    if (existing == null || _confirmingOverwriteSlot == slot) {
      setState(() => _confirmingOverwriteSlot = null);
      _performSaveToSlot(slot);
      return;
    }
    setState(() => _confirmingOverwriteSlot = slot);
  }

  Future<void> _performSaveToSlot(int slot) async {
    final trimmed = _saveDescController.text.trim();
    final desc = trimmed.isEmpty ? 'Slot $slot' : trimmed;

    setState(() {
      _selectedSaveSlot = slot;
      _confirmingOverwriteSlot = null;
      _userEditedSaveDesc = false;
    });

    final ffi = StammVMFfiService.instance;
    if (_pendingModalRequest == EngineModalRequest.saveGame) {
      ffi.resolveModalRequest(selectedSlot: slot, saveDescription: desc);
      _pendingModalRequest = EngineModalRequest.none;
      ffi.setSessionPaused(false);
      setState(() => _showOverlayMenu = false);
      await Future<void>.delayed(const Duration(milliseconds: 350));
      if (!mounted) return;
      _refreshSaveSlots();
      widget.onSaveCompleted?.call();
      _showToast('✓ Saved to Slot $slot — $desc');
      _keyboardFocusNode.requestFocus();
      return;
    }

    if (_pendingModalRequest != EngineModalRequest.none) {
      ffi.resolveModalRequest(selectedSlot: -1);
      _pendingModalRequest = EngineModalRequest.none;
    }

    final ok = await ffi.saveGameState(slot, desc);
    if (!mounted) return;

    _refreshSaveSlots();
    if (!ok || !_saveSlots.any((s) => s.slot == slot)) {
      setState(() {
        _canSaveCurrently = false;
        _saveBannerIsError = true;
        _saveBannerMessage =
            'Saving is not available during this scene or demo';
      });
      _keyboardFocusNode.requestFocus();
      return;
    }

    widget.onSaveCompleted?.call();
    setState(() {
      _canSaveCurrently = true;
      _saveBannerIsError = false;
      _saveBannerMessage = '✓ Saved to Slot $slot — $desc';
    });
    _keyboardFocusNode.requestFocus();

    // Follow-up refresh for engines that write the thumbnail slightly after the state file
    Future<void>.delayed(const Duration(milliseconds: 350), () {
      if (!mounted) return;
      _refreshSaveSlots();
      widget.onSaveCompleted?.call();
    });
  }

  void _performLoadFromSlot(int slot) {
    final ffi = StammVMFfiService.instance;
    if (_pendingModalRequest == EngineModalRequest.loadGame) {
      ffi.resolveModalRequest(selectedSlot: slot);
      _pendingModalRequest = EngineModalRequest.none;
      ffi.setSessionPaused(false);
    } else {
      if (_pendingModalRequest != EngineModalRequest.none) {
        ffi.resolveModalRequest(selectedSlot: -1);
        _pendingModalRequest = EngineModalRequest.none;
      }
      if (ffi.canLoadState()) {
        ffi.loadState(slot);
        ffi.setSessionPaused(false);
      } else {
        ffi.startSession(
          game: widget.game,
          globalSettings: widget.settings,
          initialSaveSlot: slot,
        );
      }
    }

    setState(() {
      _showOverlayMenu = false;
      _saveBannerMessage = null;
    });
    final isAuto =
        slot == 0 || _saveSlots.any((s) => s.slot == slot && s.isAutosave);
    _showToast(isAuto ? 'Loaded Auto Save' : 'Loaded Slot $slot');
    _keyboardFocusNode.requestFocus();
  }

  Future<void> _performAutoSave() async {
    if (!_canSaveCurrently) {
      setState(() {
        _saveBannerMessage =
            'Cannot autosave right now (scene busy or intro playing).';
        _saveBannerIsError = true;
      });
      return;
    }
    final ok = await StammVMFfiService.instance.autoSaveGameState();
    if (!mounted) return;
    _refreshSaveSlots();
    widget.onSaveCompleted?.call();
    setState(() {
      _saveBannerMessage = ok
          ? '✓ Auto Save updated successfully!'
          : 'Failed to update Auto Save.';
      _saveBannerIsError = !ok;
    });
    _keyboardFocusNode.requestFocus();
  }

  Future<void> _triggerAutoSaveAndExit() async {
    if (_exiting) return;
    _exiting = true;
    final ffi = StammVMFfiService.instance;
    if (_pendingModalRequest != EngineModalRequest.none) {
      ffi.resolveModalRequest(selectedSlot: -1);
      _pendingModalRequest = EngineModalRequest.none;
    }
    WindowManagerHelper.restoreLauncherMode();
    widget.onExitToLibrary();
  }

  KeyEventResult _handleKeyEvent(FocusNode node, KeyEvent event) {
    if (_showOverlayMenu) {
      if (event is KeyDownEvent &&
          (event.logicalKey == LogicalKeyboardKey.escape ||
              event.logicalKey == LogicalKeyboardKey.f5)) {
        _closeOverlayMenu();
        return KeyEventResult.handled;
      }
      return KeyEventResult.ignored;
    }

    final isDown = event is KeyDownEvent || event is KeyRepeatEvent;
    final isUp = event is KeyUpEvent;
    if (!isDown && !isUp) return KeyEventResult.ignored;

    final kb = HardwareKeyboard.instance;
    final isCtrl = kb.isControlPressed;
    final isAlt = kb.isAltPressed;
    final isMeta = kb.isMetaPressed;

    // Match upstream ScummVM hotkey behavior across all engines:
    // - Ctrl+F5 always opens StammVM's Global Main Menu overlay.
    // - Bare F5 forwards KEYCODE_F5 / ASCII_F5 (319) directly to the engine whenever
    //   the game's original menu is bound to F5 (e.g. SCUMM with original_gui=true,
    //   Sky, Queen, Gob, Lure, SCI with originalsaveload=true, Mohawk, Sword1/2).
    // - Bare F5 opens StammVM's overlay when the game has no F5 original menu
    //   (or when original_gui / originalsaveload is disabled).
    // - Alt+F5 forwards to the engine (e.g. Maniac Mansion NES original save/load screen).
    if (event.logicalKey == LogicalKeyboardKey.f5) {
      if (isCtrl && !isAlt) {
        if (isDown) _openOverlayMenu(0);
        return KeyEventResult.handled;
      }
      final origShortcut = _localGame.originalMenuShortcut;
      final engineHandlesBareF5 =
          origShortcut != null && origShortcut.label == 'F5';
      if (!isCtrl && !isAlt && !isMeta && !engineHandlesBareF5) {
        if (isDown) _openOverlayMenu(0);
        return KeyEventResult.handled;
      }
    }

    if (isDown &&
        (event.logicalKey == LogicalKeyboardKey.f11 ||
            (event.logicalKey == LogicalKeyboardKey.enter && isAlt))) {
      _toggleFullscreen();
      return KeyEventResult.handled;
    }

    final translated =
        FfiKeymapperTranslator.translateKeyEvent(event, keyboard: kb);
    if (translated == null) return KeyEventResult.ignored;

    StammVMFfiService.instance.sendKeyEvent(
      down: translated.down,
      keycode: translated.keycode,
      ascii: translated.ascii,
      modifiers: translated.modifiers,
    );
    return KeyEventResult.handled;
  }

  Future<void> _openOriginalGameMenu() async {
    final shortcut = _localGame.originalMenuShortcut;
    if (shortcut == null) return;
    final wasOverlayOpen = _showOverlayMenu;
    if (wasOverlayOpen) {
      _closeOverlayMenu();
      await Future<void>.delayed(const Duration(milliseconds: 80));
      if (!mounted) return;
    }
    final ffi = StammVMFfiService.instance;
    ffi.sendKeyEvent(
      down: true,
      keycode: shortcut.keycode,
      ascii: shortcut.ascii,
    );
    await Future<void>.delayed(const Duration(milliseconds: 60));
    if (!mounted) return;
    ffi.sendKeyEvent(
      down: false,
      keycode: shortcut.keycode,
      ascii: shortcut.ascii,
    );
    _keyboardFocusNode.requestFocus();
  }

  @override
  Widget build(BuildContext context) {
    final ffi = StammVMFfiService.instance;
    final boxColor = widget.game.boxColor;
    final origShortcut = _localGame.originalMenuShortcut;
    final showMobileControls =
        MediaQuery.sizeOf(context).width < 900 || _isMobilePlatform;

    return Focus(
      focusNode: _keyboardFocusNode,
      autofocus: true,
      onKeyEvent: _handleKeyEvent,
      child: Material(
        color: const Color(0xFF000000),
        child: Stack(
          fit: StackFit.expand,
          children: [
            // Hidden off-screen TextField to invoke the native OS soft keyboard
            Positioned(
              left: -1000,
              top: -1000,
              width: 1,
              height: 1,
              child: ExcludeSemantics(
                child: TextField(
                  key: const ValueKey('hidden_soft_keyboard_field'),
                  focusNode: _softKeyboardFocusNode,
                  controller: _softKeyboardController,
                  autocorrect: false,
                  enableSuggestions: false,
                  textInputAction: TextInputAction.send,
                  onChanged: _handleSoftKeyboardChanged,
                  onSubmitted: _handleSoftKeyboardSubmitted,
                ),
              ),
            ),
            InGameCanvasSurface(
              frameImage: _currentFrameImage,
              frameWidth: _frameWidth,
              frameHeight: _frameHeight,
              videoFilter: _localGame.videoFilter,
              isOverlayOpen: _showOverlayMenu,
              isTrackpadMode: _isTrackpadMode,
              gameCleanTitle: widget.game.cleanTitle,
              accentColor: boxColor,
              onRequestKeyboardFocus: _keyboardFocusNode.requestFocus,
              onMouseMove: ffi.sendMouseMove,
              onMouseButton: ({
                required bool down,
                required int x,
                required int y,
                required int button,
              }) =>
                  ffi.sendMouseButton(down: down, x: x, y: y, button: button),
              onMouseWheel: ffi.sendMouseWheel,
            ),
            if (_currentFrameImage == null)
              IgnorePointer(
                child: Container(
                  color: const Color(0xFF0A0A0A),
                  child: Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          width: 6,
                          height: 6,
                          decoration: BoxDecoration(
                            color: boxColor.withValues(alpha: 0.7),
                            shape: BoxShape.circle,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'Starting ${widget.game.cleanTitle}…',
                          style: const TextStyle(
                            fontSize: 11,
                            color: Color(0xFF78746E),
                            fontFamily: 'monospace',
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            if (!_showOverlayMenu && _showGamepadOverlay)
              MobileGamepadOverlay(
                accentColor: boxColor,
                onGamepadButton: ffi.pushGamepadButton,
                onGamepadAxis: ffi.pushGamepadAxis,
                onKeyFallback: ({
                  required bool down,
                  required int keycode,
                  int ascii = 0,
                }) =>
                    ffi.pushKey(down: down, keycode: keycode, ascii: ascii),
              ),
            if (!_showOverlayMenu)
              if (_isMobilePlatform && !_mobileHudExpanded)
                Positioned(
                  top: 8,
                  right: 8,
                  child: SafeArea(
                    child: Semantics(
                      button: true,
                      label: 'Show game controls',
                      child: GestureDetector(
                        key: const ValueKey('hud_reveal_handle_btn'),
                        behavior: HitTestBehavior.opaque,
                        onTap: _revealMobileHud,
                        child: Container(
                          width: 30,
                          height: 30,
                          decoration: BoxDecoration(
                            color: const Color(0x52121212),
                            borderRadius: BorderRadius.circular(15),
                            border: Border.all(
                              color: const Color(0x40FFFFFF),
                              width: 1,
                            ),
                          ),
                          child: const Icon(
                            Icons.tune_rounded,
                            size: 15,
                            color: Color(0xB3FAF8F4),
                          ),
                        ),
                      ),
                    ),
                  ),
                )
              else
                InGameMenuPill(
                  accentColor: boxColor,
                  usesOriginalMenu: _localGame.usesOriginalMenu,
                  originalMenuKeyLabel: origShortcut?.label,
                  onOpenOriginalMenu:
                      origShortcut != null ? _openOriginalGameMenu : null,
                  showMobileControls: showMobileControls,
                  isTrackpadActive: _isTrackpadMode,
                  onToggleTrackpad: () {
                    final next = _isTrackpadMode ? 'DIRECT' : 'TRACKPAD';
                    _selectPointerMode(next);
                    _showToast(
                      next == 'TRACKPAD'
                          ? 'Trackpad mode ON — drag anywhere for fine cursor control'
                          : 'Direct touch mode ON',
                    );
                    _scheduleHudAutoHide();
                  },
                  isGamepadVisible: _showGamepadOverlay,
                  onToggleGamepad: () {
                    _toggleGamepadOverlay();
                    _scheduleHudAutoHide();
                  },
                  isKeyboardVisible: _showSoftKeyboard,
                  onToggleKeyboard: () {
                    _toggleSoftKeyboard();
                    _scheduleHudAutoHide();
                  },
                  onTap: () => _openOverlayMenu(0),
                ),
            if (_toastMessage != null)
              InGameToastBanner(message: _toastMessage!),
            AnimatedSwitcher(
              duration: const Duration(milliseconds: 180),
              child: _showOverlayMenu
                  ? InGamePauseOverlay(
                      gameCleanTitle: widget.game.cleanTitle,
                      boxColor: boxColor,
                      selectedTab: _menuTab,
                      saveSlotCount: _saveSlots.length,
                      saveBannerMessage: _saveBannerMessage,
                      saveBannerIsError: _saveBannerIsError,
                      originalMenuKeyLabel: origShortcut?.label,
                      onOpenOriginalMenu:
                          origShortcut != null ? _openOriginalGameMenu : null,
                      onSelectTab: (tab) => setState(() {
                        _menuTab = tab;
                        _confirmingOverwriteSlot = null;
                      }),
                      onResume: _closeOverlayMenu,
                      onQuitToLibrary: _triggerAutoSaveAndExit,
                      saveTab: InGameSaveTab(
                        game: widget.game,
                        saveSlots: _saveSlots,
                        selectedSaveSlot: _selectedSaveSlot,
                        saveRefreshGen: _saveRefreshGen,
                        canSaveCurrently: _canSaveCurrently,
                        hasSaveBanner: _saveBannerMessage != null,
                        saveDescController: _saveDescController,
                        saveDescFocusNode: _saveDescFocusNode,
                        confirmingOverwriteSlot: _confirmingOverwriteSlot,
                        onCancelOverwrite: () =>
                            setState(() => _confirmingOverwriteSlot = null),
                        onSaveDescEdited: () {
                          _userEditedSaveDesc = true;
                          if (_confirmingOverwriteSlot != null) {
                            setState(() => _confirmingOverwriteSlot = null);
                          }
                        },
                        onSaveToSlot: _handleRequestSaveToSlot,
                        onTapSaveSlotCard: _handleTapSaveSlotCard,
                        onSaveAutoNow: _performAutoSave,
                      ),
                      loadTab: InGameLoadTab(
                        game: widget.game,
                        saveSlots: _saveSlots,
                        saveRefreshGen: _saveRefreshGen,
                        onLoadFromSlot: _performLoadFromSlot,
                      ),
                      optionsTab: InGameOptionsTab(
                        game: _localGame,
                        settings: widget.settings,
                        effectiveVideoFilter: _localGame.videoFilter,
                        isFullscreen: _isFullscreen,
                        isTrackpadMode: _isTrackpadMode,
                        onSelectGameOption: _applyLiveGameOption,
                        onSelectFullscreen: (fs) => _toggleFullscreen(fs, true),
                        onSelectPointerMode: _selectPointerMode,
                        onToggleMute: _toggleLiveMute,
                        onMusicVolumeChanged: (v) =>
                            _updateLiveVolume(musicVolume: v),
                        onSfxVolumeChanged: (v) =>
                            _updateLiveVolume(sfxVolume: v),
                      ),
                    )
                  : const SizedBox.shrink(),
            ),
          ],
        ),
      ),
    );
  }
}
