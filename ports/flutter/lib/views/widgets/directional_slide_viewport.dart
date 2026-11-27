import 'package:flutter/material.dart';

/// Pure horizontal push/pop viewport transition for Mobile (`< 640px`).
///
/// Uses zero opacity fade:
/// - **Push (`depth` increases)**: incoming screen slides in from right
///   (`Offset(1.0, 0.0) -> Offset.zero`) over a parallaxing outgoing screen
///   (`Offset.zero -> Offset(-0.28, 0.0)`).
/// - **Pop (`depth` decreases)**: outgoing screen slides off to the right
///   (`Offset.zero -> Offset(1.0, 0.0)`) revealing the incoming screen sliding
///   in from `Offset(-0.28, 0.0) -> Offset.zero`.
class DirectionalSlideViewport extends StatefulWidget {
  final int depth;
  final Widget child;
  final Duration duration;

  const DirectionalSlideViewport({
    super.key,
    required this.depth,
    required this.child,
    this.duration = const Duration(milliseconds: 250),
  });

  @override
  State<DirectionalSlideViewport> createState() =>
      _DirectionalSlideViewportState();
}

class _DirectionalSlideViewportState extends State<DirectionalSlideViewport>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _curved;
  Widget? _outgoingChild;
  bool _isPopping = false;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: widget.duration,
      value: 1.0,
    )..addStatusListener((status) {
        if (status == AnimationStatus.completed && _outgoingChild != null) {
          setState(() {
            _outgoingChild = null;
          });
        }
      });
    _curved = CurvedAnimation(
      parent: _controller,
      curve: Curves.easeOutCubic,
    );
  }

  @override
  void didUpdateWidget(covariant DirectionalSlideViewport oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.duration != widget.duration) {
      _controller.duration = widget.duration;
    }
    if (oldWidget.child.key != widget.child.key &&
        oldWidget.depth != widget.depth) {
      _outgoingChild = oldWidget.child;
      _isPopping = widget.depth < oldWidget.depth;
      _controller.forward(from: 0.0);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final outgoing = _outgoingChild;
    if (outgoing == null || !_controller.isAnimating) {
      return widget.child;
    }

    return ClipRect(
      child: AnimatedBuilder(
        animation: _curved,
        builder: (context, _) {
          final t = _curved.value;
          if (!_isPopping) {
            // Forward push: outgoing slides left (-28%), incoming slides in from right (100% -> 0%)
            final outDx = -0.28 * t;
            final inDx = 1.0 - t;
            return Stack(
              fit: StackFit.expand,
              children: [
                FractionalTranslation(
                  translation: Offset(outDx, 0.0),
                  child: IgnorePointer(child: outgoing),
                ),
                FractionalTranslation(
                  translation: Offset(inDx, 0.0),
                  child: DecoratedBox(
                    decoration: const BoxDecoration(
                      boxShadow: [
                        BoxShadow(
                          color: Color(0x66000000),
                          offset: Offset(-6, 0),
                          blurRadius: 16,
                        ),
                      ],
                    ),
                    child: widget.child,
                  ),
                ),
              ],
            );
          } else {
            // Back pop: incoming slides from left (-28% -> 0%), outgoing slides off right (0% -> 100%)
            final inDx = -0.28 * (1.0 - t);
            final outDx = t;
            return Stack(
              fit: StackFit.expand,
              children: [
                FractionalTranslation(
                  translation: Offset(inDx, 0.0),
                  child: widget.child,
                ),
                FractionalTranslation(
                  translation: Offset(outDx, 0.0),
                  child: IgnorePointer(
                    child: DecoratedBox(
                      decoration: const BoxDecoration(
                        boxShadow: [
                          BoxShadow(
                            color: Color(0x66000000),
                            offset: Offset(-6, 0),
                            blurRadius: 16,
                          ),
                        ],
                      ),
                      child: outgoing,
                    ),
                  ),
                ),
              ],
            );
          }
        },
      ),
    );
  }
}

