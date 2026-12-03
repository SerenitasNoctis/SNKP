import 'package:fl_clash/ui/ui.dart';
import 'package:material_ui/material_ui.dart';

class TvFocusable extends StatefulWidget {
  const TvFocusable({
    super.key,
    required this.child,
    this.onPressed,
    this.focusNode,
    this.shape = AppShape.xl,
    this.color,
    this.padding = EdgeInsets.zero,
    this.width,
    this.height,
    this.standsOff = true,
    this.semanticLabel,
  });

  final Widget child;
  final VoidCallback? onPressed;
  final FocusNode? focusNode;
  final OutlinedBorder shape;
  final Color? color;
  final EdgeInsets padding;
  final double? width;
  final double? height;
  final bool standsOff;
  final String? semanticLabel;

  @override
  State<TvFocusable> createState() => _TvFocusableState();
}

class _TvFocusableState extends State<TvFocusable> {
  late FocusNode _node;
  var _ownsNode = false;
  var _focused = false;

  @override
  void initState() {
    super.initState();
    _attachNode();
  }

  @override
  void didUpdateWidget(covariant TvFocusable oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.focusNode != widget.focusNode) {
      final previous = _node;
      final owned = _ownsNode;
      _detachNode(dispose: false);
      _attachNode();
      if (owned) {
        WidgetsBinding.instance.addPostFrameCallback(
          (_) => previous.dispose(),
        );
      }
    }
  }

  @override
  void dispose() {
    _detachNode();
    super.dispose();
  }

  void _attachNode() {
    _ownsNode = widget.focusNode == null;
    _node = widget.focusNode ?? FocusNode(debugLabel: 'tv_focusable');
    _focused = _node.hasFocus;
    _node.addListener(_handleFocusChange);
  }

  void _detachNode({bool dispose = true}) {
    _node.removeListener(_handleFocusChange);
    if (dispose && _ownsNode) {
      _node.dispose();
    }
  }

  void _handleFocusChange() {
    final focused = _node.hasFocus;
    if (focused == _focused) {
      return;
    }
    setState(() => _focused = focused);
  }

  void _activate() {
    widget.onPressed?.call();
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = context.colorScheme;
    final background =
        widget.color ?? context.raisedSurfaceLevel.colorOf(colorScheme);
    final shortcuts = <ShortcutActivator, Intent>{
      for (final key in remoteSelectKeys)
        SingleActivator(key): const ActivateIntent(),
    };
    return Semantics(
      button: true,
      enabled: widget.onPressed != null,
      label: widget.semanticLabel,
      onTap: widget.onPressed,
      child: FocusableActionDetector(
        focusNode: _node,
        enabled: widget.onPressed != null,
        shortcuts: shortcuts,
        actions: {
          ActivateIntent: CallbackAction<ActivateIntent>(
            onInvoke: (_) {
              _activate();
              return null;
            },
          ),
        },
        child: AnimatedScale(
          scale: _focused ? 1.05 : 1,
          duration: context.motionDuration(commonDuration),
          curve: Curves.easeOutBack,
          child: ValueListenableBuilder<bool>(
            valueListenable: FocusMovedByKey.instance,
            builder: (context, movedByKey, child) {
              final side = _focused && movedByKey
                  ? focusRingSide(colorScheme, standsOff: widget.standsOff)
                  : BorderSide.none;
              return GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: widget.onPressed,
                child: DecoratedBox(
                  decoration: ShapeDecoration(
                    color: background,
                    shape: widget.shape.copyWith(side: side),
                  ),
                  child: Padding(
                    padding: widget.padding,
                    child: child,
                  ),
                ),
              );
            },
            child: SizedBox(
              width: widget.width,
              height: widget.height,
              child: widget.child,
            ),
          ),
        ),
      ),
    );
  }
}
