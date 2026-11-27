import 'dart:math' as math;

import 'package:flutter/material.dart';

/// ScummVM `Common::JoystickButton` integer constants (from `common/events.h`).
abstract final class ScummVmJoyButton {
  static const int a = 1;
  static const int b = 2;
  static const int x = 3;
  static const int y = 4;
  static const int dpadUp = 12;
  static const int dpadDown = 13;
  static const int dpadLeft = 14;
  static const int dpadRight = 15;
}

/// ScummVM `Common::JoystickAxis` integer constants (from `common/events.h`).
abstract final class ScummVmJoyAxis {
  static const int leftStickX = 0;
  static const int leftStickY = 1;
}

/// Translucent on-screen virtual gamepad overlay for mobile/touch play.
///
/// Modeled on ScummVM's Android `TouchControls`:
/// - **Bottom-left**: 136×136 circular 8-way virtual thumbstick / D-pad emitting
///   `JOYAXIS_MOTION` (axes 0 & 1), `DPAD_UP/DOWN/LEFT/RIGHT`, and optional
///   arrow-key fallbacks so both keymapper-based and raw-arrow-key engines respond.
/// - **Bottom-right**: Ergonomic diamond of translucent `A` (Confirm/Enter),
///   `B` (Cancel/Esc), `X` (Inventory/Tab), and `Y` (Use/Space) buttons emitting
///   `JOYBUTTON_DOWN`/`UP`.
class MobileGamepadOverlay extends StatefulWidget {
  final Color accentColor;
  final bool emitArrowKeyFallback;
  final void Function(int button, {required bool down}) onGamepadButton;
  final void Function(int axis, int value) onGamepadAxis;
  final void Function({
    required bool down,
    required int keycode,
    int ascii,
  })? onKeyFallback;

  const MobileGamepadOverlay({
    super.key,
    required this.accentColor,
    this.emitArrowKeyFallback = true,
    required this.onGamepadButton,
    required this.onGamepadAxis,
    this.onKeyFallback,
  });

  @override
  State<MobileGamepadOverlay> createState() => _MobileGamepadOverlayState();
}

class _MobileGamepadOverlayState extends State<MobileGamepadOverlay> {
  static const double _padSize = 136.0;
  static const double _maxThumbOffset = 44.0;
  static const double _deadzoneRatio = 0.22;
  static const double _sqrt3 = 1.7320508075688772;

  int? _dpadPointerId;
  Offset _thumbOffset = Offset.zero;
  int _dpadMask = 0; // bit 0=Up, 1=Right, 2=Down, 3=Left

  final Set<int> _pressedFaceButtons = <int>{};
  final Map<int, int> _facePointerToButton = <int, int>{};

  @override
  void dispose() {
    _releaseAllInputs();
    super.dispose();
  }

  void _releaseAllInputs() {
    if (_dpadMask != 0) {
      _applyDpadMask(0);
    }
    if (_dpadPointerId != null) {
      widget.onGamepadAxis(ScummVmJoyAxis.leftStickX, 0);
      widget.onGamepadAxis(ScummVmJoyAxis.leftStickY, 0);
      _dpadPointerId = null;
    }
    for (final btn in _pressedFaceButtons.toList()) {
      widget.onGamepadButton(btn, down: false);
    }
    _pressedFaceButtons.clear();
    _facePointerToButton.clear();
  }

  void _updateStickFromLocalPos(Offset localPos) {
    const center = Offset(_padSize / 2, _padSize / 2);
    final rawDelta = localPos - center;
    final dist = rawDelta.distance;
    final clampedOffset = dist > _maxThumbOffset && dist > 0
        ? Offset(
            rawDelta.dx / dist * _maxThumbOffset,
            rawDelta.dy / dist * _maxThumbOffset,
          )
        : rawDelta;

    final normX = (clampedOffset.dx / _maxThumbOffset).clamp(-1.0, 1.0);
    final normY = (clampedOffset.dy / _maxThumbOffset).clamp(-1.0, 1.0);
    final normDist = math.sqrt(normX * normX + normY * normY);

    if (normDist < _deadzoneRatio) {
      widget.onGamepadAxis(ScummVmJoyAxis.leftStickX, 0);
      widget.onGamepadAxis(ScummVmJoyAxis.leftStickY, 0);
      _applyDpadMask(0);
    } else {
      widget.onGamepadAxis(
        ScummVmJoyAxis.leftStickX,
        (normX * 32767).round().clamp(-32768, 32767),
      );
      widget.onGamepadAxis(
        ScummVmJoyAxis.leftStickY,
        (normY * 32767).round().clamp(-32768, 32767),
      );

      // 8-way angular sector mapping matching ScummVM Android TouchControls
      final adx = normX.abs();
      final ady = normY.abs();
      int nextMask = 0;
      if (ady <= adx * _sqrt3) {
        nextMask |= normX < 0 ? 8 : 2; // Left or Right
      }
      if (ady >= adx / _sqrt3) {
        nextMask |= normY < 0 ? 1 : 4; // Up or Down
      }
      _applyDpadMask(nextMask);
    }

    setState(() => _thumbOffset = clampedOffset);
  }

