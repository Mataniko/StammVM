import 'dart:ffi' as ffi;
import 'dart:io';
import 'package:ffi/ffi.dart';
import 'package:flutter/foundation.dart' show debugPrint;
import 'package:flutter/services.dart';

import '../../models/app_settings.dart';
import '../../models/game.dart';
import '../../src/third_party/stammvm_api.g.dart';
import 'ffi/ffi_config_and_saves_adapter.dart';
import 'ffi/ffi_keymapper_translator.dart';
import 'ffi/save_slot_models.dart';

export '../../src/third_party/stammvm_api.g.dart'
    show
        StammVmBindings,
        StammVM_Config,
        StammVM_DetectedGame,
        StammVM_LaunchConfig,
        StammVM_RuntimeSettings,
        StammVM_SaveSlotInfo,
        StammVM_ExtraGuiOption,
        StammVM_FrameDimensions,
        StammVM_InputEvent,
        StammVM_Session,
        StammVM_ModalRequestType,
        StammVM_InputEventType;
export 'ffi/ffi_keymapper_translator.dart'
    show FfiKeymapperTranslator, ScummVmKeyInput;
export 'ffi/save_slot_models.dart' show SaveSlotEntry, EngineModalRequest;

/// In-process native C++ engine & subsystem facade powered by `package:ffigen`.
class StammVMFfiService {
  StammVMFfiService._();
  static final StammVMFfiService instance = StammVMFfiService._();

  ffi.DynamicLibrary? _lib;
  StammVmBindings? _bindings;
  bool _initialized = false;

  late final FfiConfigAndSavesAdapter _configAndSaves =
      FfiConfigAndSavesAdapter(
    bindings: () => _bindings,
    ensureLoaded: ensureLoaded,
  );

  // Active session state
  ffi.Pointer<StammVM_Session>? _activeSession;
  ffi.Pointer<ffi.Uint32>? _pixelBufferPtr;
  ffi.Pointer<ffi.Int>? _widthPtr;
  ffi.Pointer<ffi.Int>? _heightPtr;
  ffi.Pointer<ffi.Uint32>? _serialPtr;
  ffi.Pointer<StammVM_InputEvent>? _inputEventPtr;

  static const int _maxPixels = 1280 * 960;

  bool get isAvailable => ensureLoaded();

  bool get hasActiveSession =>
      _activeSession != null && _activeSession != ffi.nullptr;

  bool ensureLoaded({String? customConfigPath}) {
    if (_initialized && _bindings != null) {
      if (customConfigPath != null && customConfigPath.isNotEmpty) {
        _initCoreConfig(_bindings!, customConfigPath);
      }
      return true;
    }

    final libPath = _findSharedLibraryPath();
    try {
      if (libPath != null) {
        if (Platform.isWindows) {
          final libDir = File(libPath).parent.path;
          for (final dep in const ['zd.dll', 'zlib1.dll', 'zlibd1.dll', 'SDL3.dll']) {
            final depFile = File('$libDir${Platform.pathSeparator}$dep');
            if (depFile.existsSync()) {
              try {
                ffi.DynamicLibrary.open(depFile.absolute.path);
              } catch (_) {}
            }
          }
        }
        _lib = ffi.DynamicLibrary.open(libPath);
      } else if (Platform.isIOS) {
        _lib = ffi.DynamicLibrary.process();
      } else {
        return false;
      }

      _bindings = StammVmBindings(_lib!);
      _initCoreConfig(_bindings!, customConfigPath);
      _initialized = true;
      return true;
    } catch (e, st) {
      debugPrint('[StammVMFfiService] ensureLoaded failed (libPath=$libPath): $e\n$st');
      _lib = null;
      _bindings = null;
      _initialized = false;
      return false;
    }
  }

  static void _initCoreConfig(StammVmBindings bindings, String? configPath) {
    var effectiveConfigPath = configPath;
    if ((effectiveConfigPath == null || effectiveConfigPath.isEmpty) &&
        Platform.isAndroid) {
      const androidFilesDir =
          '/data/user/0/com.stammvm.stammvm_mobile/files';
      try {
        final dir = Directory(androidFilesDir);
        if (!dir.existsSync()) dir.createSync(recursive: true);
        effectiveConfigPath = '$androidFilesDir/stammvm.ini';
      } catch (_) {}
    }
    final cfgPtr = calloc<StammVM_Config>();
    final iniUtf8 =
        (effectiveConfigPath != null && effectiveConfigPath.isNotEmpty)
            ? effectiveConfigPath.toNativeUtf8()
            : ffi.nullptr;
    try {
      if (iniUtf8 != ffi.nullptr) {
        cfgPtr.ref.configPath = iniUtf8.cast<ffi.Char>();
      }
      bindings.stammvm_init(cfgPtr);
    } finally {
      if (iniUtf8 != ffi.nullptr) calloc.free(iniUtf8);
      calloc.free(cfgPtr);
    }
  }

