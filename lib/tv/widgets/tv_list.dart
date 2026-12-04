import 'package:fl_clash/tv/theme/tv_theme.dart';
import 'package:fl_clash/tv/tv_metrics.dart';
import 'package:fl_clash/tv/widgets/tv_focusable.dart';
import 'package:fl_clash/ui/icons/icons.dart';
import 'package:fl_clash/ui/ui.dart';
import 'package:material_ui/material_ui.dart';

class TvListRow extends StatelessWidget {
  const TvListRow({
    super.key,
    this.glyph,
    this.leading,
    required this.title,
    this.subtitle,
    this.value,
    this.valueColor,
    this.titleStyle,
    this.trailing,
    this.selected = false,
    this.preferred = false,
    this.showChevron = true,
    this.enabled = true,
    this.focusNode,
    this.autofocus = false,
    this.onPressed,
    this.onLongPress,
    this.onFocusChange,
    this.color,
    this.height,
    this.compact = false,
    this.scrollIntoView = true,
  });

  final Glyph? glyph;
  final Widget? leading;
  final String title;
  final String? subtitle;
  final String? value;
  final Color? valueColor;
  final TextStyle? titleStyle;
  final Widget? trailing;
  final bool selected;
  final bool preferred;
  final bool showChevron;
  final bool enabled;
  final FocusNode? focusNode;
  final bool autofocus;
  final VoidCallback? onPressed;
  final VoidCallback? onLongPress;
  final ValueChanged<bool>? onFocusChange;
  final Color? color;
  final double? height;
  final bool compact;
  final bool scrollIntoView;

  @override
  Widget build(BuildContext context) {
    final tokens = TvThemeTokens.of(context);
    final metrics = TvMetrics.of(context);
    final colorScheme = tokens.colorScheme;
    final rowHeight =
        height ?? (compact ? metrics.compactRowHeight : metrics.rowHeight);
    final effectiveCompact = compact || metrics.isCompact;
    final resolvedTitleStyle =
        titleStyle ??
        TvTypography.rowTitle(context, compact: effectiveCompact).copyWith(
          color: enabled ? colorScheme.onSurface : tokens.disabledForeground,
        );
    final resolvedValueStyle =
        TvTypography.value(context, compact: effectiveCompact).copyWith(
          color: enabled
              ? (valueColor ?? colorScheme.onSurfaceVariant)
              : tokens.disabledForeground,
        );

    final Widget? leadingWidget =
        leading ??
        (glyph == null
            ? null
            : DecoratedBox(
                decoration: ShapeDecoration(
                  color: selected
                      ? colorScheme.primary.withValues(alpha: 0.14)
                      : tokens.insetBackground,
                  shape: AppShape.md,
                ),
                child: SizedBox.square(
                  dimension: effectiveCompact ? 42 : 48,
                  child: Center(
                    child: GlyphIcon(
                      glyph!,
                      size: effectiveCompact ? 22 : 26,
                      fill: selected ? 1 : 0,
                      color: enabled
                          ? (selected
                                ? colorScheme.primary
                                : colorScheme.onSurfaceVariant)
                          : tokens.disabledForeground,
                    ),
                  ),
                ),
              ));

    return TvFocusable(
      focusNode: focusNode,
      autofocus: autofocus,
      enabled: enabled,
      onPressed: onPressed,
      onLongPress: onLongPress,
      onFocusChange: onFocusChange,
      selected: selected,
      color: color,
      shape: AppShape.xl,
      minHeight: rowHeight,
      padding: EdgeInsets.symmetric(
        horizontal: effectiveCompact ? 18 : 22,
        vertical: effectiveCompact ? 10 : 12,
      ),
      focusScale: 1.015,
      scrollIntoView: scrollIntoView,
      semanticLabel: subtitle == null ? title : '$title, $subtitle',
      child: Row(
        children: [
          if (leadingWidget != null) ...[
            leadingWidget,
            SizedBox(width: effectiveCompact ? 14 : 18),
          ],
          Expanded(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: resolvedTitleStyle,
                ),
                if (subtitle != null && subtitle!.isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text(
                    subtitle!,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TvTypography.rowSubtitle(context).copyWith(
                      color: enabled
                          ? colorScheme.onSurfaceVariant
                          : tokens.disabledForeground,
                    ),
                  ),
                ],
              ],
            ),
          ),
          if (value != null) ...[
            const SizedBox(width: 16),
            Flexible(
              flex: 0,
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  maxWidth: effectiveCompact ? 260 : 380,
                ),
                child: Text(
                  value!,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.end,
                  style: resolvedValueStyle,
                ),
              ),
            ),
          ],
          if (selected) ...[
            const SizedBox(width: 14),
            const SelectionBadge(size: 26),
          ],
          if (preferred) ...[
            const SizedBox(width: 10),
            SelectionBadge.preferred(size: 26, inUse: selected),
          ],
          if (trailing != null) ...[
            const SizedBox(width: 14),
            trailing!,
          ] else if (showChevron) ...[
            const SizedBox(width: 12),
            GlyphIcon(
              AppGlyphs.chevronForward,
              size: 24,
              color: enabled
                  ? colorScheme.onSurfaceVariant
                  : tokens.disabledForeground,
            ),
          ],
        ],
      ),
    );
  }
}
