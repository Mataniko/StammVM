import 'dart:typed_data';

/// High-level save slot metadata returned from ScummVM's C++ `SaveFileManager` / `MetaEngine`.
class SaveSlotEntry {
  final int slot;
  final String description;
  final String? thumbnailPath;
  final Uint8List? thumbnailBytes;

  String? get screenshotPath => thumbnailPath;
  bool get isAutosave =>
      slot == 0 ||
      description.toLowerCase().contains('autosave') ||
      description.toLowerCase().contains('auto save');

  const SaveSlotEntry({
    required this.slot,
    required this.description,
    this.thumbnailPath,
    this.thumbnailBytes,
  });
}

/// Modal dialog request initiated by the running C++ engine (e.g. F5 `MainMenuDialog` or `SaveLoadChooser`).
enum EngineModalRequest {
  none,
  mainMenu,
  saveGame,
  loadGame,
}