  static String? _findSharedLibraryPath() {
    if (Platform.isAndroid) {
      return 'libstammvm_core.so';
    }
    final libNames = Platform.isWindows
        ? const ['stammvm_core.dll']
        : Platform.isMacOS
            ? const ['libstammvm_core.dylib']
            : const ['libstammvm_core.so'];

    String exeDir = '';
    try {
      exeDir = File(Platform.resolvedExecutable).parent.path;
    } catch (_) {}

    final sep = Platform.pathSeparator;
    final cwd = Directory.current;
    final searchDirs = <String>{
      if (exeDir.isNotEmpty) exeDir,
      if (exeDir.isNotEmpty) Directory(exeDir).parent.path,
      '${cwd.path}${sep}build',
      cwd.path,
      '${cwd.parent.path}${sep}build',
      cwd.parent.path,
      '${cwd.parent.parent.path}${sep}build',
      cwd.parent.parent.path,
    };

    for (final dir in searchDirs) {
      for (final name in libNames) {
        final f = File('$dir$sep$name');
        if (f.existsSync()) return f.absolute.path;
      }
    }
    return null;
  }

  // ==========================================================================
  // C++ ConfMan, EngineMan & SaveFileManager Facade (Delegated to Adapter)
  // ==========================================================================

  bool configHasKey(String key, {String? domain}) =>
      _configAndSaves.hasConfigKey(key, domain: domain);

  String? configGet(String key, {String? domain}) =>
      _configAndSaves.getConfigValue(key, domain: domain);

  void configSet(String key, String value, {String? domain}) =>
      _configAndSaves.setConfigValue(key, value, domain: domain);

  void configRemoveKey(String key, {String? domain}) =>
      _configAndSaves.removeConfigKey(key, domain: domain);

  void configFlush() => _configAndSaves.flushConfig();

  List<Game> loadConfiguredGames({String? customConfigPath}) =>
      listConfiguredTargets(customConfigPath: customConfigPath);

  List<Game> listConfiguredTargets({String? customConfigPath}) =>
      _configAndSaves.listConfiguredTargets(customConfigPath: customConfigPath);

  String? addGameTarget(Game game) => _configAndSaves.addDetectedGame(game);

  bool removeGameTarget(String domain) => _configAndSaves.removeGame(domain);

  void saveGameOverrides(Game game) => _configAndSaves.saveGameOverrides(game);

  AppSettings loadGlobalSettings() => _configAndSaves.loadGlobalSettings();

  void saveGlobalSettings(AppSettings settings) =>
      _configAndSaves.saveGlobalSettings(settings);

  List<Game> detectGamesInDirectory(String directoryPath) =>
      _configAndSaves.detectGames(directoryPath);

  List<SaveSlotEntry> listSavesForGame(Game game, {String? customConfigPath}) =>
      _configAndSaves.listSavesForGame(game, customConfigPath: customConfigPath);

  List<ExtraGuiOption> getExtraGuiOptionsForGame(
    Game game, {
    String? customConfigPath,
  }) =>
      _configAndSaves.getExtraGuiOptionsForGame(
        game,
        customConfigPath: customConfigPath,
      );

  // ==========================================================================
  // Active In-Process C++ Session Lifecycle, Frame, Input & Modal Methods
  // ==========================================================================

