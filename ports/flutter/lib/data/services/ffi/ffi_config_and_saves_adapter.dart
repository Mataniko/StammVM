import 'dart:convert';
import 'dart:ffi' as ffi;
import 'dart:io';
import 'dart:typed_data';
import 'package:ffi/ffi.dart';
import 'package:flutter/painting.dart';

import '../../../models/app_settings.dart';
import '../../../models/game.dart';
import '../../../src/third_party/stammvm_api.g.dart';
import '../config_ini_service.dart';
import 'save_slot_models.dart';

/// Stateless adapter over ScummVM's C++ `ConfMan`, `EngineManager`, and `SaveFileManager`
/// FFI entrypoints (`stammvm_config_*`, `stammvm_list_targets`, `stammvm_detect_games`,
/// `stammvm_add_game_target`, `stammvm_remove_game_target`, and `stammvm_list_saves`).
class FfiConfigAndSavesAdapter {
  final StammVmBindings? Function() _bindingsGetter;
  final bool Function({String? customConfigPath}) _ensureLoaded;

  const FfiConfigAndSavesAdapter({
    required StammVmBindings? Function() bindings,
    required bool Function({String? customConfigPath}) ensureLoaded,
  })  : _bindingsGetter = bindings,
        _ensureLoaded = ensureLoaded;

  StammVmBindings? _readyBindings({String? customConfigPath}) {
    if (!_ensureLoaded(customConfigPath: customConfigPath)) return null;
    return _bindingsGetter();
  }

  static String readFixedCString(ffi.Array<ffi.Char> array, int maxLen) {
    final units = <int>[];
    for (var i = 0; i < maxLen; i++) {
      final b = array[i] & 0xFF;
      if (b == 0) break;
      units.add(b);
    }
    return utf8.decode(units, allowMalformed: true);
  }

  static void writeFixedCString(
    ffi.Array<ffi.Char> array,
    int maxLen,
    String value,
  ) {
    final bytes = utf8.encode(value);
    final len = bytes.length < maxLen - 1 ? bytes.length : maxLen - 1;
    for (var i = 0; i < len; i++) {
      array[i] = bytes[i];
    }
    array[len] = 0;
  }

  // ==========================================================================
  // C++ ConfMan Key/Value & Domain Operations
  // ==========================================================================

  bool hasConfigKey(String key, {String? domain}) {
    final bindings = _readyBindings();
    if (bindings == null) return false;
    final keyUtf8 = key.toNativeUtf8();
    final domUtf8 = (domain != null && domain.isNotEmpty)
        ? domain.toNativeUtf8()
        : ffi.nullptr;
    try {
      return bindings.stammvm_config_has_key(
        domUtf8.cast<ffi.Char>(),
        keyUtf8.cast<ffi.Char>(),
      );
    } finally {
      if (domUtf8 != ffi.nullptr) calloc.free(domUtf8);
      calloc.free(keyUtf8);
    }
  }

  String? getConfigValue(String key, {String? domain}) {
    final bindings = _readyBindings();
    if (bindings == null) return null;
    final keyUtf8 = key.toNativeUtf8();
    final domUtf8 = (domain != null && domain.isNotEmpty)
        ? domain.toNativeUtf8()
        : ffi.nullptr;
    const maxLen = 1024;
    final outBuf = calloc<ffi.Char>(maxLen);
    try {
      final ok = bindings.stammvm_config_get(
        domUtf8.cast<ffi.Char>(),
        keyUtf8.cast<ffi.Char>(),
        outBuf,
        maxLen,
      );
      if (!ok) return null;
      return outBuf.cast<Utf8>().toDartString();
    } finally {
      calloc.free(outBuf);
      if (domUtf8 != ffi.nullptr) calloc.free(domUtf8);
      calloc.free(keyUtf8);
    }
  }

