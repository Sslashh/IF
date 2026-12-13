import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';

/// Inshorts-style stacked card deck:
/// - Swiping up slides the current card off the top while the next card scales up from underneath.
/// - Swiping down pulls the previous card back down over the current card.
class ReelsDeckView extends StatefulWidget {
  final int itemCount;
  final Widget Function(BuildContext context, int index) itemBuilder;
  final ValueChanged<int>? onPageChanged;
  final VoidCallback? onPullToRefresh;
  final int initialIndex;

  const ReelsDeckView({
    super.key,
    required this.itemCount,
    required this.itemBuilder,
    this.onPageChanged,
    this.onPullToRefresh,
    this.initialIndex = 0,
  });

  @override
  State<ReelsDeckView> createState() => ReelsDeckViewState();
}

class ReelsDeckViewState extends State<ReelsDeckView>
    with SingleTickerProviderStateMixin {
  late AnimationController _animController;
  Animation<double>? _snapAnim;

  /// Continuous page position: 0.0, 1.0, 2.0 ...
  double _page = 0.0;
  int _settledIndex = 0;
  DateTime _lastWheel = DateTime.fromMillisecondsSinceEpoch(0);

  @override
  void initState() {
    super.initState();
    _settledIndex = widget.initialIndex.clamp(
      0,
      widget.itemCount > 0 ? widget.itemCount - 1 : 0,
    );
    _page = _settledIndex.toDouble();
    _animController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 300),
    )..addListener(() {
        if (_snapAnim != null) {
          setState(() => _page = _snapAnim!.value);
        }
      });
  }

  @override
  void didUpdateWidget(covariant ReelsDeckView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.itemCount > 0 && _page >= widget.itemCount) {
      _page = (widget.itemCount - 1).toDouble();
      _settledIndex = widget.itemCount - 1;
    }
  }

  void jumpToIndex(int index) {
    _animController.stop();
    final clamped = widget.itemCount > 0
        ? index.clamp(0, widget.itemCount - 1)
        : 0;
    setState(() {
      _page = clamped.toDouble();
      _settledIndex = clamped;
    });
  }

  void jumpToStart() => jumpToIndex(0);

  void nextCard() {
    if (_settledIndex < widget.itemCount - 1) {
      _animateTo(_settledIndex + 1);
    }
  }

  void prevCard() {
    if (_settledIndex > 0) {
      _animateTo(_settledIndex - 1);
    }
  }

  void _animateTo(int targetIndex) {
    if (widget.itemCount == 0) return;
    final clamped = targetIndex.clamp(0, widget.itemCount - 1);
    _snapAnim = Tween<double>(begin: _page, end: clamped.toDouble()).animate(
      CurvedAnimation(parent: _animController, curve: Curves.easeOutCubic),
    );
    _animController.forward(from: 0.0).whenComplete(() {
      if (!mounted) return;
      if (_settledIndex != clamped) {
        _settledIndex = clamped;
        widget.onPageChanged?.call(clamped);
      }
    });
  }

  @override
  void dispose() {
    _animController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (widget.itemCount == 0) return const SizedBox.shrink();

    return LayoutBuilder(
      builder: (context, constraints) {
        final height = constraints.maxHeight;
        final floorIdx = _page.floor().clamp(0, widget.itemCount - 1);
        final frac = (_page - floorIdx).clamp(0.0, 1.0);
        final hasNext = floorIdx + 1 < widget.itemCount;

        return Listener(
          onPointerSignal: (event) {
            if (event is PointerScrollEvent) {
              final now = DateTime.now();
              if (now.difference(_lastWheel).inMilliseconds < 280) return;
              if (event.scrollDelta.dy > 12 &&
                  _settledIndex < widget.itemCount - 1) {
                _lastWheel = now;
                _animateTo(_settledIndex + 1);
              } else if (event.scrollDelta.dy < -12 && _settledIndex > 0) {
                _lastWheel = now;
                _animateTo(_settledIndex - 1);
              }
            }
          },
          child: GestureDetector(
            behavior: HitTestBehavior.translucent,
            onVerticalDragStart: (_) {
              _animController.stop();
            },
            onVerticalDragUpdate: (details) {
              if (height <= 0) return;
              final delta = -details.delta.dy / height;
              final maxPage = (widget.itemCount - 1).toDouble();
              setState(() {
                _page = (_page + delta).clamp(-0.18, maxPage);
              });
            },
            onVerticalDragEnd: (details) {
              final velocity = details.primaryVelocity ?? 0.0;
              if (_page < -0.06 && widget.onPullToRefresh != null) {
                _animateTo(0);
                widget.onPullToRefresh!();
                return;
              }
              if (velocity < -320) {
                _animateTo(floorIdx + 1);
              } else if (velocity > 320) {
                _animateTo(floorIdx);
              } else {
                _animateTo(_page.round());
              }
            },
            child: ClipRect(
              child: Stack(
                fit: StackFit.expand,
                children: [
                  // Underneath card (next card rising into focus)
                  if (hasNext && _page >= 0)
                    Transform.scale(
                      scale: 0.92 + (0.08 * frac),
                      child: Opacity(
                        opacity: (0.35 + (0.65 * frac)).clamp(0.0, 1.0),
                        child: IgnorePointer(
                          ignoring: frac < 0.99,
                          child: widget.itemBuilder(context, floorIdx + 1),
                        ),
                      ),
                    ),

                  // Top card (current card sliding up off screen, or bouncing down at index 0)
                  Transform.translate(
                    offset: Offset(0, -frac * height + (_page < 0 ? -_page * height * 0.45 : 0)),
                    child: Transform.scale(
                      scale: 1.0 - (0.03 * frac),
                      child: widget.itemBuilder(context, floorIdx),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