  void _applyDpadMask(int nextMask) {
    if (nextMask == _dpadMask) return;
    const dirs = [
      (bit: 1, joyBtn: ScummVmJoyButton.dpadUp, keycode: 273),
      (bit: 2, joyBtn: ScummVmJoyButton.dpadRight, keycode: 275),
      (bit: 4, joyBtn: ScummVmJoyButton.dpadDown, keycode: 274),
      (bit: 8, joyBtn: ScummVmJoyButton.dpadLeft, keycode: 276),
    ];

    final diff = nextMask ^ _dpadMask;
    // Release old directions first
    for (final d in dirs) {
      if ((diff & d.bit) != 0 && (_dpadMask & d.bit) != 0) {
        widget.onGamepadButton(d.joyBtn, down: false);
        if (widget.emitArrowKeyFallback) {
          widget.onKeyFallback?.call(down: false, keycode: d.keycode, ascii: 0);
        }
      }
    }
    // Press new directions
    for (final d in dirs) {
      if ((diff & d.bit) != 0 && (nextMask & d.bit) != 0) {
        widget.onGamepadButton(d.joyBtn, down: true);
        if (widget.emitArrowKeyFallback) {
          widget.onKeyFallback?.call(down: true, keycode: d.keycode, ascii: 0);
        }
      }
    }
    _dpadMask = nextMask;
  }

  void _resetStick() {
    _dpadPointerId = null;
    widget.onGamepadAxis(ScummVmJoyAxis.leftStickX, 0);
    widget.onGamepadAxis(ScummVmJoyAxis.leftStickY, 0);
    _applyDpadMask(0);
    if (mounted) {
      setState(() => _thumbOffset = Offset.zero);
    }
  }

  void _pressFaceButton(int pointerId, int joyButton) {
    _facePointerToButton[pointerId] = joyButton;
    if (_pressedFaceButtons.add(joyButton)) {
      widget.onGamepadButton(joyButton, down: true);
      setState(() {});
    }
  }

  void _releaseFacePointer(int pointerId) {
    final btn = _facePointerToButton.remove(pointerId);
    if (btn == null) return;
    final stillHeldByAnother = _facePointerToButton.values.contains(btn);
    if (!stillHeldByAnother && _pressedFaceButtons.remove(btn)) {
      widget.onGamepadButton(btn, down: false);
      if (mounted) setState(() {});
    }
  }

