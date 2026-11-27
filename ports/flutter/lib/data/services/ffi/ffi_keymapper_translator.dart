import 'package:flutter/services.dart';

/// Translated ScummVM keyboard input payload ready for `StammVM_InputEvent`.
class ScummVmKeyInput {
  final bool down;
  final int keycode;
  final int ascii;
  final int modifiers;

  const ScummVmKeyInput({
    required this.down,
    required this.keycode,
    this.ascii = 0,
    this.modifiers = 0,
  });
}

/// Stateless keyboard translator mapping Flutter [KeyEvent] / [LogicalKeyboardKey]
/// and [HardwareKeyboard] modifier state into ScummVM keycode, ASCII, and modifier bitmasks.
class FfiKeymapperTranslator {
  const FfiKeymapperTranslator._();

  /// ScummVM modifier bitmask flags (`StammVM_InputEvent.modifiers`).
  static const int modShift = 1;
  static const int modCtrl = 2;
  static const int modAlt = 4;

  /// Reads active Shift / Ctrl / Alt bitmask flags from [HardwareKeyboard].
  static int readHardwareModifiers([HardwareKeyboard? keyboard]) {
    final kb = keyboard ?? HardwareKeyboard.instance;
    var modifiers = 0;
    if (kb.isShiftPressed) modifiers |= modShift;
    if (kb.isControlPressed) modifiers |= modCtrl;
    if (kb.isAltPressed) modifiers |= modAlt;
    return modifiers;
  }

  /// Translates a Flutter [KeyEvent] into a [ScummVmKeyInput], or `null` if unmapped.
  static ScummVmKeyInput? translateKeyEvent(
    KeyEvent event, {
    HardwareKeyboard? keyboard,
  }) {
    final isDown = event is KeyDownEvent || event is KeyRepeatEvent;
    final isUp = event is KeyUpEvent;
    if (!isDown && !isUp) return null;

    final modifiers = readHardwareModifiers(keyboard);
    final mapped = mapLogicalKey(
      event.logicalKey,
      character: event.character,
      modifiers: modifiers,
    );
    if (mapped == null) return null;

    return ScummVmKeyInput(
      down: isDown,
      keycode: mapped.keycode,
      ascii: mapped.ascii,
      modifiers: modifiers,
    );
  }

  /// Maps a [LogicalKeyboardKey] and optional printable [character] to ScummVM `(keycode, ascii)`.
  static ({int keycode, int ascii})? mapLogicalKey(
    LogicalKeyboardKey key, {
    String? character,
    int modifiers = 0,
  }) {
    if (key == LogicalKeyboardKey.escape) return (keycode: 27, ascii: 27);
    if (key == LogicalKeyboardKey.enter ||
        key == LogicalKeyboardKey.numpadEnter) {
      return (keycode: 13, ascii: 13);
    }
    if (key == LogicalKeyboardKey.space) return (keycode: 32, ascii: 32);
    if (key == LogicalKeyboardKey.backspace) return (keycode: 8, ascii: 8);
    if (key == LogicalKeyboardKey.tab) return (keycode: 9, ascii: 9);
    if (key == LogicalKeyboardKey.delete) return (keycode: 127, ascii: 127);

    // Navigation keys (ScummVM KEYCODE_UP = 273 .. KEYCODE_PAGEDOWN = 281)
    if (key == LogicalKeyboardKey.arrowUp) return (keycode: 273, ascii: 0);
    if (key == LogicalKeyboardKey.arrowDown) return (keycode: 274, ascii: 0);
    if (key == LogicalKeyboardKey.arrowRight) return (keycode: 275, ascii: 0);
    if (key == LogicalKeyboardKey.arrowLeft) return (keycode: 276, ascii: 0);
    if (key == LogicalKeyboardKey.insert) return (keycode: 277, ascii: 0);
    if (key == LogicalKeyboardKey.home) return (keycode: 278, ascii: 0);
    if (key == LogicalKeyboardKey.end) return (keycode: 279, ascii: 0);
    if (key == LogicalKeyboardKey.pageUp) return (keycode: 280, ascii: 0);
    if (key == LogicalKeyboardKey.pageDown) return (keycode: 281, ascii: 0);

    // Function keys (ScummVM KEYCODE_F1 = 282 .. KEYCODE_F12 = 293,
    // ASCII_F1 = 315 .. ASCII_F12 = 326 when no Ctrl/Alt modifier is held).
    final hasCtrlOrAlt = (modifiers & (modCtrl | modAlt)) != 0;
    if (key == LogicalKeyboardKey.f1) {
      return (keycode: 282, ascii: hasCtrlOrAlt ? 0 : 315);
    }
    if (key == LogicalKeyboardKey.f2) {
      return (keycode: 283, ascii: hasCtrlOrAlt ? 0 : 316);
    }
    if (key == LogicalKeyboardKey.f3) {
      return (keycode: 284, ascii: hasCtrlOrAlt ? 0 : 317);
    }
    if (key == LogicalKeyboardKey.f4) {
      return (keycode: 285, ascii: hasCtrlOrAlt ? 0 : 318);
    }
    if (key == LogicalKeyboardKey.f5) {
      return (keycode: 286, ascii: hasCtrlOrAlt ? 0 : 319);
    }
    if (key == LogicalKeyboardKey.f6) {
      return (keycode: 287, ascii: hasCtrlOrAlt ? 0 : 320);
    }
    if (key == LogicalKeyboardKey.f7) {
      return (keycode: 288, ascii: hasCtrlOrAlt ? 0 : 321);
    }
    if (key == LogicalKeyboardKey.f8) {
      return (keycode: 289, ascii: hasCtrlOrAlt ? 0 : 322);
    }
    if (key == LogicalKeyboardKey.f9) {
      return (keycode: 290, ascii: hasCtrlOrAlt ? 0 : 323);
    }
    if (key == LogicalKeyboardKey.f10) {
      return (keycode: 291, ascii: hasCtrlOrAlt ? 0 : 324);
    }
    if (key == LogicalKeyboardKey.f11) {
      return (keycode: 292, ascii: hasCtrlOrAlt ? 0 : 325);
    }
    if (key == LogicalKeyboardKey.f12) {
      return (keycode: 293, ascii: hasCtrlOrAlt ? 0 : 326);
    }

    if (character != null && character.isNotEmpty) {
      final code = character.codeUnitAt(0);
      return (keycode: _toLowerCaseAscii(code), ascii: code);
    }

    final label = key.keyLabel;
    if (label.length == 1) {
      final code = label.toLowerCase().codeUnitAt(0);
      return (keycode: code, ascii: code);
    }
    return null;
  }

  static int _toLowerCaseAscii(int code) {
    if (code >= 65 && code <= 90) {
      return code + 32;
    }
    return code;
  }
}
