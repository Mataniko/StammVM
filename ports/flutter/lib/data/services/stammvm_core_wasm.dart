// @dart=3.3
import 'dart:async';
import 'dart:js_interop';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../models/app_settings.dart';
import '../../models/game.dart';
import '../../views/ingame/ingame_canvas_surface.dart';
import '../../views/ingame/ingame_options_tab.dart';
import '../../views/ingame/ingame_pause_overlay.dart';
import 'ffi/ffi_keymapper_translator.dart';
import 'ffi/save_slot_models.dart';

export 'ffi/ffi_keymapper_translator.dart'
    show FfiKeymapperTranslator, ScummVmKeyInput;
export 'ffi/save_slot_models.dart' show SaveSlotEntry, EngineModalRequest;

// ============================================================================
// JS Interop Bindings for window.StammVMWasm (ports/flutter/web/stammvm_wasm_bridge.js)
// ============================================================================

@JS('StammVMWasm')
external _StammVMWasmJS? get _stammvmWasm;

extension type _StammVMWasmJS(JSObject _) implements JSObject {
  external JSPromise<JSBoolean> ensureLoaded([JSString? wasmScriptUrl]);
  external JSBoolean isReady();
  external JSString? getLastError();
  external JSPromise<JSBoolean> syncSaves();

  external JSBoolean init([
    JSString? configPath,
    JSString? savePath,
    JSString? extraPath,
  ]);
  external void shutdown();
  external JSString getVersion();

  external JSNumber sessionCreate(
    JSString gameId,
    JSString engineId,
    JSString gamePath,
    JSString platform,
    JSString extra,
    JSString configPath,
    JSBoolean loadInitialSaveSlot,
    JSNumber initialSaveSlot,
  );

  external JSBoolean sessionApplySettings(
    JSNumber sessionPtr,
    JSNumber masterVolume,
    JSNumber musicVolume,
    JSNumber sfxVolume,
    JSNumber speechVolume,
    JSBoolean muteAll,
    JSBoolean subtitles,
    JSBoolean speechMute,
    JSNumber talkspeed,
    JSBoolean aspectRatioCorrection,
    JSBoolean fullscreen,
    JSBoolean filtering,
    JSNumber stretchMode,
    JSString musicDriver,
  );

  external JSBoolean sessionStart(JSNumber sessionPtr);
  external void sessionSetPaused(JSNumber sessionPtr, JSBoolean paused);
  external JSBoolean sessionIsPaused(JSNumber sessionPtr);
  external JSBoolean sessionIsRunning(JSNumber sessionPtr);
  external _WasmFrameJS? sessionPollFrame(JSNumber sessionPtr);

  external void sessionPushInput(
    JSNumber sessionPtr,
    JSNumber type,
    JSNumber x,
    JSNumber y,
    JSNumber button,
    JSNumber keycode,
    JSNumber ascii,
    JSNumber modifiers,
  );

  external JSBoolean sessionCanSave(JSNumber sessionPtr);
  external JSBoolean sessionCanLoad(JSNumber sessionPtr);
  external void sessionSaveState(
    JSNumber sessionPtr,
    JSNumber slot,
    JSString description,
  );
  external void sessionLoadState(JSNumber sessionPtr, JSNumber slot);
  external JSNumber sessionPollModalRequest(JSNumber sessionPtr);
  external void sessionResolveModalRequest(
    JSNumber sessionPtr,
    JSNumber selectedSlot,
    JSString saveDescription,
  );

  external JSArray<_WasmSaveSlotJS> listSaves(
    JSString configPath,
    JSString gameId,
    JSString engineId,
    JSString gamePath,
  );

  external void sessionStop(JSNumber sessionPtr);
  external void sessionDestroy(JSNumber sessionPtr);
}

extension type _WasmFrameJS(JSObject _) implements JSObject {
  external JSNumber get width;
  external JSNumber get height;
  external JSUint8Array get pixels;
}

extension type _WasmSaveSlotJS(JSObject _) implements JSObject {
  external JSNumber get slot;
  external JSString get description;
  external JSString get thumbnailPath;
}

// ============================================================================
// Flutter Web Service Driving window.StammVMWasm
// ============================================================================

/// WebAssembly engine facade mirroring [StammVMFfiService] over `dart:js_interop`.
class StammVMWasmService {
  StammVMWasmService._();
  static final StammVMWasmService instance = StammVMWasmService._();

