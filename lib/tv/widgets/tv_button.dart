import 'package:fl_clash/tv/tv_metrics.dart';
import 'package:fl_clash/tv/widgets/tv_focusable.dart';
import 'package:fl_clash/ui/icons/icons.dart';
import 'package:fl_clash/ui/ui.dart';
import 'package:material_ui/material_ui.dart';

class TvButton extends StatelessWidget {
  const TvButton({
    super.key,
    required this.glyph,
    this.label,
    required this.onPressed,
    this.filled = false,
    this.circular = false,
    this.loading = false,
    this.size = tvButtonSize,
    this.height = tvRowHeight,
    this.width,
    this.focusNode,
    this.semanticLabel,
    this.color,
    this.foregroundColor,
  });

  final Glyph glyph;
  final String? label;
  final VoidCallback? onPressed;
  final bool filled;
  final bool circular;
  final bool loading;
  final double size;
  final double height;
  final double? width;
  final FocusNode? focusNode;
  final String? semanticLabel;

  /// Overrides the fill while keeping the rest of the button's styling.
  final Color? color;

  /// Overrides both the label and the glyph colour.
  final Color? foregroundColor;

  @override
  Widget build(BuildContext context) {
    final colorScheme = context.colorScheme;
    final background = color ?? (filled ? colorScheme.primary : null);
    final foreground =
        foregroundColor ??
        (filled
            ? colorScheme.onPrimary
            : (circular ? colorScheme.primary : colorScheme.onSurface));
    final glyphColor =
        foregroundColor ?? (filled ? colorScheme.onPrimary : colorScheme.primary);
    final glyphSize = circular ? (size >= 120 ? 72.0 : size * 0.5) : 28.0;
    final Widget icon = loading
        ? CommonCircleLoading(size: glyphSize, color: glyphColor)
        : GlyphIcon(glyph, size: glyphSize, fill: 1, color: glyphColor);
    final label = this.label;
    final Widget content = circular
        ? Column(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              icon,
              if (label != null) ...[
                const SizedBox(height: 8),
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTextStyle.title2
                      .of(context, emphasized: true)
                      .copyWith(color: foreground),
                ),
              ],
            ],
          )
        : Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              icon,
              if (label != null) ...[
                const SizedBox(width: 16),
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTextStyle.title3
                      .of(context)
                      .copyWith(color: foreground),
                ),
              ],
            ],
          );
    return TvFocusable(
      focusNode: focusNode,
      onPressed: onPressed,
      shape: circular ? AppShape.circle : AppShape.full,
      color: background,
      width: circular ? size : width,
      height: circular ? size : height,
      padding: circular
          ? EdgeInsets.zero
          : const EdgeInsets.symmetric(horizontal: 32),
      semanticLabel: semanticLabel ?? label,
      child: Center(child: content),
    );
  }
}
