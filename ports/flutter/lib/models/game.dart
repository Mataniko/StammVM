import 'dart:ui' show Color;

import 'extra_gui_option.dart';
export 'extra_gui_option.dart';

/// Represents a single saved-game snapshot for the stacked Polaroid resume deck,
/// ordered newest-first in [Game.saveSnapshots].
class GameSaveSnapshot {
  final int slot;
  final String label;
  final String? screenshotPath;
  final bool isAutosave;
  final DateTime? modifiedAt;

  const GameSaveSnapshot({
    required this.slot,
    required this.label,
    this.screenshotPath,
    this.isAutosave = false,
    this.modifiedAt,
  });

  /// Canonical ScummVM save filename label for the Polaroid caption (e.g. 'samnmax.s01').
  String filenameForGame(String gameId) =>
      '$gameId.s${slot.toString().padLeft(2, '0')}';

  factory GameSaveSnapshot.fromJson(Map<String, dynamic> json) {
    return GameSaveSnapshot(
      slot: json['slot'] as int? ?? 1,
      label: json['label'] as String? ?? 'SAVED STATE',
      screenshotPath: json['screenshotPath'] as String?,
      isAutosave: json['isAutosave'] as bool? ?? false,
      modifiedAt: json['modifiedAt'] != null
          ? DateTime.tryParse(json['modifiedAt'] as String)
          : null,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'slot': slot,
      'label': label,
      if (screenshotPath != null) 'screenshotPath': screenshotPath,
      'isAutosave': isAutosave,
      if (modifiedAt != null) 'modifiedAt': modifiedAt!.toIso8601String(),
    };
  }
}

class Game {
  final String id;
  final String engineId;
  final String title;
  final String path;
  final String platform;
  final String extra;
  final String guiOptions;
  final String? releaseYear;
  final String? developer;
  final String? lastPlayed;
  final bool isFavorite;
  final int? coverAccent;
  final String? tagline;
  final String? synopsis;
  final String? timePlayed;
  final bool isValid;
  final String? heroImagePath;
  final String? logoImagePath;
  final List<String> screenshotPaths;
  final String? boxArtPath;
  final String? saveSlotName;
  final String? saveScreenshotPath;
  final int? saveSlotIndex;
  final int? _latestSaveSlot;
  final List<GameSaveSnapshot> saveSnapshots;

  // Per-game quick option overrides (Printed Spec Sticker)
  final String videoFilter; // '4:3 PIXEL', '4:3 CRT', 'STRETCH'
  final String soundHardware; // 'AUTO', 'MT-32', 'ADLIB', 'GM'
  final String dialogueMode; // 'VOICE + SUBS', 'VOICE', 'SUBS'
  final String windowOrTouchMode; // 'WINDOWED'/'FULLSCREEN' or 'DIRECT'/'TRACKPAD'
  final Set<String> overriddenFields;
  final List<ExtraGuiOption> extraGuiOptions;

  const Game({
    required this.id,
    required this.engineId,
    required this.title,
    required this.path,
    this.platform = 'DOS',
    this.extra = '',
    this.guiOptions = '',
    this.releaseYear,
    this.developer,
    this.lastPlayed,
    this.isFavorite = false,
    this.coverAccent,
    this.tagline,
    this.synopsis,
    this.timePlayed,
    this.isValid = true,
    this.heroImagePath,
    this.logoImagePath,
    this.screenshotPaths = const [],
    this.boxArtPath,
    this.saveSlotName,
    this.saveScreenshotPath,
    this.saveSlotIndex,
    int? latestSaveSlot,
    this.saveSnapshots = const [],
    this.videoFilter = '4:3 PIXEL',
    this.soundHardware = 'AUTO',
    this.dialogueMode = 'VOICE + SUBS',
    this.windowOrTouchMode = 'WINDOWED',
    this.overriddenFields = const {},
    this.extraGuiOptions = const [],
  }) : _latestSaveSlot = latestSaveSlot;

