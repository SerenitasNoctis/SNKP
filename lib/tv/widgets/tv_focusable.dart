import 'package:fl_clash/tv/theme/tv_theme.dart';
import 'package:fl_clash/tv/tv_metrics.dart';
import 'package:fl_clash/tv/widgets/tv_focus_scope.dart';
import 'package:fl_clash/ui/ui.dart';
import 'package:material_ui/material_ui.dart';

class TvFocusable extends StatefulWidget {
  const TvFocusable({
    super.key,
    required this.child,
    this.onPressed,
    this.onLongPress,
    this.onFocusChange,
    this.focusNode,
    this.autofocus = false,
    this.enabled = true,
    this.shape = AppShape.xl,
    this.color,
    this.focusedColor,
    this.disabledColor,
    this.ringColor,
    this.padding = EdgeInsets.zero,
    this.width,
    this.height,
    this.minHeight,
    this.standsOff = true,
    this.focusScale = 1.03,
    this.scrollIntoView = true,
    this.scrollAlignment = 0.35,
    this.semanticLabel,
    this.selected = false,
  });

  final Widget child;
  final VoidCallback? onPressed;
  final VoidCallback? onLongPress;
  final ValueChanged<bool>? onFocusChange;
  final FocusNode? focusNode;
  final bool autofocus;
  final bool enabled;
  final OutlinedBorder shape;
  final Color? color;
  final Color? focusedColor;
  final Color? disabledColor;
  final Color? ringColor;
  final EdgeInsetsGeometry padding;
  final double? width;
  final double? height;
  final double? minHeight;
  final bool standsOff;
  final double focusScale;
  final bool scrollIntoView;
  final double scrollAlignment;
  final String? semanticLabel;
  final bool selected;

  @override
  State<TvFocusable> createState() => _TvFocusableState();
}

class _TvFocusableState extends State<TvFocusable> {
  late FocusNode _node;
  var _ownsNode = false;
  var _focused = false;

  bool get _isInteractive => widget.enabled && widget.onPressed != null;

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
    widget.onFocusChange?.call(focused);
    if (focused && widget.scrollIntoView) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _node.hasFocus) {
          tvEnsureFocusedVisible(
            context,
            alignment: widget.scrollAlignment,
            duration: context.motionDuration(midDuration),
          );
        }
      });
    }
  }

  void _activate() {
    if (_isInteractive) {
      widget.onPressed?.call();
    }
  }

  @override
  Widget build(BuildContext context) {
    final tokens = TvThemeTokens.of(context);
    final metrics = TvMetrics.of(context);
    final baseColor = _isInteractive
        ? (widget.color ?? context.raisedSurfaceLevel.colorOf(tokens.colorScheme))
        : (widget.disabledColor ??
              widget.color?.withValues(alpha: 0.45) ??
              tokens.disabledSurface);
    final background = _focused && _isInteractive
        ? (widget.focusedColor ??
              (widget.color == Colors.transparent
                  ? tokens.focusedSurfaceColor
                  : Color.alphaBlend(
                      tokens.focusRingColor.withValues(alpha: 0.12),
                      baseColor,
                    )))
        : baseColor;
    final shortcuts = <ShortcutActivator, Intent>{
      for (final key in remoteSelectKeys)
        SingleActivator(key): const ActivateIntent(),
    };
    final side = _focused
        ? tokens.focusSide(
            width: metrics.focusRingWidth,
            standsOff: widget.standsOff,
            color: widget.ringColor,
          )
        : (widget.color != Colors.transparent
              ? BorderSide(color: tokens.cardBorder, width: 1)
              : BorderSide.none);

    final Widget body = SizedBox(
      width: widget.width,
      height: widget.height,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          minHeight: widget.minHeight ?? 0,
        ),
        child: Padding(
          padding: widget.padding,
          child: widget.child,
        ),
      ),
    );

    final decoration = ShapeDecoration(
      color: background,
      shape: widget.shape.copyWith(side: side),
    );
    final duration = context.motionDuration(const Duration(milliseconds: 140));

    return Semantics(
      button: widget.onPressed != null,
      enabled: _isInteractive,
      selected: widget.selected ? true : null,
      label: widget.semanticLabel,
      onTap: _isInteractive ? widget.onPressed : null,
      child: FocusableActionDetector(
        focusNode: _node,
        autofocus: widget.autofocus,
        enabled: widget.enabled,
        shortcuts: shortcuts,
        actions: {
          ActivateIntent: CallbackAction<ActivateIntent>(
            onInvoke: (_) {
              _activate();
              return null;
            },
          ),
        },
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: _isInteractive ? widget.onPressed : null,
          onLongPress: _isInteractive ? widget.onLongPress : null,
          child: RepaintBoundary(
            child: duration == Duration.zero
                ? Transform.scale(
                    scale: _focused ? widget.focusScale : 1.0,
                    child: DecoratedBox(decoration: decoration, child: body),
                  )
                : AnimatedScale(
                    scale: _focused ? widget.focusScale : 1.0,
                    duration: duration,
                    curve: Curves.easeOutCubic,
                    child: AnimatedContainer(
                      duration: duration,
                      curve: Curves.easeOutCubic,
                      decoration: decoration,
                      child: body,
                    ),
                  ),
          ),
        ),
      ),
    );
  }
}