  void setConfigValue(String key, String value, {String? domain}) {
    final bindings = _readyBindings();
    if (bindings == null) return;
    final keyUtf8 = key.toNativeUtf8();
    final valUtf8 = value.toNativeUtf8();
    final domUtf8 = (domain != null && domain.isNotEmpty)
        ? domain.toNativeUtf8()
        : ffi.nullptr;
    try {
      bindings.stammvm_config_set(
        domUtf8.cast<ffi.Char>(),
        keyUtf8.cast<ffi.Char>(),
        valUtf8.cast<ffi.Char>(),
      );
    } finally {
      if (domUtf8 != ffi.nullptr) calloc.free(domUtf8);
      calloc.free(valUtf8);
      calloc.free(keyUtf8);
    }
  }

  void removeConfigKey(String key, {String? domain}) {
    final bindings = _readyBindings();
    if (bindings == null) return;
    final keyUtf8 = key.toNativeUtf8();
    final domUtf8 = (domain != null && domain.isNotEmpty)
        ? domain.toNativeUtf8()
        : ffi.nullptr;
    try {
      bindings.stammvm_config_remove_key(
        domUtf8.cast<ffi.Char>(),
        keyUtf8.cast<ffi.Char>(),
      );
    } finally {
      if (domUtf8 != ffi.nullptr) calloc.free(domUtf8);
      calloc.free(keyUtf8);
    }
  }

  void flushConfig() {
    final bindings = _readyBindings();
    if (bindings == null) return;
    bindings.stammvm_config_flush();
  }

  // ==========================================================================
  // Target Listing, Headless Game Detection & Add/Remove
  // ==========================================================================