  static const int _eventMouseMove = 1;
  static const int _eventMouseDown = 2;
  static const int _eventMouseUp = 3;
  static const int _eventKeyDown = 4;
  static const int _eventKeyUp = 5;
  static const int _eventMouseWheel = 6;

  bool _initialized = false;
  int _activeSessionPtr = 0;

  bool get isAvailable => _stammvmWasm != null;
  bool get isReady => _stammvmWasm?.isReady().toDart ?? false;
  bool get hasActiveSession => _activeSessionPtr != 0;
  String? get lastError => _stammvmWasm?.getLastError()?.toDart;

  Future<bool> ensureLoaded({
    String? wasmScriptUrl,
    String? configPath,
    String? savePath,
    String? extraPath,
  }) async {
    final bridge = _stammvmWasm;
    if (bridge == null) return false;

    final loaded = (await bridge
            .ensureLoaded(wasmScriptUrl?.toJS)
            .toDart)
        .toDart;
    if (!loaded) return false;

    if (!_initialized) {
      _initialized = bridge
          .init(
            (configPath ?? '/saves/stammvm.ini').toJS,
            (savePath ?? '/saves').toJS,
            (extraPath ?? '/game').toJS,
          )
          .toDart;
    }
    return _initialized;
  }

  Future<bool> startSession({
    required Game game,
    required AppSettings globalSettings,
    int? initialSaveSlot,
    String? customConfigPath,
  }) async {
    final ok = await ensureLoaded(
      configPath: customConfigPath,
      extraPath: game.path.isNotEmpty ? game.path : '/game',
    );
    final bridge = _stammvmWasm;
    if (!ok || bridge == null) return false;

    stopSession();

    final ptr = bridge
        .sessionCreate(
          game.id.toJS,
          game.engineId.toJS,
          (game.path.isNotEmpty ? game.path : '/game').toJS,
          game.platform.toJS,
          game.extra.toJS,
          (customConfigPath ?? '/saves/stammvm.ini').toJS,
          (initialSaveSlot != null && initialSaveSlot >= 0).toJS,
          (initialSaveSlot ?? -1).toJS,
        )
        .toDartInt;

    if (ptr == 0) return false;
    _activeSessionPtr = ptr;

    applySettingsToActiveSession(game: game, globalSettings: globalSettings);

    final started = bridge.sessionStart(_activeSessionPtr.toJS).toDart;
    if (!started) {
      bridge.sessionDestroy(_activeSessionPtr.toJS);
      _activeSessionPtr = 0;
      return false;
    }
    return true;
  }

  void applySettingsToActiveSession({
    required Game game,
    required AppSettings globalSettings,
  }) {
    final bridge = _stammvmWasm;
    if (!hasActiveSession || bridge == null) return;

    final stretchMode = switch (game.videoFilter) {
      '4:3 CRT' => 1,
      'STRETCH' => 2,
      _ => 0,
    };
    final filtering = game.videoFilter == '4:3 CRT';
    final aspectCorrection = game.videoFilter != 'STRETCH';
    final subtitles = game.dialogueMode != 'VOICE';
    final speechMute = game.dialogueMode == 'SUBS' || game.hasNoSpeech;
    final musicDriver = switch (game.soundHardware) {
      'MT-32' => 'mt32',
      'ADLIB' => 'adlib',
      'GM' => 'gm',
      _ => 'auto',
    };

    bridge.sessionApplySettings(
      _activeSessionPtr.toJS,
      globalSettings.musicVolume.toJS,
      globalSettings.musicVolume.toJS,
      globalSettings.sfxVolume.toJS,
      globalSettings.sfxVolume.toJS,
      globalSettings.mute.toJS,
      subtitles.toJS,
      speechMute.toJS,
      60.toJS,
      aspectCorrection.toJS,
      globalSettings.fullscreen.toJS,
      filtering.toJS,
      stretchMode.toJS,
      musicDriver.toJS,
    );
  }

  ({Uint8List rgbaBytes, int width, int height})? pollFrame() {
    final bridge = _stammvmWasm;
    if (!hasActiveSession || bridge == null) return null;

    final frame = bridge.sessionPollFrame(_activeSessionPtr.toJS);
    if (frame == null) return null;

    return (
      rgbaBytes: frame.pixels.toDart,
      width: frame.width.toDartInt,
      height: frame.height.toDartInt,
    );
  }

  bool get isSessionRunning =>
      hasActiveSession &&
      (_stammvmWasm?.sessionIsRunning(_activeSessionPtr.toJS).toDart ?? false);