  @override
  Widget build(BuildContext context) {
    return Positioned.fill(
      child: SafeArea(
        child: Stack(
          children: [
            // Bottom-left: 136x136 8-way virtual thumbstick / D-pad
            Positioned(
              left: 16,
              bottom: 16,
              child: Semantics(
                label: 'Virtual directional pad',
                child: Listener(
                  key: const ValueKey('mobile_gamepad_dpad'),
                  behavior: HitTestBehavior.opaque,
                  onPointerDown: (event) {
                    if (_dpadPointerId != null) return;
                    _dpadPointerId = event.pointer;
                    _updateStickFromLocalPos(event.localPosition);
                  },
                  onPointerMove: (event) {
                    if (event.pointer != _dpadPointerId) return;
                    _updateStickFromLocalPos(event.localPosition);
                  },
                  onPointerUp: (event) {
                    if (event.pointer != _dpadPointerId) return;
                    _resetStick();
                  },
                  onPointerCancel: (event) {
                    if (event.pointer != _dpadPointerId) return;
                    _resetStick();
                  },
                  child: SizedBox(
                    width: _padSize,
                    height: _padSize,
                    child: CustomPaint(
                      painter: _VirtualThumbstickPainter(
                        thumbOffset: _thumbOffset,
                        activeMask: _dpadMask,
                        accentColor: widget.accentColor,
                      ),
                    ),
                  ),
                ),
              ),
            ),

            // Bottom-right: Ergonomic A / B / X / Y diamond
            Positioned(
              right: 16,
              bottom: 16,
              child: SizedBox(
                key: const ValueKey('mobile_gamepad_buttons'),
                width: 144,
                height: 144,
                child: Stack(
                  children: [
                    // Top: Y (Use / Space)
                    Positioned(
                      top: 0,
                      left: 48,
                      child: _buildFaceButton(
                        key: const ValueKey('gamepad_btn_y'),
                        label: 'Y',
                        semanticLabel: 'Y button — Use',
                        joyButton: ScummVmJoyButton.y,
                      ),
                    ),
                    // Right: B (Cancel / Esc)
                    Positioned(
                      top: 48,
                      right: 0,
                      child: _buildFaceButton(
                        key: const ValueKey('gamepad_btn_b'),
                        label: 'B',
                        semanticLabel: 'B button — Cancel',
                        joyButton: ScummVmJoyButton.b,
                      ),
                    ),
                    // Bottom: A (Confirm / Enter)
                    Positioned(
                      bottom: 0,
                      left: 48,
                      child: _buildFaceButton(
                        key: const ValueKey('gamepad_btn_a'),
                        label: 'A',
                        semanticLabel: 'A button — Confirm',
                        joyButton: ScummVmJoyButton.a,
                      ),
                    ),
                    // Left: X (Inventory / Tab)
                    Positioned(
                      top: 48,
                      left: 0,
                      child: _buildFaceButton(
                        key: const ValueKey('gamepad_btn_x'),
                        label: 'X',
                        semanticLabel: 'X button — Inventory',
                        joyButton: ScummVmJoyButton.x,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildFaceButton({
    required Key key,
    required String label,
    required String semanticLabel,
    required int joyButton,
  }) {
    final isPressed = _pressedFaceButtons.contains(joyButton);
    return Semantics(
      button: true,
      label: semanticLabel,
      child: Listener(
        key: key,
        behavior: HitTestBehavior.opaque,
        onPointerDown: (e) => _pressFaceButton(e.pointer, joyButton),
        onPointerUp: (e) => _releaseFacePointer(e.pointer),
        onPointerCancel: (e) => _releaseFacePointer(e.pointer),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 70),
          width: 48,
          height: 48,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: isPressed
                ? widget.accentColor.withValues(alpha: 0.78)
                : const Color(0x88121212),
            border: Border.all(
              color: isPressed
                  ? const Color(0xFFFFFFFF)
                  : const Color(0x88FFFFFF),
              width: isPressed ? 2.2 : 1.5,
            ),
          ),
          alignment: Alignment.center,
          child: Text(
            label,
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w900,
              color: isPressed
                  ? const Color(0xFF121212)
                  : const Color(0xE6FFFFFF),
            ),
          ),
        ),
      ),
    );
  }
}

class _VirtualThumbstickPainter extends CustomPainter {
  final Offset thumbOffset;
  final int activeMask;
  final Color accentColor;

  const _VirtualThumbstickPainter({
    required this.thumbOffset,
    required this.activeMask,
    required this.accentColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final outerRadius = size.width / 2 - 2;

    // Outer translucent disc
    final bgPaint = Paint()..color = const Color(0x66121212);
    canvas.drawCircle(center, outerRadius, bgPaint);

    // Outer ring
    final ringPaint = Paint()
      ..color = activeMask != 0
          ? accentColor.withValues(alpha: 0.75)
          : const Color(0x66FFFFFF)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.0;
    canvas.drawCircle(center, outerRadius, ringPaint);

    // Subtle 4-way directional ticks
    _drawChevron(canvas, center + Offset(0, -outerRadius + 14), 0, (activeMask & 1) != 0);
    _drawChevron(canvas, center + Offset(outerRadius - 14, 0), math.pi / 2, (activeMask & 2) != 0);
    _drawChevron(canvas, center + Offset(0, outerRadius - 14), math.pi, (activeMask & 4) != 0);
    _drawChevron(canvas, center + Offset(-outerRadius + 14, 0), -math.pi / 2, (activeMask & 8) != 0);

    // Thumbstick nub
    final nubCenter = center + thumbOffset;
    final nubFill = Paint()
      ..color = activeMask != 0
          ? accentColor.withValues(alpha: 0.85)
          : const Color(0x99FFFFFF);
    canvas.drawCircle(nubCenter, 22, nubFill);

    final nubBorder = Paint()
      ..color = const Color(0xCC121212)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.0;
    canvas.drawCircle(nubCenter, 22, nubBorder);
  }

  void _drawChevron(Canvas canvas, Offset pos, double angle, bool active) {
    canvas.save();
    canvas.translate(pos.dx, pos.dy);
    canvas.rotate(angle);
    final path = Path()
      ..moveTo(0, -5)
      ..lineTo(5, 3)
      ..lineTo(-5, 3)
      ..close();
    final paint = Paint()
      ..color = active ? accentColor : const Color(0x66FFFFFF)
      ..style = PaintingStyle.fill;
    canvas.drawPath(path, paint);
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _VirtualThumbstickPainter oldDelegate) {
    return oldDelegate.thumbOffset != thumbOffset ||
        oldDelegate.activeMask != activeMask ||
        oldDelegate.accentColor != accentColor;
  }
}