  bool startSession({
    required Game game,
    required AppSettings globalSettings,
    int? initialSaveSlot,
    String? customConfigPath,
  }) {
    if (!ensureLoaded(customConfigPath: customConfigPath) || _bindings == null) {
      return false;
    }

    stopSession();

    final launchCfg = calloc<StammVM_LaunchConfig>();
    final gameIdUtf8 = game.id.toNativeUtf8();
    final engineIdUtf8 = game.engineId.toNativeUtf8();
    final gamePathUtf8 = game.path.toNativeUtf8();
    final platformUtf8 = game.platform.toNativeUtf8();
    final extraUtf8 = game.extra.toNativeUtf8();
    final cfgPathUtf8 =
        (customConfigPath != null && customConfigPath.isNotEmpty)
            ? customConfigPath.toNativeUtf8()
            : ffi.nullptr;

    try {
      launchCfg.ref
        ..gameId = gameIdUtf8.cast<ffi.Char>()
        ..engineId = engineIdUtf8.cast<ffi.Char>()
        ..gamePath = gamePathUtf8.cast<ffi.Char>()
        ..platform = platformUtf8.cast<ffi.Char>()
        ..extra = extraUtf8.cast<ffi.Char>()
        ..configPath = cfgPathUtf8.cast<ffi.Char>()
        ..loadInitialSaveSlot = initialSaveSlot != null && initialSaveSlot >= 0
        ..initialSaveSlot = initialSaveSlot ?? -1;

      _activeSession = _bindings!.stammvm_session_create(launchCfg);
      if (_activeSession == null || _activeSession == ffi.nullptr) {
        _activeSession = null;
        return false;
      }

      _pixelBufferPtr ??= calloc<ffi.Uint32>(_maxPixels);
      _widthPtr ??= calloc<ffi.Int>();
      _heightPtr ??= calloc<ffi.Int>();
      _serialPtr ??= calloc<ffi.Uint32>();
      _inputEventPtr ??= calloc<StammVM_InputEvent>();
      _serialPtr!.value = 0;

      applySettingsToActiveSession(game: game, globalSettings: globalSettings);

      if (!_bindings!.stammvm_session_start(_activeSession!)) {
        _bindings!.stammvm_session_destroy(_activeSession!);
        _activeSession = null;
        return false;
      }
      return true;
    } finally {
      if (cfgPathUtf8 != ffi.nullptr) calloc.free(cfgPathUtf8);
      calloc.free(extraUtf8);
      calloc.free(platformUtf8);
      calloc.free(gamePathUtf8);
      calloc.free(engineIdUtf8);
      calloc.free(gameIdUtf8);
      calloc.free(launchCfg);
    }
  }

  void applySettingsToActiveSession({
    required Game game,
    required AppSettings globalSettings,
  }) {
    if (!hasActiveSession || _bindings == null) return;

    final rtPtr = calloc<StammVM_RuntimeSettings>();
    final driverStr = FfiConfigAndSavesAdapter.resolveEffectiveMusicDriver(
      game,
      globalSettings,
    );
    final driverUtf8 = driverStr.toNativeUtf8();

    try {
      FfiConfigAndSavesAdapter.populateRuntimeSettings(
        target: rtPtr.ref,
        musicDriverPtr: driverUtf8.cast<ffi.Char>(),
        game: game,
        globalSettings: globalSettings,
      );
      _bindings!.stammvm_session_apply_settings(_activeSession!, rtPtr);
    } finally {
      calloc.free(driverUtf8);
      calloc.free(rtPtr);
    }
  }

  ({Uint8List rgbaBytes, int width, int height})? pollFrame() {
    if (!hasActiveSession ||
        _bindings == null ||
        _pixelBufferPtr == null ||
        _widthPtr == null ||
        _heightPtr == null ||
        _serialPtr == null) {
      return null;
    }

    final updated = _bindings!.stammvm_session_poll_frame(
      _activeSession!,
      _pixelBufferPtr!,
      _maxPixels,
      _widthPtr!,
      _heightPtr!,
      _serialPtr!,
    );
    if (!updated) return null;

    final w = _widthPtr!.value;
    final h = _heightPtr!.value;
    if (w <= 0 || h <= 0 || w * h > _maxPixels) return null;

    final byteView = _pixelBufferPtr!.cast<ffi.Uint8>().asTypedList(w * h * 4);
    return (rgbaBytes: Uint8List.fromList(byteView), width: w, height: h);
  }

  bool get isSessionRunning =>
      hasActiveSession &&
      _bindings != null &&
      _bindings!.stammvm_session_is_running(_activeSession!);

  bool get isSessionPaused =>
      hasActiveSession &&
      _bindings != null &&
      _bindings!.stammvm_session_is_paused(_activeSession!);

  void setSessionPaused(bool paused) {
    if (!hasActiveSession || _bindings == null) return;
    _bindings!.stammvm_session_set_paused(_activeSession!, paused);
  }

  void sendMouseMove(int x, int y) => _sendInput(
        type: StammVM_InputEventType.STAMMVM_EVENT_MOUSE_MOVE.value,
        x: x,
        y: y,
      );

  void sendMouseButton({
    required bool down,
    required int x,
    required int y,
    int button = 1,
  }) =>
      _sendInput(
        type: down
            ? StammVM_InputEventType.STAMMVM_EVENT_MOUSE_DOWN.value
            : StammVM_InputEventType.STAMMVM_EVENT_MOUSE_UP.value,
        x: x,
        y: y,
        button: button,
      );

  void sendMouseWheel(int delta) => _sendInput(
        type: StammVM_InputEventType.STAMMVM_EVENT_MOUSE_WHEEL.value,
        button: delta,
      );