  List<Game> listConfiguredTargets({String? customConfigPath}) {
    final bindings = _readyBindings(customConfigPath: customConfigPath);
    if (bindings == null) return const [];

    const maxTargets = 128;
    final outTargets = calloc<StammVM_DetectedGame>(maxTargets);

    try {
      final count = bindings.stammvm_list_targets(outTargets, maxTargets);
      final results = <Game>[];

      for (var i = 0; i < count; i++) {
        final item = (outTargets + i).ref;
        final targetId = readFixedCString(item.gameId, 64);
        if (targetId.isEmpty) continue;
        final engineId = readFixedCString(item.engineId, 64);
        final desc = readFixedCString(item.description, 256);
        final path = readFixedCString(item.path, 1024);
        final platform = readFixedCString(item.platform, 64);
        final extra = readFixedCString(item.extra, 128);
        final guiOptions = readFixedCString(item.guiOptions, 256);

        // Query C++ ConfMan for any per-game override keys on this target domain
        String videoFilter = '4:3 PIXEL';
        String soundHardware = 'AUTO';
        String dialogueMode = 'VOICE + SUBS';
        String windowOrTouchMode = 'WINDOWED';
        final overridden = <String>{};

        final hasStretch = hasConfigKey('stretch_mode', domain: targetId);
        final hasFiltering = hasConfigKey('filtering', domain: targetId);
        final hasAspect = hasConfigKey('aspect_ratio', domain: targetId);
        if (hasStretch || hasFiltering || hasAspect) {
          final stretch = hasStretch
              ? (getConfigValue('stretch_mode', domain: targetId) ?? '')
                  .toLowerCase()
              : '';
          final filtering = hasFiltering &&
              (getConfigValue('filtering', domain: targetId) ?? '')
                      .toLowerCase() ==
                  'true';
          final aspect = hasAspect
              ? (getConfigValue('aspect_ratio', domain: targetId) ?? '')
                      .toLowerCase() !=
                  'false'
              : (stretch != 'stretch');
          if (stretch == 'stretch' || (hasAspect && !aspect)) {
            videoFilter = 'STRETCH';
          } else if (filtering) {
            videoFilter = '4:3 CRT';
          } else {
            videoFilter = '4:3 PIXEL';
          }
          overridden.add('videoFilter');
        }

        if (hasConfigKey('music_driver', domain: targetId)) {
          final md =
              (getConfigValue('music_driver', domain: targetId) ?? '')
                  .toLowerCase();
          if (md.contains('mt32')) {
            soundHardware = 'MT-32';
          } else if (md.contains('adlib')) {
            soundHardware = 'ADLIB';
          } else if (md.contains('gm') ||
              md.contains('fluidsynth') ||
              md == 'windows') {
            soundHardware = 'GM';
          } else {
            soundHardware = 'AUTO';
          }
          overridden.add('soundHardware');
        }

        final hasSubs = hasConfigKey('subtitles', domain: targetId);
        final hasSpeechMute = hasConfigKey('speech_mute', domain: targetId);
        if (hasSubs || hasSpeechMute) {
          final subs = hasSubs
              ? (getConfigValue('subtitles', domain: targetId) ?? '')
                      .toLowerCase() !=
                  'false'
              : true;
          final speechMute = hasSpeechMute &&
              (getConfigValue('speech_mute', domain: targetId) ?? '')
                      .toLowerCase() ==
                  'true';
          if (speechMute) {
            dialogueMode = 'SUBS';
          } else if (!subs) {
            dialogueMode = 'VOICE';
          } else {
            dialogueMode = 'VOICE + SUBS';
          }
          overridden.add('dialogueMode');
        }

        final isMobileHost = Platform.isAndroid || Platform.isIOS;
        if (isMobileHost && hasConfigKey('touch_mode_2d_games', domain: targetId)) {
          windowOrTouchMode =
              (getConfigValue('touch_mode_2d_games', domain: targetId) ?? '')
                          .toLowerCase() ==
                      'touchpad'
                  ? 'TRACKPAD'
                  : 'DIRECT';
          overridden.add('windowOrTouchMode');
        } else if (!isMobileHost && hasConfigKey('fullscreen', domain: targetId)) {
          windowOrTouchMode =
              (getConfigValue('fullscreen', domain: targetId) ?? '')
                          .toLowerCase() ==
                      'true'
                  ? 'FULLSCREEN'
                  : 'WINDOWED';
          overridden.add('windowOrTouchMode');
        } else if (hasConfigKey('touch_mode_2d_games', domain: targetId)) {
          windowOrTouchMode =
              (getConfigValue('touch_mode_2d_games', domain: targetId) ?? '')
                          .toLowerCase() ==
                      'touchpad'
                  ? 'TRACKPAD'
                  : 'DIRECT';
          overridden.add('windowOrTouchMode');
        }

        final baseGame = Game(
          id: targetId,
          engineId: engineId,
          title: desc.isNotEmpty ? desc : targetId,
          path: path,
          platform: platform.isNotEmpty ? platform : 'DOS',
          extra: extra,
          guiOptions: guiOptions,
          videoFilter: videoFilter,
          soundHardware: soundHardware,
          dialogueMode: dialogueMode,
          windowOrTouchMode: windowOrTouchMode,
          overriddenFields: overridden,
          isValid: path.isNotEmpty &&
              (Directory(path).existsSync() || File(path).existsSync()),
        );
        results.add(
          ConfigIniService.populateGameMedia(
            baseGame,
            customConfigPath: customConfigPath,
          ),
        );
      }
      return results;
    } finally {
      calloc.free(outTargets);
    }
  }

