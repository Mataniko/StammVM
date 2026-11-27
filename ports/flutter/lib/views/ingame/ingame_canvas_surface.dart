import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';

import 'crt_scanline_painter.dart';

/// Interactive in-game video surface responsible for:
/// - Aspect-ratio framing (`4:3 PIXEL` / `4:3 CRT` -> `AspectRatio(4.0 / 3.0)`
///   pillarboxed/letterboxed vs `STRETCH` edge-to-edge fill).
/// - Rendering decoded RGBA engine frames via [RawImage] plus optional
///   [CrtScanlinePainter] overlay in `4:3 CRT` mode.
/// - Hiding the host OS cursor while the engine renders its own cursor, and
///   restoring [SystemMouseCursors.basic] when the F5 pause overlay is open.
/// - Translating desktop pointer hover/down/move/up/wheel and mobile `DIRECT`
///   vs relative `TRACKPAD` touch input into game-space coordinates.
class InGameCanvasSurface extends StatefulWidget {
  final ui.Image? frameImage;
  final int frameWidth;
  final int frameHeight;
  final String videoFilter;
  final bool isOverlayOpen;
  final bool isTrackpadMode;
  final String gameCleanTitle;
  final Color accentColor;
  final VoidCallback onRequestKeyboardFocus;
  final void Function(int x, int y) onMouseMove;
  final void Function({
    required bool down,
    required int x,
    required int y,
    required int button,
  }) onMouseButton;
  final ValueChanged<int> onMouseWheel;

  const InGameCanvasSurface({
    super.key,
    required this.frameImage,
    required this.frameWidth,
    required this.frameHeight,
    required this.videoFilter,
    required this.isOverlayOpen,
    required this.isTrackpadMode,
    required this.gameCleanTitle,
    required this.accentColor,
    required this.onRequestKeyboardFocus,
    required this.onMouseMove,
    required this.onMouseButton,
    required this.onMouseWheel,
  });

  @override
  State<InGameCanvasSurface> createState() => _InGameCanvasSurfaceState();
}

class _InGameCanvasSurfaceState extends State<InGameCanvasSurface> {
  static const double _dragThresholdPx = 8.0;
  static const int _tapMaxDurationMs = 240;
  static const int _doubleTapWindowMs = 280;

  final GlobalKey _viewportKey = GlobalKey();

  // Relative trackpad cursor & gesture state (for TRACKPAD touch mode)
  double _virtualCursorX = 160.0;
  double _virtualCursorY = 100.0;
  int _lastPressedMouseButton = 1;
  final Map<int, Offset> _activePointers = <int, Offset>{};
  Offset? _pointerDownPos;
  DateTime? _pointerDownTime;
  bool _hasDragged = false;
  bool _isDraggingWithButton = false;
  bool _pendingDoubleTapDrag = false;
  DateTime? _lastTapUpTime;
  int _maxSimultaneousPointers = 0;
  bool _hadMultiTouch = false;

  void _emitQuickClick({required int button}) {
    final cx = _virtualCursorX.round();
    final cy = _virtualCursorY.round();
    widget.onMouseMove(cx, cy);
    widget.onMouseButton(down: true, x: cx, y: cy, button: button);
    Future<void>.delayed(const Duration(milliseconds: 45), () {
      if (!mounted) return;
      widget.onMouseButton(down: false, x: cx, y: cy, button: button);
    });
  }

  void _resetTrackpadGestureState() {
    _pointerDownPos = null;
    _pointerDownTime = null;
    _hasDragged = false;
    _pendingDoubleTapDrag = false;
    _maxSimultaneousPointers = 0;
    _hadMultiTouch = false;
  }

  void _handleTrackpadPointerDown(PointerDownEvent event) {
    _activePointers[event.pointer] = event.localPosition;
    _maxSimultaneousPointers =
        math.max(_maxSimultaneousPointers, _activePointers.length);

    if (_activePointers.length == 1) {
      final now = DateTime.now();
      _pointerDownPos = event.localPosition;
      _pointerDownTime = now;
      _hasDragged = false;
      _hadMultiTouch = false;
      _maxSimultaneousPointers = 1;
      _pendingDoubleTapDrag = _lastTapUpTime != null &&
          now.difference(_lastTapUpTime!).inMilliseconds <= _doubleTapWindowMs;
    } else {
      _hadMultiTouch = true;
      _pendingDoubleTapDrag = false;
      if (_isDraggingWithButton) {
        _isDraggingWithButton = false;
        widget.onMouseButton(
          down: false,
          x: _virtualCursorX.round(),
          y: _virtualCursorY.round(),
          button: 1,
        );
      }
    }
  }