  void sendKeyEvent({
    required bool down,
    required int keycode,
    int ascii = 0,
    int modifiers = 0,
  }) =>
      _sendInput(
        type: down
            ? StammVM_InputEventType.STAMMVM_EVENT_KEY_DOWN.value
            : StammVM_InputEventType.STAMMVM_EVENT_KEY_UP.value,
        keycode: keycode,
        ascii: ascii,
        modifiers: modifiers,
      );

  /// Alias for [sendKeyEvent] used by soft keyboard and virtual gamepad fallbacks.
  void pushKey({
    required bool down,
    required int keycode,
    int ascii = 0,
    int modifiers = 0,
  }) =>
      sendKeyEvent(
        down: down,
        keycode: keycode,
        ascii: ascii,
        modifiers: modifiers,
      );

  void pushGamepadButton(int button, {required bool down}) => _sendInput(
        type: down
            ? StammVM_InputEventType.STAMMVM_EVENT_JOYBUTTON_DOWN.value
            : StammVM_InputEventType.STAMMVM_EVENT_JOYBUTTON_UP.value,
        button: button,
      );

  void pushGamepadAxis(int axis, int value) => _sendInput(
        type: StammVM_InputEventType.STAMMVM_EVENT_JOYAXIS_MOTION.value,
        button: axis,
        x: value.clamp(-32768, 32767),
      );

  bool prefersGamepad() =>
      hasActiveSession &&
      _bindings != null &&
      _bindings!.stammvm_session_prefers_gamepad(_activeSession!);

  bool sendFlutterKeyEvent(KeyEvent event) {
    final translated = FfiKeymapperTranslator.translateKeyEvent(event);
    if (translated == null) return false;
    sendKeyEvent(
      down: translated.down,
      keycode: translated.keycode,
      ascii: translated.ascii,
      modifiers: translated.modifiers,
    );
    return true;
  }

  void _sendInput({
    required int type,
    int x = 0,
    int y = 0,
    int button = 0,
    int keycode = 0,
    int ascii = 0,
    int modifiers = 0,
  }) {
    if (!hasActiveSession || _bindings == null || _inputEventPtr == null) {
      return;
    }
    _inputEventPtr!.ref
      ..type = type
      ..x = x
      ..y = y
      ..button = button
      ..keycode = keycode
      ..ascii = ascii
      ..modifiers = modifiers;
    _bindings!.stammvm_session_send_input(_activeSession!, _inputEventPtr!);
  }

  bool canSaveState() =>
      hasActiveSession &&
      _bindings != null &&
      _bindings!.stammvm_session_can_save(_activeSession!);

  bool canSaveGameState() => canSaveState();

  bool canLoadState() =>
      hasActiveSession &&
      _bindings != null &&
      _bindings!.stammvm_session_can_load(_activeSession!);

  void saveState(int slot, String description) {
    if (!hasActiveSession || _bindings == null) return;
    final descUtf8 = description.toNativeUtf8();
    try {
      _bindings!.stammvm_session_save_state(
        _activeSession!,
        slot,
        descUtf8.cast<ffi.Char>(),
      );
    } finally {
      calloc.free(descUtf8);
    }
  }

  Future<bool> saveGameState(int slot, String description) async {
    if (!hasActiveSession || _bindings == null || !canSaveState()) return false;
    final wasPaused = isSessionPaused;
    saveState(slot, description);
    if (wasPaused) setSessionPaused(false);
    await Future<void>.delayed(const Duration(milliseconds: 350));
    if (wasPaused && hasActiveSession) setSessionPaused(true);
    return true;
  }

  Future<bool> autoSaveGameState({String description = 'Autosave'}) async {
    if (!hasActiveSession || _bindings == null || !canSaveState()) return false;
    return saveGameState(0, description);
  }

  void loadState(int slot) {
    if (!hasActiveSession || _bindings == null) return;
    _bindings!.stammvm_session_load_state(_activeSession!, slot);
  }

  EngineModalRequest pollModalRequest() {
    if (!hasActiveSession || _bindings == null) return EngineModalRequest.none;
    return switch (_bindings!.stammvm_session_poll_modal_request(_activeSession!)) {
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
    if (!hasActiveSession || _bindings == null) return;
    final descUtf8 = saveDescription.toNativeUtf8();
    try {
      _bindings!.stammvm_session_resolve_modal_request(
        _activeSession!,
        selectedSlot,
        descUtf8.cast<ffi.Char>(),
      );
    } finally {
      calloc.free(descUtf8);
    }
  }

  void stopSession() {
    if (_activeSession != null && _activeSession != ffi.nullptr) {
      _bindings?.stammvm_session_stop(_activeSession!);
      _bindings?.stammvm_session_destroy(_activeSession!);
      _activeSession = null;
    }
  }
}