  List<Game> detectGames(String directoryPath) {
    final bindings = _readyBindings();
    if (bindings == null) return const [];

    const maxGames = 32;
    final pathUtf8 = directoryPath.toNativeUtf8();
    final outGames = calloc<StammVM_DetectedGame>(maxGames);

    try {
      final count = bindings.stammvm_detect_games(
        pathUtf8.cast<ffi.Char>(),
        outGames,
        maxGames,
      );
      final results = <Game>[];
      for (var i = 0; i < count; i++) {
        final item = (outGames + i).ref;
        final id = readFixedCString(item.gameId, 64);
        if (id.isEmpty) continue;
        final engineId = readFixedCString(item.engineId, 64);
        final desc = readFixedCString(item.description, 256);
        final path = readFixedCString(item.path, 1024);
        final platform = readFixedCString(item.platform, 64);
        final extra = readFixedCString(item.extra, 128);
        final guiOptions = readFixedCString(item.guiOptions, 256);

        final baseGame = Game(
          id: id,
          engineId: engineId,
          title: desc.isNotEmpty ? desc : id,
          path: path.isNotEmpty ? path : directoryPath,
          platform: platform.isNotEmpty ? platform : 'DOS',
          extra: extra,
          guiOptions: guiOptions,
        );
        results.add(ConfigIniService.populateGameMedia(baseGame));
      }
      return results;
    } finally {
      calloc.free(outGames);
      calloc.free(pathUtf8);
    }
  }

  String? addDetectedGame(Game game) {
    final bindings = _readyBindings();
    if (bindings == null) return null;

    final nativeGame = calloc<StammVM_DetectedGame>();

    try {
      writeFixedCString(nativeGame.ref.gameId, 64, game.id);
      writeFixedCString(nativeGame.ref.engineId, 64, game.engineId);
      writeFixedCString(nativeGame.ref.description, 256, game.title);
      writeFixedCString(nativeGame.ref.path, 1024, game.path);
      writeFixedCString(nativeGame.ref.platform, 64, game.platform);
      writeFixedCString(nativeGame.ref.extra, 128, game.extra);
      writeFixedCString(nativeGame.ref.language, 16, 'en');
      writeFixedCString(nativeGame.ref.guiOptions, 256, game.guiOptions);

      final ok = bindings.stammvm_add_game_target(nativeGame);
      if (!ok) return null;
      return game.id;
    } finally {
      calloc.free(nativeGame);
    }
  }

  bool removeGame(String domain) {
    final bindings = _readyBindings();
    if (bindings == null) return false;
    final domUtf8 = domain.toNativeUtf8();
    try {
      return bindings.stammvm_remove_game_target(domUtf8.cast<ffi.Char>());
    } finally {
      calloc.free(domUtf8);
    }
  }

  // ==========================================================================
  // Global Settings & Per-Game Override Persistence
  // ==========================================================================

  void saveGameOverrides(Game game) {
    if (!_ensureLoaded()) return;

    final dom = game.id;
    if (!hasConfigKey('gameid', domain: dom) &&
        !hasConfigKey('path', domain: dom)) {
      return;
    }

    if (game.isFieldOverridden('videoFilter')) {
      setConfigValue(
        'aspect_ratio',
        game.videoFilter != 'STRETCH' ? 'true' : 'false',
        domain: dom,
      );
      setConfigValue(
        'filtering',
        game.videoFilter == '4:3 CRT' ? 'true' : 'false',
        domain: dom,
      );
      setConfigValue(
        'stretch_mode',
        game.videoFilter == 'STRETCH' ? 'stretch' : 'fit',
        domain: dom,
      );
    } else {
      removeConfigKey('aspect_ratio', domain: dom);
      removeConfigKey('filtering', domain: dom);
      removeConfigKey('stretch_mode', domain: dom);
    }

    if (game.isFieldOverridden('soundHardware')) {
      setConfigValue(
        'music_driver',
        soundHardwareToDriver(game.soundHardware),
        domain: dom,
      );
    } else {
      removeConfigKey('music_driver', domain: dom);
    }

    if (game.isFieldOverridden('dialogueMode') && !game.hasNoSpeech) {
      if (game.dialogueMode == 'SUBS') {
        setConfigValue('subtitles', 'true', domain: dom);
        setConfigValue('speech_mute', 'true', domain: dom);
      } else if (game.dialogueMode == 'VOICE') {
        setConfigValue('subtitles', 'false', domain: dom);
        setConfigValue('speech_mute', 'false', domain: dom);
      } else {
        setConfigValue('subtitles', 'true', domain: dom);
        setConfigValue('speech_mute', 'false', domain: dom);
      }
    } else {
      removeConfigKey('subtitles', domain: dom);
      removeConfigKey('speech_mute', domain: dom);
    }

    if (game.isFieldOverridden('windowOrTouchMode')) {
      if (game.windowOrTouchMode == 'FULLSCREEN' ||
          game.windowOrTouchMode == 'WINDOWED') {
        setConfigValue(
          'fullscreen',
          game.windowOrTouchMode == 'FULLSCREEN' ? 'true' : 'false',
          domain: dom,
        );
      } else {
        removeConfigKey('fullscreen', domain: dom);
        setConfigValue(
          'touch_mode_2d_games',
          game.windowOrTouchMode == 'TRACKPAD' ? 'touchpad' : 'direct',
          domain: dom,
        );
      }
    } else {
      removeConfigKey('fullscreen', domain: dom);
      removeConfigKey('touch_mode_2d_games', domain: dom);
    }

    for (final opt in game.extraGuiOptions) {
      final fieldKey = 'extra:${opt.configKey}';
      if (opt.isOverridden ||
          game.overriddenFields.contains(fieldKey) ||
          opt.value != opt.defaultState) {
        setConfigValue(
          opt.configKey,
          opt.value ? 'true' : 'false',
          domain: dom,
        );
      } else {
        removeConfigKey(opt.configKey, domain: dom);
      }
    }

    flushConfig();
  }

