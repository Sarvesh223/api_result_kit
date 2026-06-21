import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';

import '../../models/snackbar_style.dart';
import 'rich_snackbar_spec.dart';
import 'snackbar_visual.dart';

/// The actual card UI for a [RichSnackbarSpec], including swipe-to-dismiss,
/// the entrance/exit animation, and the optional countdown progress bar.
///
/// This is mounted inside an [Overlay] by `RichSnackbarController` — it
/// never needs a [Scaffold] or [ScaffoldMessenger], which is what lets it
/// appear at the top of the screen (something the stock [SnackBar] can't
/// do).
class RichSnackbarCard extends StatefulWidget {
  const RichSnackbarCard({
    required this.spec,
    required this.onRequestClose,
    super.key,
  });

  final RichSnackbarSpec spec;

  /// Called when the card wants to be removed (timer elapsed, swiped,
  /// action tapped, close tapped). The controller handles the actual
  /// overlay teardown + exit animation.
  final void Function() onRequestClose;

  @override
  State<RichSnackbarCard> createState() => _RichSnackbarCardState();
}

class _RichSnackbarCardState extends State<RichSnackbarCard> {
  Timer? _timer;
  double _dragExtent = 0;

  @override
  void initState() {
    super.initState();
    final d = widget.spec.duration;
    if (d > Duration.zero) {
      _timer = Timer(d, widget.onRequestClose);
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final spec = widget.spec;
    final scheme = Theme.of(context).colorScheme;
    final look = SnackbarLook.of(spec.variant, scheme);
    final bg = spec.backgroundColor ?? look.background;
    final fg = spec.foregroundColor ?? look.foreground;
    final visual = spec.image ?? defaultImageFor(spec.variant, fg);
    final iconSize = spec.isBig ? 44.0 : 34.0;
    final radius = spec.isBanner ? 0.0 : (spec.isBig ? 20.0 : 16.0);

    Widget card = Material(
      color: bg,
      elevation: 6,
      shadowColor: Colors.black45,
      borderRadius: BorderRadius.circular(radius),
      clipBehavior: Clip.antiAlias,
      child: Padding(
        padding: EdgeInsets.symmetric(
          horizontal: spec.isBanner ? 16 : 14,
          vertical: spec.isBig ? 16 : 12,
        ),
        child: Row(
          crossAxisAlignment: spec.isBig ? CrossAxisAlignment.start : CrossAxisAlignment.center,
          children: [
            SnackbarVisual(image: visual, size: iconSize, fallbackColor: fg),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    spec.title,
                    style: TextStyle(
                      color: fg,
                      fontWeight: FontWeight.w700,
                      fontSize: spec.isBig ? 16 : 14,
                    ),
                  ),
                  if (spec.message != null && spec.isBig) ...[
                    const SizedBox(height: 4),
                    Text(
                      spec.message!,
                      style: TextStyle(color: fg.withValues(alpha: 0.92), fontSize: 13, height: 1.3),
                    ),
                  ],
                ],
              ),
            ),
            if (spec.actionLabel != null) ...[
              const SizedBox(width: 8),
              TextButton(
                style: TextButton.styleFrom(foregroundColor: fg, padding: const EdgeInsets.symmetric(horizontal: 10)),
                onPressed: () {
                  spec.onAction?.call();
                  widget.onRequestClose();
                },
                child: Text(spec.actionLabel!, style: const TextStyle(fontWeight: FontWeight.w700)),
              ),
            ] else if (spec.dismissible) ...[
              const SizedBox(width: 4),
              InkWell(
                borderRadius: BorderRadius.circular(20),
                onTap: widget.onRequestClose,
                child: Padding(
                  padding: const EdgeInsets.all(6),
                  child: Icon(Icons.close_rounded, size: 18, color: fg.withValues(alpha: 0.85)),
                ),
              ),
            ],
          ],
        ),
      ),
    );

    if (spec.showProgress && spec.duration > Duration.zero) {
      card = Stack(
        children: [
          card,
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: ClipRRect(
              borderRadius: BorderRadius.vertical(bottom: Radius.circular(radius)),
              child: SizedBox(
                height: 3,
                child: const SizedBox.shrink().animate().custom(
                      duration: spec.duration,
                      builder: (context, value, child) => Align(
                        alignment: Alignment.centerLeft,
                        child: FractionallySizedBox(
                          widthFactor: (1 - value).clamp(0.0, 1.0),
                          child: Container(height: 3, color: fg.withValues(alpha: 0.55)),
                        ),
                      ),
                    ),
              ),
            ),
          ),
        ],
      );
    }

    if (spec.dismissible) {
      card = Transform.translate(
        offset: Offset(0, _dragExtent),
        child: Opacity(
          opacity: (1 - (_dragExtent.abs() / 140)).clamp(0.25, 1.0),
          child: GestureDetector(
            onVerticalDragUpdate: (d) {
              final fromTop = spec.position == SnackbarPosition.top;
              final delta = d.delta.dy;
              // Only let it drag toward the edge it entered from.
              if (fromTop ? delta <= 0 : delta >= 0) {
                setState(() => _dragExtent += delta);
              } else {
                setState(() => _dragExtent = (_dragExtent + delta * 0.3));
              }
            },
            onVerticalDragEnd: (_) {
              if (_dragExtent.abs() > 60) {
                widget.onRequestClose();
              } else {
                setState(() => _dragExtent = 0);
              }
            },
            child: card,
          ),
        ),
      );
    }

    final margin = spec.isBanner
        ? EdgeInsets.zero
        : EdgeInsets.fromLTRB(
            12,
            spec.position == SnackbarPosition.top ? 20 : 0,
            12,
            spec.position == SnackbarPosition.bottom ? 20 : 0,
          );

    card = Padding(padding: margin, child: card);

    // Entrance + exit handled by AnimatedSwitcher-less flutter_animate chain.
    switch (spec.animation) {
      case SnackbarAnimation.slide:
        card = card.animate().slideY(
              begin: spec.position == SnackbarPosition.top ? -1.2 : 1.2,
              end: 0,
              duration: 320.ms,
              curve: Curves.easeOutCubic,
            );
      case SnackbarAnimation.fade:
        card = card.animate().fadeIn(duration: 260.ms, curve: Curves.easeOut);
      case SnackbarAnimation.scaleFade:
        card = card.animate().fadeIn(duration: 240.ms).scale(
              begin: const Offset(0.85, 0.85),
              end: const Offset(1, 1),
              duration: 240.ms,
              curve: Curves.easeOutBack,
            );
      case SnackbarAnimation.slideFade:
        card = card.animate().fadeIn(duration: 260.ms).slideY(
              begin: spec.position == SnackbarPosition.top ? -0.4 : 0.4,
              end: 0,
              duration: 280.ms,
              curve: Curves.easeOutCubic,
            );
    }

    return SafeArea(
      top: spec.position == SnackbarPosition.top,
      bottom: spec.position == SnackbarPosition.bottom,
      child: Align(
        alignment: spec.position == SnackbarPosition.top ? Alignment.topCenter : Alignment.bottomCenter,
        child: card,
      ),
    );
  }
}