  /// Most recent save slot number (if any save exists).
  int? get latestSaveSlot =>
      (saveSnapshots.isNotEmpty ? saveSnapshots.first.slot : null) ??
      _latestSaveSlot ??
      saveSlotIndex ??
      (hasSaveState ? effectiveSaveSlotIndex : null);

  /// True when the game has no voice acting (`GUIO_NOSPEECH` / `sndNoSpeech`, e.g. floppy non-talkie editions).
  bool get hasNoSpeech {
    final lowerGui = guiOptions.toLowerCase();
    final lowerId = id.toLowerCase();
    final upperExtra = extra.toUpperCase();
    return lowerGui.contains('sndnospeech') ||
        lowerGui.contains('guio_nospeech') ||
        lowerId == 'lure' ||
        lowerId.startsWith('lure-') ||
        (upperExtra.contains('VGA') && !upperExtra.contains('CD')) ||
        upperExtra.contains('FLOPPY');
  }

  /// True only when at least one save slot or save screenshot exists for this game.
  bool get hasSaveState =>
      saveSnapshots.isNotEmpty ||
      (saveSlotName != null && saveSlotName!.trim().isNotEmpty) ||
      (saveScreenshotPath != null && saveScreenshotPath!.trim().isNotEmpty);

  /// Ordered save snapshots (newest first) for the Polaroid stack, falling back to single-save fields.
  List<GameSaveSnapshot> get effectiveSaveSnapshots {
    if (saveSnapshots.isNotEmpty) return saveSnapshots;
    if (!hasSaveState) return const [];
    final slot = effectiveSaveSlotIndex;
    final label = (saveSlotName != null && saveSlotName!.trim().isNotEmpty)
        ? saveSlotName!
        : 'SLOT $slot · SAVED STATE';
    final upper = label.toUpperCase();
    return [
      GameSaveSnapshot(
        slot: slot,
        label: label,
        screenshotPath: saveScreenshotPath,
        isAutosave: slot == 0 ||
            upper.startsWith('AUTO ·') ||
            upper.contains('AUTOSAVE'),
      ),
    ];
  }

  /// Effective save slot number (defaults to 1 if parsed from saveSlotName or fallback).
  int get effectiveSaveSlotIndex {
    if (saveSnapshots.isNotEmpty) return saveSnapshots.first.slot;
    final explicitSlot = _latestSaveSlot ?? saveSlotIndex;
    if (explicitSlot != null && explicitSlot >= 0) return explicitSlot;
    if (saveSlotName != null) {
      final m = RegExp(r'SLOT\s+(\d+)', caseSensitive: false)
          .firstMatch(saveSlotName!);
      if (m != null) {
        final parsed = int.tryParse(m.group(1)!);
        if (parsed != null) return parsed;
      }
    }
    return 1;
  }

  /// Save filename label for the Polaroid caption (e.g. 'samnmax.s01').
  String get saveSlotFilename =>
      '$id.s${effectiveSaveSlotIndex.toString().padLeft(2, '0')}';

  /// Short slot badge for compact lists (e.g. 'SLOT 1').
  String get saveSlotBadge {
    if (!hasSaveState) return '';
    if (saveSlotName != null && saveSlotName!.contains('·')) {
      return saveSlotName!.split('·').first.trim().toUpperCase();
    }
    if (saveSlotName != null && saveSlotName!.trim().isNotEmpty) {
      return saveSlotName!.trim().toUpperCase();
    }
    return 'SLOT $effectiveSaveSlotIndex';
  }

  /// Strips trailing parenthetical metadata from description strings (e.g. 'Title (CD/DOS/English)').
  String get cleanTitle {
    final parenIdx = title.indexOf(' (');
    if (parenIdx > 0 && title.endsWith(')')) {
      return title.substring(0, parenIdx).trim();
    }
    return title;
  }

  /// Media format label for the Printed Spec Sticker header.
  String get mediaLabel {
    final upper = extra.toUpperCase();
    if (upper.contains('CD')) return 'CD-ROM';
    if (upper.contains('VGA')) return 'VGA';
    if (upper.contains('FLOPPY')) return 'FLOPPY';
    if (upper.isNotEmpty) return upper;
    return hasNoSpeech ? 'VGA' : 'CD-ROM';
  }