  AppSettings loadGlobalSettings() {
    if (!_ensureLoaded()) return const AppSettings();

    bool readBool(String key, bool fallback, {String? domain}) {
      final v = getConfigValue(key, domain: domain)?.toLowerCase();
      if (v == 'true' || v == '1') return true;
      if (v == 'false' || v == '0') return false;
      return fallback;
    }

    int readVol(String key, int fallback) {
      final v = int.tryParse(getConfigValue(key) ?? '');
      if (v == null) return fallback;
      return v.clamp(0, 255);
    }

    return AppSettings(
      fullscreen: readBool('fullscreen', false),
      aspectRatio: readBool('aspect_ratio', true),
      filtering: readBool('filtering', false),
      stretchMode: getConfigValue('stretch_mode') ?? 'fit',
      musicVolume: readVol('music_volume', 192),
      sfxVolume: readVol('sfx_volume', 192),
      mute: readBool('mute', false),
      subtitles: readBool('subtitles', true),
      musicDriver: getConfigValue('music_driver') ?? 'default',
      stageColorMode: StageColorMode.fromConfigValue(
        getConfigValue('stammvm_stage_color_mode'),
      ),
      steamGridDbApiKey:
          getConfigValue('steamgriddb_api_key', domain: 'stammvm') ?? '',
      autoFetchArtwork:
          readBool('auto_fetch_artwork', true, domain: 'stammvm'),
    );
  }

  void saveGlobalSettings(AppSettings settings) {
    if (!_ensureLoaded()) return;

    setConfigValue('fullscreen', settings.fullscreen ? 'true' : 'false');
    setConfigValue('aspect_ratio', settings.aspectRatio ? 'true' : 'false');
    setConfigValue('filtering', settings.filtering ? 'true' : 'false');
    setConfigValue('stretch_mode', settings.stretchMode);
    setConfigValue('music_volume', '${settings.musicVolume.clamp(0, 256)}');
    setConfigValue('sfx_volume', '${settings.sfxVolume.clamp(0, 256)}');
    setConfigValue('speech_volume', '${settings.sfxVolume.clamp(0, 256)}');
    setConfigValue('mute', settings.mute ? 'true' : 'false');
    setConfigValue('subtitles', settings.subtitles ? 'true' : 'false');
    setConfigValue(
      'stammvm_stage_color_mode',
      settings.stageColorMode.toConfigValue(),
    );
    if (settings.musicDriver.isNotEmpty && settings.musicDriver != 'default') {
      setConfigValue('music_driver', settings.musicDriver);
    } else {
      removeConfigKey('music_driver');
    }
    final trimmedApiKey = settings.steamGridDbApiKey.trim();
    if (trimmedApiKey.isNotEmpty) {
      setConfigValue(
        'steamgriddb_api_key',
        trimmedApiKey,
        domain: 'stammvm',
      );
    } else {
      removeConfigKey('steamgriddb_api_key', domain: 'stammvm');
    }
    setConfigValue(
      'auto_fetch_artwork',
      settings.autoFetchArtwork ? 'true' : 'false',
      domain: 'stammvm',
    );
    flushConfig();
  }