  void _handleTrackpadPointerMove(
    PointerMoveEvent event,
    int frameW,
    int frameH,
  ) {
    _activePointers[event.pointer] = event.localPosition;

    if (_activePointers.length == 1) {
      if (!_hasDragged &&
          _pointerDownPos != null &&
          (event.localPosition - _pointerDownPos!).distance >
              _dragThresholdPx) {
        _hasDragged = true;
        if (_pendingDoubleTapDrag && !_isDraggingWithButton) {
          _isDraggingWithButton = true;
          _pendingDoubleTapDrag = false;
          widget.onMouseButton(
            down: true,
            x: _virtualCursorX.round(),
            y: _virtualCursorY.round(),
            button: 1,
          );
        }
      }
      if (_hasDragged) {
        _virtualCursorX = (_virtualCursorX + event.delta.dx * 0.75)
            .clamp(0.0, (frameW - 1).toDouble());
        _virtualCursorY = (_virtualCursorY + event.delta.dy * 0.75)
            .clamp(0.0, (frameH - 1).toDouble());
        widget.onMouseMove(
          _virtualCursorX.round(),
          _virtualCursorY.round(),
        );
      }
    } else if (_activePointers.length >= 2) {
      if (_pointerDownPos != null &&
          (event.localPosition - _pointerDownPos!).distance >
              _dragThresholdPx * 2) {
        _hasDragged = true;
      }
    }
  }

  void _handleTrackpadPointerUp(PointerUpEvent event) {
    _activePointers.remove(event.pointer);
    if (_activePointers.isNotEmpty) return;

    if (_isDraggingWithButton) {
      _isDraggingWithButton = false;
      widget.onMouseButton(
        down: false,
        x: _virtualCursorX.round(),
        y: _virtualCursorY.round(),
        button: 1,
      );
      _lastTapUpTime = null;
    } else if (!_hasDragged && _pointerDownTime != null) {
      final elapsedMs =
          DateTime.now().difference(_pointerDownTime!).inMilliseconds;
      if (elapsedMs < _tapMaxDurationMs) {
        if (_hadMultiTouch && _maxSimultaneousPointers == 2) {
          _emitQuickClick(button: 2);
          _lastTapUpTime = null;
        } else if (!_hadMultiTouch && _maxSimultaneousPointers == 1) {
          _emitQuickClick(button: 1);
          _lastTapUpTime = DateTime.now();
        }
      }
    }
    _resetTrackpadGestureState();
  }

  void _handleTrackpadPointerCancel(PointerCancelEvent event) {
    _activePointers.remove(event.pointer);
    if (_activePointers.isEmpty) {
      if (_isDraggingWithButton) {
        _isDraggingWithButton = false;
        widget.onMouseButton(
          down: false,
          x: _virtualCursorX.round(),
          y: _virtualCursorY.round(),
          button: 1,
        );
      }
      _resetTrackpadGestureState();
    }
  }

  ({int x, int y}) _mapLocalToGameCoords(Offset localPos, Size canvasSize) {
    if (canvasSize.width <= 0 || canvasSize.height <= 0) {
      return (x: 0, y: 0);
    }
    final frameW = widget.frameWidth > 0 ? widget.frameWidth : 320;
    final frameH = widget.frameHeight > 0 ? widget.frameHeight : 200;
    final gx = ((localPos.dx / canvasSize.width) * frameW)
        .round()
        .clamp(0, frameW - 1);
    final gy = ((localPos.dy / canvasSize.height) * frameH)
        .round()
        .clamp(0, frameH - 1);
    return (x: gx, y: gy);
  }

