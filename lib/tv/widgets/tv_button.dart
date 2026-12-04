import 'package:fl_clash/tv/theme/tv_theme.dart';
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
    this.enabled = true,
    this.size,
    this.height,
    this.width,
    this.focusNode,
    this.autofocus = false,
    this.semanticLabel,
    this.color,
    this.foregroundColor,
    this.ringColor,
    this.scrollIntoView = true,
  });

  final Glyph glyph;
  final String? label;
  final VoidCallback? onPressed;
  final bool filled;
  final bool circular;
  final bool loading;
  final bool enabled;
  final double? size;
  final double? height;
  final double? width;
  final FocusNode? focusNode;
  final bool autofocus;
  final String? semanticLabel;
  final Color? color;
  final Color? foregroundColor;
  final Color? ringColor;
  final bool scrollIntoView;

  @override
  Widget build(BuildContext context) {
    final tokens = TvThemeTokens.of(context);
    final metrics = TvMetrics.of(context);
    final colorScheme = tokens.colorScheme;
    final interactive = enabled && onPressed != null && !loading;
    final resolvedSize = size ?? (circular ? metrics.headerHeight : metrics.vpnButtonSize);
    final resolvedHeight = height ?? metrics.compactRowHeight;

    final background = color ?? (filled ? colorScheme.primary : tokens.cardBackground);
    final foreground = !interactive && !loading
        ? tokens.disabledForeground
        : (foregroundColor ??
              (filled
                  ? colorScheme.onPrimary
                  : (circular ? colorScheme.primary : colorScheme.onSurface)));
    final glyphColor = !interactive && !loading
        ? tokens.disabledForeground
        : (foregroundColor ??
              (filled ? colorScheme.onPrimary : colorScheme.primary));
    final glyphSize = circular
        ? (resolvedSize >= 120 ? resolvedSize * 0.34 : resolvedSize * 0.44)
        : (metrics.isCompact ? 22.0 : 26.0);

    final Widget icon = loading
        ? CommonCircleLoading(size: glyphSize, color: glyphColor)
        : GlyphIcon(glyph, size: glyphSize, fill: 1, color: glyphColor);
    final labelText = label;

    final Widget content = circular
        ? Column(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              icon,
              if (labelText != null) ...[
                SizedBox(height: resolvedSize >= 120 ? 10 : 4),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  child: Text(
                    labelText,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.center,
                    style: (resolvedSize >= 120
                            ? TvTypography.cardTitle(
                                context,
                                compact: metrics.isCompact,
                              )
                            : TvTypography.badge(context))
                        .copyWith(color: foreground),
                  ),
                ),
              ],
            ],
          )
        : Row(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              icon,
              if (labelText != null) ...[
                const SizedBox(width: 12),
                Flexible(
                  child: Text(
                    labelText,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TvTypography.rowTitle(
                      context,
                      compact: metrics.isCompact,
                    ).copyWith(color: foreground),
                  ),
                ),
              ],
            ],
          );

    return TvFocusable(
      focusNode: focusNode,
      autofocus: autofocus,
      enabled: interactive || loading,
      onPressed: loading ? () {} : onPressed,
      shape: circular ? AppShape.circle : AppShape.full,
      color: background,
      ringColor: ringColor,
      width: circular ? resolvedSize : width,
      height: circular ? resolvedSize : resolvedHeight,
      padding: circular
          ? EdgeInsets.zero
          : EdgeInsets.symmetric(horizontal: metrics.isCompact ? 20 : 26),
      focusScale: circular && resolvedSize >= 120 ? 1.04 : 1.03,
      scrollIntoView: scrollIntoView,
      semanticLabel: semanticLabel ?? labelText,
      child: Center(child: content),
    );
  }
}