  static String soundHardwareToDriver(String soundHardware) {
    return switch (soundHardware) {
      'MT-32' => 'mt32',
      'ADLIB' => 'adlib',
      'GM' => Platform.isWindows ? 'windows' : 'gm',
      _ => 'auto',
    };
  }

  static String resolveEffectiveMusicDriver(
    Game game,
    AppSettings globalSettings,
  ) {
    if (game.isFieldOverridden('soundHardware') ||
        game.soundHardware != 'AUTO') {
      return soundHardwareToDriver(game.soundHardware);
    }
    if (globalSettings.musicDriver.isNotEmpty &&
        globalSettings.musicDriver != 'default') {
      return globalSettings.musicDriver;
    }
    return 'auto';
  }

  /// Populates a native [StammVM_RuntimeSettings] struct combining [globalSettings]
  /// with any per-game [game] Spec Sticker overrides.
  static void populateRuntimeSettings({
    required StammVM_RuntimeSettings target,
    required ffi.Pointer<ffi.Char> musicDriverPtr,
    required Game game,
    required AppSettings globalSettings,
  }) {
    final videoFilter = game.videoFilter;
    final dialogue = game.isFieldOverridden('dialogueMode')
        ? game.dialogueMode
        : (globalSettings.subtitles ? 'VOICE + SUBS' : 'VOICE');
    final fullscreen = game.isFieldOverridden('windowOrTouchMode')
        ? game.windowOrTouchMode == 'FULLSCREEN'
        : globalSettings.fullscreen;

    target
      ..masterVolume = globalSettings.mute ? 0 : 256
      ..musicVolume = globalSettings.musicVolume.clamp(0, 256)
      ..sfxVolume = globalSettings.sfxVolume.clamp(0, 256)
      ..speechVolume = globalSettings.sfxVolume.clamp(0, 256)
      ..muteAll = globalSettings.mute
      ..subtitles = game.hasNoSpeech || dialogue != 'VOICE'
      ..speechMute = !game.hasNoSpeech && dialogue == 'SUBS'
      ..talkspeed = 60
      ..aspectRatioCorrection = videoFilter != 'STRETCH'
      ..fullscreen = fullscreen
      ..filtering = videoFilter == '4:3 CRT'
      ..stretchMode =
          videoFilter == 'STRETCH' ? 2 : (videoFilter == '4:3 CRT' ? 1 : 0)
      ..musicDriver = musicDriverPtr;
  }

  // ==========================================================================
  // Save Slot Enumeration (SaveFileManager / MetaEngine)
  // ==========================================================================

