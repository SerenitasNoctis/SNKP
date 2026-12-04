import 'dart:async';

import 'package:material_ui/material_ui.dart';

/// Requests focus on [focusNode] on mount or when [focusNode] changes, unless
/// [requestOnMount] is false or [shouldRequest] returns false.
class TvFocusScope extends StatefulWidget {
  const TvFocusScope({
    super.key,
    required this.focusNode,
    required this.child,
    this.requestOnMount = true,
    this.shouldRequest,
  });

  final FocusNode focusNode;
  final Widget child;
  final bool requestOnMount;
  final bool Function()? shouldRequest;

  @override
  State<TvFocusScope> createState() => _TvFocusScopeState();
}

class _TvFocusScopeState extends State<TvFocusScope> {
  @override
  void initState() {
    super.initState();
    if (widget.requestOnMount) {
      _requestFocus();
    }
  }

  @override
  void didUpdateWidget(covariant TvFocusScope oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.focusNode != widget.focusNode && widget.requestOnMount) {
      _requestFocus();
    }
  }

  void _requestFocus() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) {
        return;
      }
      if (widget.shouldRequest != null && !widget.shouldRequest!()) {
        return;
      }
      final node = widget.focusNode;
      if (node.canRequestFocus && !node.hasFocus) {
        node.requestFocus();
      }
    });
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

/// Remembers which child [FocusNode] was last focused inside a region and
/// restores it when focus re-enters or when the route is uncovered.
class TvFocusMemory {
  String? _lastKey;
  final Map<String, FocusNode> _nodes = {};

  String? get lastKey => _lastKey;

  FocusNode nodeFor(String key, {String? debugLabel}) {
    return _nodes.putIfAbsent(key, () {
      final node = FocusNode(debugLabel: debugLabel ?? 'tv_mem_$key');
      node.addListener(() {
        if (node.hasFocus) {
          _lastKey = key;
        }
      });
      return node;
    });
  }

  void markFocused(String key) {
    _lastKey = key;
  }

  FocusNode? resolveTarget(Iterable<String> availableKeys, {String? preferred}) {
    final keys = availableKeys.toSet();
    if (_lastKey != null && keys.contains(_lastKey)) {
      return _nodes[_lastKey];
    }
    if (preferred != null && keys.contains(preferred)) {
      return _nodes[preferred];
    }
    for (final key in availableKeys) {
      final node = _nodes[key];
      if (node != null && node.canRequestFocus) {
        return node;
      }
    }
    return null;
  }

  void prune(Set<String> validKeys, {bool keepFocused = false}) {
    final removed = <String>[
      for (final key in _nodes.keys)
        if (!validKeys.contains(key)) key,
    ];
    for (final key in removed) {
      final node = _nodes[key];
      if (keepFocused && node != null && node.hasFocus) {
        continue;
      }
      _nodes.remove(key);
      if (node != null) {
        WidgetsBinding.instance.addPostFrameCallback((_) => node.dispose());
      }
    }
  }

  void dispose() {
    for (final node in _nodes.values) {
      node.dispose();
    }
    _nodes.clear();
  }
}

/// Ensures the focused widget stays comfortably visible inside its scrollable
/// viewport when D-pad navigation lands on it, avoiding abrupt jumps at edges.
void tvEnsureFocusedVisible(
  BuildContext? context, {
  double alignment = 0.35,
  Duration duration = const Duration(milliseconds: 180),
}) {
  if (context == null || !context.mounted) {
    return;
  }
  final scrollable = Scrollable.maybeOf(context);
  if (scrollable == null) {
    return;
  }
  final box = context.findRenderObject();
  if (box is! RenderBox || !box.hasSize) {
    return;
  }
  unawaited(
    Scrollable.ensureVisible(
      context,
      alignment: alignment,
      alignmentPolicy: ScrollPositionAlignmentPolicy.explicit,
      duration: duration,
      curve: Curves.easeOutCubic,
    ),
  );
}
