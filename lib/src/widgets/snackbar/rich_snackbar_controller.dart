import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';

import '../../models/snackbar_style.dart';
import 'rich_snackbar_card.dart';
import 'rich_snackbar_spec.dart';

/// Shows [RichSnackbarSpec]s in an [Overlay], independent of any
/// [Scaffold]/[ScaffoldMessenger]. Maintains a small FIFO queue per
/// [SnackbarPosition] so a top toast and a bottom toast can be visible at
/// the same time without fighting each other, while same-position requests
/// queue politely.
class RichSnackbarController {
  RichSnackbarController._();
  static final RichSnackbarController instance = RichSnackbarController._();

  final Map<SnackbarPosition, _PositionQueue> _queues = {
    SnackbarPosition.top: _PositionQueue(),
    SnackbarPosition.bottom: _PositionQueue(),
  };

  /// Enqueues [spec] for display over [context]'s nearest [Overlay].
  /// Returns a handle that can be used to dismiss it early.
  RichSnackbarHandle show(BuildContext context, RichSnackbarSpec spec) {
    final overlay = Overlay.of(context, rootOverlay: true);
    final queue = _queues[spec.position]!;
    final handle = RichSnackbarHandle._();
    queue.enqueue(overlay, spec, handle);
    return handle;
  }

  /// Clears every pending and visible snackbar at [position], or
  /// everywhere if [position] is null.
  void clear({SnackbarPosition? position}) {
    if (position != null) {
      _queues[position]!.clear();
    } else {
      for (final q in _queues.values) {
        q.clear();
      }
    }
  }
}

/// Returned by [RichSnackbarController.show] / `RichSnackbar.show`. Call
/// [dismiss] to close that specific snackbar early (e.g. once an async
/// task it was reporting on finishes).
class RichSnackbarHandle {
  RichSnackbarHandle._();
  VoidCallback? _close;
  void dismiss() => _close?.call();
}

class _QueueItem {
  _QueueItem(this.spec, this.handle);
  final RichSnackbarSpec spec;
  final RichSnackbarHandle handle;
}

class _PositionQueue {
  final List<_QueueItem> _pending = [];
  OverlayEntry? _current;
  bool _busy = false;

  void enqueue(OverlayState overlay, RichSnackbarSpec spec, RichSnackbarHandle handle) {
    _pending.add(_QueueItem(spec, handle));
    _drain(overlay);
  }

  void clear() {
    _pending.clear();
    _current?.remove();
    _current = null;
    _busy = false;
  }

  Future<void> _drain(OverlayState overlay) async {
    if (_busy) return;
    _busy = true;
    while (_pending.isNotEmpty) {
      final item = _pending.removeAt(0);
      await _showOne(overlay, item);
    }
    _busy = false;
  }

  Future<void> _showOne(OverlayState overlay, _QueueItem item) async {
    final closedCompleter = Completer<void>();
    late OverlayEntry entry;
    final key = GlobalKey<_DismissibleHostState>();

    entry = OverlayEntry(
      builder: (context) => _DismissibleHost(
        key: key,
        spec: item.spec,
        onFullyClosed: () {
          entry.remove();
          if (!closedCompleter.isCompleted) closedCompleter.complete();
        },
      ),
    );

    item.handle._close = () => key.currentState?.requestClose();
    _current = entry;
    overlay.insert(entry);
    await closedCompleter.future;
    if (identical(_current, entry)) _current = null;
    item.spec.onDismissed?.call();
  }
}

/// Hosts a [RichSnackbarCard] and runs its exit animation before actually
/// removing the [OverlayEntry], so the slide/fade-out is never abrupt.
class _DismissibleHost extends StatefulWidget {
  const _DismissibleHost({required this.spec, required this.onFullyClosed, super.key});
  final RichSnackbarSpec spec;
  final VoidCallback onFullyClosed;

  @override
  State<_DismissibleHost> createState() => _DismissibleHostState();
}

class _DismissibleHostState extends State<_DismissibleHost> {
  bool _closing = false;

  void requestClose() {
    if (_closing) return;
    setState(() => _closing = true);
  }

  @override
  Widget build(BuildContext context) {
    if (!_closing) {
      return RichSnackbarCard(spec: widget.spec, onRequestClose: requestClose);
    }

    final fromTop = widget.spec.position == SnackbarPosition.top;
    return RichSnackbarCard(spec: widget.spec, onRequestClose: () {})
        .animate(onComplete: (_) => widget.onFullyClosed())
        .fadeOut(duration: 180.ms)
        .slideY(begin: 0, end: fromTop ? -0.5 : 0.5, duration: 200.ms, curve: Curves.easeInCubic);
  }
}
