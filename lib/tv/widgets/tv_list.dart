import 'package:fl_clash/tv/tv_metrics.dart';
import 'package:fl_clash/tv/widgets/tv_focusable.dart';
import 'package:fl_clash/ui/icons/icons.dart';
import 'package:fl_clash/ui/ui.dart';
import 'package:material_ui/material_ui.dart';

class TvListRow extends StatelessWidget {
  const TvListRow({
    super.key,
    this.glyph,
    required this.title,
    this.subtitle,
    this.value,
    this.valueColor,
    this.titleStyle,
    this.trailing,
    this.selected = false,
    this.preferred = false,
    this.showChevron = true,
    this.focusNode,
    this.onPressed,
    this.color,
  });

  final Glyph? glyph;
  final String title;
  final String? subtitle;
  final String? value;
  final Color? valueColor;
  final TextStyle? titleStyle;
  final Widget? trailing;
  final bool selected;
  final bool preferred;
  final bool showChevron;
  final FocusNode? focusNode;
  final VoidCallback? onPressed;

  /// Overrides the row fill, so a row inside a grouped card can stay
  /// transparent and let the card be the surface.
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final colorScheme = context.colorScheme;
    final glyph = this.glyph;
    final subtitle = this.subtitle;
    final value = this.value;
    final trailing = this.trailing;
    final titleStyle =
        this.titleStyle ??
        AppTextStyle.title2
            .of(context)
            .copyWith(color: colorScheme.onSurface);
    final valueStyle = AppTextStyle.title2
        .of(context)
        .copyWith(color: valueColor ?? colorScheme.onSurface);
    return TvFocusable(
      focusNode: focusNode,
      onPressed: onPressed,
      color: color,
      shape: AppShape.xl,
      height: tvRowHeight,
      padding: const EdgeInsets.symmetric(horizontal: 28),
      semanticLabel: subtitle == null ? title : '$title, $subtitle',
      child: Row(
        children: [
          if (glyph != null) ...[
            GlyphIcon(glyph, size: 32, color: colorScheme.onSurfaceVariant),
            const SizedBox(width: 24),
          ],
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: titleStyle,
                ),
                if (subtitle != null) ...[
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTextStyle.body
                        .of(context)
                        .copyWith(color: colorScheme.onSurfaceVariant),
                  ),
                ],
              ],
            ),
          ),
          if (value != null) ...[
            const SizedBox(width: 24),
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Text(
                value,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.end,
                style: valueStyle,
              ),
            ),
          ],
          if (selected) ...[
            const SizedBox(width: 16),
            const SelectionCheck(),
          ],
          if (preferred) ...[
            const SizedBox(width: 12),
            SelectionBadge.preferred(inUse: selected),
          ],
          if (trailing != null) ...[
            const SizedBox(width: 16),
            trailing,
          ] else if (showChevron) ...[
            const SizedBox(width: 16),
            GlyphIcon(
              AppGlyphs.chevronForward,
              size: 28,
              color: colorScheme.onSurfaceVariant,
            ),
          ],
        ],
      ),
    );
  }
}