  /// Compact media format label for sidebar rows (e.g. 'CD', 'VGA', 'Floppy', 'Demo').
  String get shortMediaLabel {
    final upper = extra.toUpperCase();
    if (upper.contains('CD')) return 'CD';
    if (upper.contains('TALKIE')) return 'Talkie';
    if (upper.contains('FLOPPY')) return 'Floppy';
    if (upper.contains('VGA')) return 'VGA';
    if (upper.contains('EGA')) return 'EGA';
    if (upper.contains('DEMO')) return 'Demo';
    if (extra.isNotEmpty) {
      return extra.length > 10 ? extra.split(' ').first : extra;
    }
    return hasNoSpeech ? 'VGA' : 'CD';
  }

  /// Concise save count badge for library list rows (e.g. '1 SAVE', '2 SAVES').
  String get saveCountBadge {
    final count = effectiveSaveSnapshots.length;
    if (count <= 0) return '';
    return count == 1 ? '1 SAVE' : '$count SAVES';
  }

  /// Two-letter monogram for games without cover/icon art (e.g. 'LT' for Lure of the Temptress).
  String get monogram {
    final stopWords = {'of', 'the', 'a', 'an', 'in', 'on', 'and', '&', 'to'};
    final words = cleanTitle
        .split(RegExp(r'\s+'))
        .where((w) => w.isNotEmpty && !stopWords.contains(w.toLowerCase()))
        .toList();
    if (words.length >= 2) {
      return '${words[0][0]}${words[1][0]}'.toUpperCase();
    }
    if (words.length == 1 && words[0].length >= 2) {
      return words[0].substring(0, 2).toUpperCase();
    }
    return id.length >= 2 ? id.substring(0, 2).toUpperCase() : 'GM';
  }

  bool isFieldOverridden(String field) {
    if (overriddenFields.contains(field)) return true;
    if (field.startsWith('extra:')) {
      final key = field.substring('extra:'.length);
      for (final opt in extraGuiOptions) {
        if (opt.configKey == key) {
          return opt.isOverridden || opt.value != opt.defaultState;
        }
      }
      return false;
    }
    switch (field) {
      case 'videoFilter':
        return videoFilter != '4:3 PIXEL';
      case 'soundHardware':
        return soundHardware != 'AUTO';
      case 'dialogueMode':
        return !hasNoSpeech && dialogueMode != 'VOICE + SUBS';
      case 'windowOrTouchMode':
        return windowOrTouchMode != 'WINDOWED' && windowOrTouchMode != 'DIRECT';
      default:
        return false;
    }
  }

  /// Engines whose authentic original in-game control panel / journal / save-load
  /// menu is natively bound to `F5` without requiring an `original_gui` checkbox.
  static const Set<String> _f5NativeMenuEngines = {
    'sky',
    'queen',
    'gob',
    'lure',
    'touche',
    'cine',
    'cruise',
    'drascula',
    'parallaction',
    'teenagent',
    'tinsel',
    'toon',
    'sword1',
    'sword2',
    'mohawk',
    'ags',
  };

  /// True when the game exposes an original GUI / save-load menu option and it is enabled.
  bool get usesOriginalMenu {
    for (final opt in extraGuiOptions) {
      if (opt.isOriginalMenuOption) {
        return opt.value;
      }
    }
    return false;
  }

  /// Returns the hotkey (`keycode`, `ascii`, `label`) that opens this game's
  /// original in-game menu, or `null` when StammVM's overlay handles `F5`.
  ({int keycode, int ascii, String label})? get originalMenuShortcut {
    final hasToggle = extraGuiOptions.any((o) => o.isOriginalMenuOption);
    final lowerEngine = engineId.toLowerCase();
    if (hasToggle) {
      if (!usesOriginalMenu) return null;
      if (lowerEngine == 'agi') {
        return (keycode: 27, ascii: 27, label: 'Esc');
      }
      return (keycode: 286, ascii: 319, label: 'F5');
    }
    if (lowerEngine == 'grim') {
      return (keycode: 282, ascii: 315, label: 'F1');
    }
    if (_f5NativeMenuEngines.contains(lowerEngine)) {
      return (keycode: 286, ascii: 319, label: 'F5');
    }
    return null;
  }