  bool get isSessionPaused =>
      hasActiveSession &&
      (_stammvmWasm?.sessionIsPaused(_activeSessionPtr.toJS).toDart ?? false);

  void setSessionPaused(bool paused) {
    if (!hasActiveSession) return;
    _stammvmWasm?.sessionSetPaused(_activeSessionPtr.toJS, paused.toJS);
  }

  void sendMouseMove(int x, int y) => _pushInput(
        type: _eventMouseMove,
        x: x,
        y: y,
      );

  void sendMouseButton({
    required bool down,
    required int x,
    required int y,
    int button = 1,
  }) =>
      _pushInput(
        type: down ? _eventMouseDown : _eventMouseUp,
        x: x,
        y: y,
        button: button,
      );

  void sendMouseWheel(int delta) => _pushInput(
        type: _eventMouseWheel,
        button: delta,
      );

  void sendKeyEvent({
    required bool down,
    required int keycode,
    int ascii = 0,
    int modifiers = 0,
  }) =>
      _pushInput(
        type: down ? _eventKeyDown : _eventKeyUp,
        keycode: keycode,
        ascii: ascii,
        modifiers: modifiers,
      );

  void _pushInput({
    required int type,
    int x = 0,
    int y = 0,
    int button = 0,
    int keycode = 0,
    int ascii = 0,
    int modifiers = 0,
  }) {
    if (!hasActiveSession) return;
    _stammvmWasm?.sessionPushInput(
      _activeSessionPtr.toJS,
      type.toJS,
      x.toJS,
      y.toJS,
      button.toJS,
      keycode.toJS,
      ascii.toJS,
      modifiers.toJS,
    );
  }

  bool canSaveState() =>
      hasActiveSession &&
      (_stammvmWasm?.sessionCanSave(_activeSessionPtr.toJS).toDart ?? false);

  bool canLoadState() =>
      hasActiveSession &&
      (_stammvmWasm?.sessionCanLoad(_activeSessionPtr.toJS).toDart ?? false);

  Future<bool> saveGameState(int slot, String description) async {
    final bridge = _stammvmWasm;
    if (!hasActiveSession || bridge == null || !canSaveState()) return false;
    final wasPaused = isSessionPaused;
    bridge.sessionSaveState(
      _activeSessionPtr.toJS,
      slot.toJS,
      description.toJS,
    );
    if (wasPaused) setSessionPaused(false);
    await Future<void>.delayed(const Duration(milliseconds: 350));
    if (wasPaused && hasActiveSession) setSessionPaused(true);
    await bridge.syncSaves().toDart;
    return true;
  }

  Future<bool> autoSaveGameState({String description = 'Autosave'}) async {
    return saveGameState(0, description);
  }

  void loadState(int slot) {
    if (!hasActiveSession) return;
    _stammvmWasm?.sessionLoadState(_activeSessionPtr.toJS, slot.toJS);
  }

  List<SaveSlotEntry> listSavesForGame(Game game, {String? customConfigPath}) {
    final bridge = _stammvmWasm;
    if (bridge == null || !isReady) return const [];
    final raw = bridge
        .listSaves(
          (customConfigPath ?? '/saves/stammvm.ini').toJS,
          game.id.toJS,
          game.engineId.toJS,
          (game.path.isNotEmpty ? game.path : '/game').toJS,
        )
        .toDart;
    return [
      for (final item in raw)
        SaveSlotEntry(
          slot: item.slot.toDartInt,
          description: item.description.toDart,
          thumbnailPath: item.thumbnailPath.toDart.isEmpty
              ? null
              : item.thumbnailPath.toDart,
        ),
    ];
  }

  EngineModalRequest pollModalRequest() {
    if (!hasActiveSession) return EngineModalRequest.none;
    final code =
        _stammvmWasm?.sessionPollModalRequest(_activeSessionPtr.toJS).toDartInt ??
            0;
    return switch (code) {
      1 => EngineModalRequest.mainMenu,
      2 => EngineModalRequest.saveGame,
      3 => EngineModalRequest.loadGame,
      _ => EngineModalRequest.none,
    };
  }

  void resolveModalRequest({
    int selectedSlot = -1,
    String saveDescription = '',
  }) {
    if (!hasActiveSession) return;
    _stammvmWasm?.sessionResolveModalRequest(
      _activeSessionPtr.toJS,
      selectedSlot.toJS,
      saveDescription.toJS,
    );
  }