  @override
  Widget build(BuildContext context) {
    final isStretch = widget.videoFilter == 'STRETCH';
    final isCrt = widget.videoFilter == '4:3 CRT';
    final frameW = widget.frameWidth > 0 ? widget.frameWidth : 320;
    final frameH = widget.frameHeight > 0 ? widget.frameHeight : 200;

    final gameView = isStretch
        ? SizedBox.expand(child: _buildInteractiveCanvas(isCrt: isCrt))
        : Center(
            child: AspectRatio(
              aspectRatio: 4.0 / 3.0,
              child: SizedBox.expand(
                child: _buildInteractiveCanvas(isCrt: isCrt),
              ),
            ),
          );

    if (!widget.isTrackpadMode) {
      return gameView;
    }

    // In TRACKPAD / drag mode, allow dragging & tapping ANYWHERE on the screen
    // (including black letterbox/pillarbox regions) to steer the virtual cursor.
    return Listener(
      behavior: HitTestBehavior.opaque,
      onPointerDown: (PointerDownEvent event) {
        widget.onRequestKeyboardFocus();
        if (widget.isOverlayOpen) return;
        _handleTrackpadPointerDown(event);
      },
      onPointerMove: (PointerMoveEvent event) {
        if (widget.isOverlayOpen) return;
        _handleTrackpadPointerMove(event, frameW, frameH);
      },
      onPointerUp: (PointerUpEvent event) {
        if (widget.isOverlayOpen) return;
        _handleTrackpadPointerUp(event);
      },
      onPointerCancel: (PointerCancelEvent event) {
        _handleTrackpadPointerCancel(event);
      },
      child: SizedBox.expand(child: gameView),
    );
  }

  Widget _buildInteractiveCanvas({required bool isCrt}) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final canvasSize = Size(constraints.maxWidth, constraints.maxHeight);

        return MouseRegion(
          cursor: widget.isOverlayOpen
              ? SystemMouseCursors.basic
              : SystemMouseCursors.none,
          child: Listener(
            behavior: HitTestBehavior.opaque,
            onPointerHover: (PointerHoverEvent event) {
              if (widget.isOverlayOpen) return;
              final pt = _mapLocalToGameCoords(event.localPosition, canvasSize);
              widget.onMouseMove(pt.x, pt.y);
            },
            onPointerDown: (PointerDownEvent event) {
              if (widget.isTrackpadMode) return;
              widget.onRequestKeyboardFocus();
              if (widget.isOverlayOpen) return;

              int btn = 1;
              if ((event.buttons & kSecondaryMouseButton) != 0) {
                btn = 2;
              } else if ((event.buttons & kMiddleMouseButton) != 0) {
                btn = 4;
              }
              _lastPressedMouseButton = btn;

              final pt =
                  _mapLocalToGameCoords(event.localPosition, canvasSize);
              widget.onMouseMove(pt.x, pt.y);
              widget.onMouseButton(
                down: true,
                x: pt.x,
                y: pt.y,
                button: btn,
              );
            },
            onPointerMove: (PointerMoveEvent event) {
              if (widget.isTrackpadMode || widget.isOverlayOpen) return;
              final pt =
                  _mapLocalToGameCoords(event.localPosition, canvasSize);
              widget.onMouseMove(pt.x, pt.y);
            },
            onPointerUp: (PointerUpEvent event) {
              if (widget.isTrackpadMode) return;
              if (widget.isOverlayOpen) return;
              final btn = _lastPressedMouseButton;
              _lastPressedMouseButton = 1;
              final pt =
                  _mapLocalToGameCoords(event.localPosition, canvasSize);
              widget.onMouseButton(
                down: false,
                x: pt.x,
                y: pt.y,
                button: btn,
              );
            },
            onPointerCancel: (PointerCancelEvent event) {},
            onPointerSignal: (PointerSignalEvent event) {
              if (widget.isOverlayOpen) return;
              if (event is PointerScrollEvent) {
                widget.onMouseWheel(
                  event.scrollDelta.dy < 0 ? 1 : -1,
                );
              }
            },
            child: Stack(
              key: _viewportKey,
              fit: StackFit.expand,
              children: [
                if (widget.frameImage != null)
                  RawImage(
                    image: widget.frameImage,
                    fit: BoxFit.fill,
                    filterQuality:
                        isCrt ? FilterQuality.low : FilterQuality.none,
                  )
                else
                  Container(
                    color: const Color(0xFF0A0A0A),
                    child: Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          SizedBox(
                            width: 28,
                            height: 28,
                            child: CircularProgressIndicator(
                              strokeWidth: 3,
                              color: widget.accentColor,
                            ),
                          ),
                          const SizedBox(height: 12),
                          Text(
                            'Loading ${widget.gameCleanTitle}...',
                            style: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              color: Color(0xFFA0A0A0),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),

                // Subtle scanline overlay when 4:3 CRT mode is active
                if (isCrt && widget.frameImage != null)
                  const IgnorePointer(
                    child: CustomPaint(
                      painter: CrtScanlinePainter(),
                    ),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }
}