  /// True when the game has an active original in-game menu via [originalMenuShortcut].
  bool get supportsOriginalInGameMenu => originalMenuShortcut != null;

  /// Evaluates ScummVM's `groupId` / `groupLeaderId` dependency rule for [opt].
  bool isExtraOptionEnabled(ExtraGuiOption opt) {
    if (opt.groupId == 0 || opt.groupLeaderId == opt.groupId) return true;
    for (final candidate in extraGuiOptions) {
      if (candidate.groupLeaderId == opt.groupId) {
        return candidate.value;
      }
    }
    return true;
  }

  /// Returns a copy of this [Game] with [configKey] updated to [nextValue] and marked overridden.
  Game updateExtraGuiOption(String configKey, bool nextValue) {
    final updatedExtra = extraGuiOptions
        .map(
          (opt) => opt.configKey == configKey
              ? opt.copyWith(value: nextValue, isOverridden: true)
              : opt,
        )
        .toList();
    return copyWith(
      extraGuiOptions: updatedExtra,
      overriddenFields: {...overriddenFields, 'extra:$configKey'},
    );
  }

  int get customOverrideCount {
    var count = 0;
    for (final f in const [
      'videoFilter',
      'soundHardware',
      'dialogueMode',
      'windowOrTouchMode',
    ]) {
      if (isFieldOverridden(f)) count++;
    }
    for (final opt in extraGuiOptions) {
      if (opt.isOverridden ||
          overriddenFields.contains('extra:${opt.configKey}') ||
          opt.value != opt.defaultState) {
        count++;
      }
    }
    return count;
  }

  bool get hasCustomOverrides => customOverrideCount > 0;

  Game resetCustomOverrides() {
    final isTouchMode =
        windowOrTouchMode == 'DIRECT' || windowOrTouchMode == 'TRACKPAD';
    final resetExtra = extraGuiOptions
        .map((o) => o.copyWith(value: o.defaultState, isOverridden: false))
        .toList();
    return copyWith(
      videoFilter: '4:3 PIXEL',
      soundHardware: 'AUTO',
      dialogueMode: 'VOICE + SUBS',
      windowOrTouchMode: isTouchMode ? 'DIRECT' : 'WINDOWED',
      overriddenFields: const {},
      extraGuiOptions: resetExtra,
    );
  }

  Game resetGameOverrides() => resetCustomOverrides();

  /// Deterministic vibrant Primary Box Color (`--box`) — never brown.
  Color get boxColor {
    final lower = id.toLowerCase();
    final baseId = lower.contains('-') ? lower.split('-').first : lower;
    if (baseId == 'samnmax' ||
        baseId == 'sammax' ||
        baseId == 'ft' ||
        lower.contains('samnmax') ||
        lower.contains('throttle')) {
      return const Color(0xFFFF6B00); // Vibrant Orange
    }
    if (baseId == 'tentacle' ||
        baseId == 'dott' ||
        lower.contains('tentacle')) {
      return const Color(0xFF9B30FF); // Vibrant Purple
    }
    if (baseId == 'sky' ||
        baseId == 'beneath' ||
        baseId == 'bass' ||
        lower.contains('sky') ||
        lower.contains('beneath')) {
      return const Color(0xFF00B8FF); // Electric Cyan
    }
    if (baseId == 'queen' || lower.contains('queen')) {
      return const Color(0xFFFFD000); // Golden Yellow
    }
    if (baseId == 'monkey2' ||
        baseId == 'kyra' ||
        baseId == 'kyra2' ||
        baseId == 'kyra3' ||
        lower.contains('monkey2') ||
        lower.contains('kyra')) {
      return const Color(0xFFFF3D7F); // Hot Magenta
    }
    if (baseId == 'monkey' ||
        baseId == 'monkey1' ||
        baseId == 'lure' ||
        lower.contains('monkey') ||
        lower.contains('lure')) {
      return const Color(0xFF1ED760); // Vibrant Emerald
    }
    if (baseId == 'grim' || lower.contains('grim')) {
      return const Color(0xFF16C9B4); // Tropical Teal
    }

    const fallbackPalette = <Color>[
      Color(0xFFFF6B00), // Vibrant Orange
      Color(0xFF9B30FF), // Vibrant Purple
      Color(0xFF00B8FF), // Electric Cyan
      Color(0xFFFFD000), // Golden Yellow
      Color(0xFF1ED760), // Vibrant Emerald
      Color(0xFFFF3D7F), // Hot Magenta
      Color(0xFF16C9B4), // Tropical Teal
    ];
    var hash = 0;
    for (final code in lower.codeUnits) {
      hash = (hash * 31 + code) & 0x7FFFFFFF;
    }
    return fallbackPalette[hash % fallbackPalette.length];
  }