  void stopSession() {
    if (!hasActiveSession) return;
    _stammvmWasm?.sessionStop(_activeSessionPtr.toJS);
    _stammvmWasm?.sessionDestroy(_activeSessionPtr.toJS);
    _activeSessionPtr = 0;
  }
}

// ============================================================================
// Web Conditional-Import Compatibility Shims for main.dart (Zero dart:ffi)
// ============================================================================

/// Web-compatible facade matching [StammVMFfiService] calls in `main.dart`.
class StammVMFfiService {
  StammVMFfiService._();
  static final StammVMFfiService instance = StammVMFfiService._();

  bool startSession({
    required Game game,
    required AppSettings globalSettings,
    int? initialSaveSlot,
    String? customConfigPath,
  }) {
    StammVMWasmService.instance.startSession(
      game: game,
      globalSettings: globalSettings,
      initialSaveSlot: initialSaveSlot,
      customConfigPath: customConfigPath,
    );
    return true;
  }

  void stopSession() => StammVMWasmService.instance.stopSession();
}

/// Web stub matching [StammVMWindowsRoot] (never used when `kIsWeb` is true).
class StammVMWindowsRoot extends StatelessWidget {
  final Widget? homeOverride;
  const StammVMWindowsRoot({super.key, this.homeOverride});

  @override
  Widget build(BuildContext context) {
    return homeOverride ?? const StammVMApp();
  }
}

/// Default Web landing screen when launched without chromeless game parameters.
class StammVMApp extends StatelessWidget {
  final List<Game>? initialGames;
  const StammVMApp({super.key, this.initialGames});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0A0A0A),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 520),
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: const [
                Text(
                  'STAMMVM WEB',
                  style: TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w900,
                    letterSpacing: 2.0,
                    color: Color(0xFFFFFDF7),
                  ),
                ),
                SizedBox(height: 12),
                Text(
                  'Launch a single-game WebAssembly build directly via URL parameters:\n'
                  '?chromeless=1&game=lure&engine=lure&path=/game',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 13,
                    height: 1.5,
                    color: Color(0xFFA6A095),
                    fontFamily: 'monospace',
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// WebAssembly-backed InGameViewportView preserving F5/Ctrl+F5 pause overlay
/// (Save Game / Load Game / Options) without pulling in `dart:ffi` or `dart:io`.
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
  State<InGameViewportView> createState() => _WebInGameViewportViewState();
}

class _WebInGameViewportViewState extends State<InGameViewportView> {
  final FocusNode _keyboardFocusNode = FocusNode();
  final TextEditingController _saveDescController = TextEditingController();

  late Game _localGame;
  late AppSettings _localSettings;
  Timer? _frameTimer;
  ui.Image? _currentFrameImage;
  int _frameWidth = 320;
  int _frameHeight = 200;
  bool _decodingFrame = false;
  bool _showOverlayMenu = false;
  int _menuTab = 0;
  List<SaveSlotEntry> _saveSlots = const [];
  String? _saveBannerMessage;
  bool _saveBannerIsError = false;
  String? _statusMessage;

  @override
  void initState() {
    super.initState();
    _localGame = widget.game;
    _localSettings = widget.settings;
    _saveDescController.text = '${widget.game.cleanTitle} Save';
    _bootWasmSession();
  }