  List<SaveSlotEntry> listSavesForGame(
    Game game, {
    String? customConfigPath,
  }) {
    final bindings = _readyBindings(customConfigPath: customConfigPath);
    if (bindings == null) return const [];

    const maxSlots = 64;
    final cfgPathUtf8 =
        (customConfigPath != null && customConfigPath.isNotEmpty)
            ? customConfigPath.toNativeUtf8()
            : ffi.nullptr;
    final gameIdUtf8 = game.id.toNativeUtf8();
    final engineIdUtf8 = game.engineId.toNativeUtf8();
    final gamePathUtf8 = game.path.toNativeUtf8();
    final outSlots = calloc<StammVM_SaveSlotInfo>(maxSlots);

    try {
      final count = bindings.stammvm_list_saves(
        cfgPathUtf8.cast<ffi.Char>(),
        gameIdUtf8.cast<ffi.Char>(),
        engineIdUtf8.cast<ffi.Char>(),
        gamePathUtf8.cast<ffi.Char>(),
        outSlots,
        maxSlots,
      );
      final entries = <SaveSlotEntry>[];
      for (var i = 0; i < count; i++) {
        final item = (outSlots + i).ref;
        final slot = item.slot;
        final desc = readFixedCString(item.description, 256);
        final thumb = readFixedCString(item.thumbnailPath, 1024);
        Uint8List? bytes;
        if (thumb.isNotEmpty) {
          try {
            final thumbFile = File(thumb);
            if (thumbFile.existsSync()) {
              FileImage(thumbFile).evict().ignore();
              bytes = thumbFile.readAsBytesSync();
            }
          } catch (_) {}
        }
        entries.add(
          SaveSlotEntry(
            slot: slot,
            description: desc.isNotEmpty ? desc : 'Slot $slot',
            thumbnailPath: thumb.isNotEmpty ? thumb : null,
            thumbnailBytes: bytes,
          ),
        );
      }
      entries.sort((a, b) => a.slot.compareTo(b.slot));
      return entries;
    } finally {
      calloc.free(outSlots);
      calloc.free(gamePathUtf8);
      calloc.free(engineIdUtf8);
      calloc.free(gameIdUtf8);
      if (cfgPathUtf8 != ffi.nullptr) calloc.free(cfgPathUtf8);
    }
  }

  /// Queries engine-specific boolean GUI options for [game] directly via its C++ `MetaEngine`.
  List<ExtraGuiOption> getExtraGuiOptionsForGame(
    Game game, {
    String? customConfigPath,
  }) {
    final bindings = _readyBindings(customConfigPath: customConfigPath);
    if (bindings == null) return const [];

    const maxOptions = 32;
    final cfgPathUtf8 =
        (customConfigPath != null && customConfigPath.isNotEmpty)
            ? customConfigPath.toNativeUtf8()
            : ffi.nullptr;
    final targetIdUtf8 = game.id.toNativeUtf8();
    final engineIdUtf8 = game.engineId.toNativeUtf8();
    final gamePathUtf8 = game.path.toNativeUtf8();
    final outOptions = calloc<StammVM_ExtraGuiOption>(maxOptions);

    try {
      final count = bindings.stammvm_get_extra_gui_options(
        cfgPathUtf8.cast<ffi.Char>(),
        targetIdUtf8.cast<ffi.Char>(),
        engineIdUtf8.cast<ffi.Char>(),
        gamePathUtf8.cast<ffi.Char>(),
        outOptions,
        maxOptions,
      );
      final options = <ExtraGuiOption>[];
      for (var i = 0; i < count; i++) {
        final item = (outOptions + i).ref;
        final configKey = readFixedCString(item.configKey, 64);
        final label = readFixedCString(item.label, 256);
        if (configKey.isEmpty || label.isEmpty) continue;
        final tooltip = readFixedCString(item.tooltip, 512);
        options.add(
          ExtraGuiOption(
            configKey: configKey,
            label: label,
            tooltip: tooltip,
            defaultState: item.defaultState,
            value: item.currentValue,
            isOverridden: item.isOverridden,
            groupId: item.groupId,
            groupLeaderId: item.groupLeaderId,
          ),
        );
      }
      return options;
    } finally {
      calloc.free(outOptions);
      calloc.free(gamePathUtf8);
      calloc.free(engineIdUtf8);
      calloc.free(targetIdUtf8);
      if (cfgPathUtf8 != ffi.nullptr) calloc.free(cfgPathUtf8);
    }
  }
}
