import 'package:fl_clash/tv/theme/tv_theme.dart';
import 'package:fl_clash/tv/tv_metrics.dart';
import 'package:fl_clash/ui/ui.dart';
import 'package:material_ui/material_ui.dart';

/// A grouped surface for related TV rows or summary blocks.
class TvCard extends StatelessWidget {
  const TvCard({
    super.key,
    required this.child,
    this.padding,
    this.color,
    this.shape = AppShape.xl,
  });

  final Widget child;
  final EdgeInsetsGeometry? padding;
  final Color? color;
  final OutlinedBorder shape;

  @override
  Widget build(BuildContext context) {
    final level = context.raisedSurfaceLevel;
    final resolvedPadding = padding ?? EdgeInsets.all(TvMetrics.of(context).cardPadding);
    return DecoratedBox(
      decoration: ShapeDecoration(
        color: color ?? level.colorOf(context.colorScheme),
        shape: shape,
      ),
      child: SurfaceScope(
        level: level,
        child: Padding(padding: resolvedPadding, child: child),
      ),
    );
  }
}

/// A card of rows separated by the subtle hairline a grouped run uses.
class TvRowGroup extends StatelessWidget {
  const TvRowGroup({
    super.key,
    required this.children,
    this.padding = const EdgeInsets.all(8),
  });

  final List<Widget> children;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    final tokens = TvThemeTokens.of(context);
    return TvCard(
      padding: padding,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          for (var index = 0; index < children.length; index++) ...[
            if (index > 0)
              Divider(
                height: 1,
                thickness: 1,
                indent: 20,
                endIndent: 20,
                color: tokens.dividerColor,
              ),
            children[index],
          ],
        ],
      ),
    );
  }
}

/// Small pill badge used for mode, status or counters inside TV cards/headers.
class TvStatusBadge extends StatelessWidget {
  const TvStatusBadge({
    super.key,
    required this.label,
    required this.color,
    required this.foregroundColor,
    this.dot = false,
  });

  final String label;
  final Color color;
  final Color foregroundColor;
  final bool dot;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: ShapeDecoration(
        color: color,
        shape: AppShape.full,
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          spacing: 8,
          children: [
            if (dot)
              SizedBox.square(
                dimension: 8,
                child: DecoratedBox(
                  decoration: ShapeDecoration(
                    color: foregroundColor,
                    shape: AppShape.circle,
                  ),
                ),
              ),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TvTypography.badge(context).copyWith(color: foregroundColor),
            ),
          ],
        ),
      ),
    );
  }
}