  /// High-contrast Play button background color against [boxColor].
  Color get playButtonColor {
    if (boxColor == const Color(0xFF9B30FF) ||
        boxColor == const Color(0xFFFF3D7F)) {
      return const Color(0xFFFFE600); // Electric Yellow on Purple/Magenta
    }
    return const Color(0xFFE6192E); // Tactile Crimson
  }

  Color get playButtonTextColor {
    if (playButtonColor == const Color(0xFFFFE600)) {
      return const Color(0xFF121212);
    }
    return const Color(0xFFFFFFFF);
  }

  factory Game.fromJson(Map<String, dynamic> json) {
    return Game(
      id: json['id'] as String? ?? '',
      engineId: json['engineId'] as String? ?? '',
      title: json['title'] as String? ?? '',
      path: json['path'] as String? ?? '',
      platform: json['platform'] as String? ?? 'DOS',
      extra: json['extra'] as String? ?? '',
      guiOptions: json['guiOptions'] as String? ?? '',
      releaseYear: json['releaseYear'] as String?,
      developer: json['developer'] as String?,
      lastPlayed: json['lastPlayed'] as String?,
      isFavorite: json['isFavorite'] as bool? ?? false,
      coverAccent: json['coverAccent'] as int?,
      tagline: json['tagline'] as String?,
      synopsis: json['synopsis'] as String?,
      timePlayed: json['timePlayed'] as String?,
      isValid: json['isValid'] as bool? ?? true,
      heroImagePath: json['heroImagePath'] as String?,
      logoImagePath: json['logoImagePath'] as String?,
      screenshotPaths: (json['screenshotPaths'] as List<dynamic>?)
              ?.map((e) => e as String)
              .toList() ??
          const [],
      boxArtPath: json['boxArtPath'] as String?,
      saveSlotName: json['saveSlotName'] as String?,
      saveScreenshotPath: json['saveScreenshotPath'] as String?,
      saveSlotIndex: (json['saveSlotIndex'] ?? json['latestSaveSlot']) as int?,
      latestSaveSlot: (json['latestSaveSlot'] ?? json['saveSlotIndex']) as int?,
      saveSnapshots: (json['saveSnapshots'] as List<dynamic>?)
              ?.whereType<Map<String, dynamic>>()
              .map(GameSaveSnapshot.fromJson)
              .toList() ??
          const [],
      videoFilter: json['videoFilter'] as String? ?? '4:3 PIXEL',
      soundHardware: json['soundHardware'] as String? ?? 'AUTO',
      dialogueMode: json['dialogueMode'] as String? ?? 'VOICE + SUBS',
      windowOrTouchMode: json['windowOrTouchMode'] as String? ?? 'WINDOWED',
      overriddenFields: (json['overriddenFields'] as List<dynamic>?)
              ?.map((e) => e as String)
              .toSet() ??
          const {},
      extraGuiOptions: (json['extraGuiOptions'] as List<dynamic>?)
              ?.whereType<Map<String, dynamic>>()
              .map(ExtraGuiOption.fromJson)
              .toList() ??
          const [],
    );
  }