  Future<void> _bootWasmSession() async {
    setState(() => _statusMessage = 'Loading ${widget.game.cleanTitle}…');
    final wasm = StammVMWasmService.instance;
    final ok = await wasm.startSession(
      game: _localGame,
      globalSettings: _localSettings,
    );
    if (!mounted) return;
    if (!ok) {
      setState(() {
        _statusMessage = wasm.lastError ??
            'Wasm core not built yet (expected wasm/stammvm_core.js)';
      });
      return;
    }

    setState(() => _statusMessage = null);
    _refreshSaveSlots();
    _frameTimer = Timer.periodic(
      const Duration(milliseconds: 16),
      (_) => _onFrameTick(),
    );
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _keyboardFocusNode.requestFocus();
    });
  }

  @override
  void dispose() {
    _frameTimer?.cancel();
    _currentFrameImage?.dispose();
    _saveDescController.dispose();
    _keyboardFocusNode.dispose();
    StammVMWasmService.instance.stopSession();
    super.dispose();
  }

  void _refreshSaveSlots() {
    final slots = StammVMWasmService.instance.listSavesForGame(_localGame);
    if (!mounted) return;
    setState(() => _saveSlots = slots);
  }

  void _onFrameTick() {
    if (!mounted) return;
    final wasm = StammVMWasmService.instance;
    if (!wasm.isSessionRunning) return;

    final modalReq = wasm.pollModalRequest();
    if (modalReq != EngineModalRequest.none && !_showOverlayMenu) {
      _refreshSaveSlots();
      setState(() {
        _showOverlayMenu = true;
        _menuTab = modalReq == EngineModalRequest.loadGame ? 1 : 0;
      });
    }

    if (_decodingFrame) return;
    final frame = wasm.pollFrame();
    if (frame == null) return;

    _decodingFrame = true;
    _frameWidth = frame.width;
    _frameHeight = frame.height;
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
        final old = _currentFrameImage;
        setState(() => _currentFrameImage = img);
        old?.dispose();
      },
    );
  }

  void _openOverlayMenu([int tab = 0]) {
    _refreshSaveSlots();
    StammVMWasmService.instance.setSessionPaused(true);
    setState(() {
      _menuTab = tab;
      _saveBannerMessage = null;
      _saveBannerIsError = false;
      _showOverlayMenu = true;
    });
  }

  void _closeOverlayMenu() {
    StammVMWasmService.instance.setSessionPaused(false);
    setState(() {
      _showOverlayMenu = false;
      _saveBannerMessage = null;
      _saveBannerIsError = false;
    });
    _keyboardFocusNode.requestFocus();
  }

  Future<void> _saveToSlot(int slot) async {
    final desc = _saveDescController.text.trim().isEmpty
        ? 'Slot $slot'
        : _saveDescController.text.trim();
    final ok = await StammVMWasmService.instance.saveGameState(slot, desc);
    if (!mounted) return;
    _refreshSaveSlots();
    setState(() {
      _saveBannerMessage =
          ok ? 'Saved to Slot $slot — $desc' : 'Saving is unavailable right now';
      _saveBannerIsError = !ok;
    });
  }

  void _loadFromSlot(int slot) {
    StammVMWasmService.instance.loadState(slot);
    _closeOverlayMenu();
  }

  void _applyLiveGameOption(String field, String value) {
    setState(() {
      _localGame = switch (field) {
        'videoFilter' => _localGame.copyWith(videoFilter: value),
        'soundHardware' => _localGame.copyWith(soundHardware: value),
        'dialogueMode' => _localGame.copyWith(dialogueMode: value),
        _ => _localGame,
      };
    });
    StammVMWasmService.instance.applySettingsToActiveSession(
      game: _localGame,
      globalSettings: _localSettings,
    );
    widget.onUpdateGameOption?.call(field, value);
    widget.onOptionChanged?.call(field, value);
  }

  void _updateSettings(AppSettings next) {
    setState(() => _localSettings = next);
    StammVMWasmService.instance.applySettingsToActiveSession(
      game: _localGame,
      globalSettings: _localSettings,
    );
    widget.onUpdateGlobalSettings?.call(next);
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
    if (event.logicalKey == LogicalKeyboardKey.f5) {
      if (kb.isControlPressed && !kb.isAltPressed) {
        if (isDown) _openOverlayMenu(0);
        return KeyEventResult.handled;
      }
      final origShortcut = _localGame.originalMenuShortcut;
      final engineHandlesBareF5 =
          origShortcut != null && origShortcut.label == 'F5';
      if (!kb.isControlPressed && !kb.isAltPressed && !engineHandlesBareF5) {
        if (isDown) _openOverlayMenu(0);
        return KeyEventResult.handled;
      }
    }

    final translated =
        FfiKeymapperTranslator.translateKeyEvent(event, keyboard: kb);
    if (translated == null) return KeyEventResult.ignored;
    StammVMWasmService.instance.sendKeyEvent(
      down: translated.down,
      keycode: translated.keycode,
      ascii: translated.ascii,
      modifiers: translated.modifiers,
    );
    return KeyEventResult.handled;
  }

  Widget _buildSimpleWebSaveTab() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextField(
          controller: _saveDescController,
          decoration: const InputDecoration(
            labelText: 'Save Description',
            border: OutlineInputBorder(),
            isDense: true,
          ),
        ),
        const SizedBox(height: 12),
        Expanded(
          child: GridView.builder(
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 3,
              mainAxisSpacing: 8,
              crossAxisSpacing: 8,
              childAspectRatio: 2.2,
            ),
            itemCount: 9,
            itemBuilder: (context, index) {
              final slot = index + 1;
              final existing =
                  _saveSlots.where((s) => s.slot == slot).firstOrNull;
              return OutlinedButton(
                onPressed: () => _saveToSlot(slot),
                child: Text(
                  existing != null
                      ? 'Slot $slot: ${existing.description}'
                      : 'Save Slot $slot',
                  overflow: TextOverflow.ellipsis,
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _buildSimpleWebLoadTab() {
    if (_saveSlots.isEmpty) {
      return const Center(
        child: Text(
          'No saved games found in browser storage (/saves).',
          style: TextStyle(color: Color(0xFF4A4A4A)),
        ),
      );
    }
    return ListView.separated(
      itemCount: _saveSlots.length,
      separatorBuilder: (_, __) => const SizedBox(height: 6),
      itemBuilder: (context, index) {
        final s = _saveSlots[index];
        return ListTile(
          dense: true,
          tileColor: const Color(0xFFF4F1E8),
          title: Text('Slot ${s.slot} — ${s.description}'),
          trailing: const Icon(Icons.play_arrow),
          onTap: () => _loadFromSlot(s.slot),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final wasm = StammVMWasmService.instance;
    final boxColor = _localGame.boxColor;

    return Focus(
      focusNode: _keyboardFocusNode,
      autofocus: true,
      onKeyEvent: _handleKeyEvent,
      child: Material(
        color: const Color(0xFF000000),
        child: Stack(
          fit: StackFit.expand,
          children: [
            InGameCanvasSurface(
              frameImage: _currentFrameImage,
              frameWidth: _frameWidth,
              frameHeight: _frameHeight,
              videoFilter: _localGame.videoFilter,
              isOverlayOpen: _showOverlayMenu,
              isTrackpadMode: false,
              gameCleanTitle: _localGame.cleanTitle,
              accentColor: boxColor,
              onRequestKeyboardFocus: _keyboardFocusNode.requestFocus,
              onMouseMove: wasm.sendMouseMove,
              onMouseButton: wasm.sendMouseButton,
              onMouseWheel: wasm.sendMouseWheel,
            ),
            if (_currentFrameImage == null)
              IgnorePointer(
                child: Container(
                  color: const Color(0xFF0A0A0A),
                  child: Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Text(
                        _statusMessage ?? 'Starting ${_localGame.cleanTitle}…',
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          fontSize: 12,
                          color: Color(0xFF9A958E),
                          fontFamily: 'monospace',
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            if (!_showOverlayMenu)
              InGameMenuPill(
                accentColor: boxColor,
                usesOriginalMenu: _localGame.usesOriginalMenu,
                originalMenuKeyLabel: _localGame.originalMenuShortcut?.label,
                onTap: () => _openOverlayMenu(0),
              ),
            AnimatedSwitcher(
              duration: const Duration(milliseconds: 180),
              child: _showOverlayMenu
                  ? InGamePauseOverlay(
                      gameCleanTitle: _localGame.cleanTitle,
                      boxColor: boxColor,
                      selectedTab: _menuTab,
                      saveSlotCount: _saveSlots.length,
                      saveBannerMessage: _saveBannerMessage,
                      saveBannerIsError: _saveBannerIsError,
                      onSelectTab: (tab) => setState(() => _menuTab = tab),
                      onResume: _closeOverlayMenu,
                      onQuitToLibrary: () {
                        wasm.stopSession();
                        widget.onExitToLibrary();
                      },
                      saveTab: _buildSimpleWebSaveTab(),
                      loadTab: _buildSimpleWebLoadTab(),
                      optionsTab: InGameOptionsTab(
                        game: _localGame,
                        settings: _localSettings,
                        effectiveVideoFilter: _localGame.videoFilter,
                        isFullscreen: _localSettings.fullscreen,
                        isTrackpadMode: false,
                        onSelectGameOption: _applyLiveGameOption,
                        onSelectFullscreen: (fs) =>
                            _updateSettings(_localSettings.copyWith(fullscreen: fs)),
                        onSelectPointerMode: (_) {},
                        onToggleMute: () => _updateSettings(
                          _localSettings.copyWith(mute: !_localSettings.mute),
                        ),
                        onMusicVolumeChanged: (v) => _updateSettings(
                          _localSettings.copyWith(musicVolume: v),
                        ),
                        onSfxVolumeChanged: (v) => _updateSettings(
                          _localSettings.copyWith(sfxVolume: v),
                        ),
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