  Game copyWith({
    String? id,
    String? engineId,
    String? title,
    String? path,
    String? platform,
    String? extra,
    String? guiOptions,
    String? releaseYear,
    String? developer,
    String? lastPlayed,
    bool? isFavorite,
    int? coverAccent,
    String? tagline,
    String? synopsis,
    String? timePlayed,
    bool? isValid,
    String? heroImagePath,
    String? logoImagePath,
    List<String>? screenshotPaths,
    String? boxArtPath,
    String? saveSlotName,
    String? saveScreenshotPath,
    int? saveSlotIndex,
    int? latestSaveSlot,
    List<GameSaveSnapshot>? saveSnapshots,
    bool clearSaveState = false,
    String? videoFilter,
    String? soundHardware,
    String? dialogueMode,
    String? windowOrTouchMode,
    Set<String>? overriddenFields,
    List<ExtraGuiOption>? extraGuiOptions,
  }) {
    final resolvedSlot =
        latestSaveSlot ?? saveSlotIndex ?? _latestSaveSlot ?? this.saveSlotIndex;
    return Game(
      id: id ?? this.id,
      engineId: engineId ?? this.engineId,
      title: title ?? this.title,
      path: path ?? this.path,
      platform: platform ?? this.platform,
      extra: extra ?? this.extra,
      guiOptions: guiOptions ?? this.guiOptions,
      releaseYear: releaseYear ?? this.releaseYear,
      developer: developer ?? this.developer,
      lastPlayed: lastPlayed ?? this.lastPlayed,
      isFavorite: isFavorite ?? this.isFavorite,
      coverAccent: coverAccent ?? this.coverAccent,
      tagline: tagline ?? this.tagline,
      synopsis: synopsis ?? this.synopsis,
      timePlayed: timePlayed ?? this.timePlayed,
      isValid: isValid ?? this.isValid,
      heroImagePath: heroImagePath ?? this.heroImagePath,
      logoImagePath: logoImagePath ?? this.logoImagePath,
      screenshotPaths: screenshotPaths ?? this.screenshotPaths,
      boxArtPath: boxArtPath ?? this.boxArtPath,
      saveSlotName:
          clearSaveState ? null : (saveSlotName ?? this.saveSlotName),
      saveScreenshotPath: clearSaveState
          ? null
          : (saveScreenshotPath ?? this.saveScreenshotPath),
      saveSlotIndex: clearSaveState ? null : resolvedSlot,
      latestSaveSlot: clearSaveState ? null : resolvedSlot,
      saveSnapshots:
          clearSaveState ? const [] : (saveSnapshots ?? this.saveSnapshots),
      videoFilter: videoFilter ?? this.videoFilter,
      soundHardware: soundHardware ?? this.soundHardware,
      dialogueMode: dialogueMode ?? this.dialogueMode,
      windowOrTouchMode: windowOrTouchMode ?? this.windowOrTouchMode,
      overriddenFields: overriddenFields ?? this.overriddenFields,
      extraGuiOptions: extraGuiOptions ?? this.extraGuiOptions,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'engineId': engineId,
      'title': title,
      'path': path,
      'platform': platform,
      'extra': extra,
      'guiOptions': guiOptions,
      'releaseYear': releaseYear,
      'developer': developer,
      'lastPlayed': lastPlayed,
      'isFavorite': isFavorite,
      'coverAccent': coverAccent,
      'tagline': tagline,
      'synopsis': synopsis,
      'timePlayed': timePlayed,
      'isValid': isValid,
      'heroImagePath': heroImagePath,
      'logoImagePath': logoImagePath,
      'screenshotPaths': screenshotPaths,
      'boxArtPath': boxArtPath,
      'saveSlotName': saveSlotName,
      'saveScreenshotPath': saveScreenshotPath,
      'saveSlotIndex': saveSlotIndex,
      'latestSaveSlot': latestSaveSlot,
      'saveSnapshots': saveSnapshots.map((s) => s.toJson()).toList(),
      'videoFilter': videoFilter,
      'soundHardware': soundHardware,
      'dialogueMode': dialogueMode,
      'windowOrTouchMode': windowOrTouchMode,
      'overriddenFields': overriddenFields.toList(),
      'extraGuiOptions': extraGuiOptions.map((o) => o.toJson()).toList(),
    };
  }
}
