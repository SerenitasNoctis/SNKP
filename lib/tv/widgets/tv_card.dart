import 'package:fl_clash/ui/ui.dart';
import 'package:material_ui/material_ui.dart';

/// A grouped surface for related rows. Rows placed inside it use the block
/// fill one level above the card, as every other grouped run does.
class TvCard extends StatelessWidget {
  const TvCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(8),
  });

  final Widget child;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    final level = context.raisedSurfaceLevel;
    return DecoratedBox(
      decoration: ShapeDecoration(
        color: level.colorOf(context.colorScheme),
        shape: AppShape.xl,
      ),
      child: SurfaceScope(
        level: level,
        child: Padding(padding: padding, child: child),
      ),
    );
  }
}

/// A card of rows separated by the hairline a grouped run uses. Rows should
/// pass a transparent `color` so the card stays one surface; the focus ring
/// is drawn by the row itself.
class TvRowGroup extends StatelessWidget {
  const TvRowGroup({super.key, required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final colorScheme = context.colorScheme;
    return TvCard(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (var index = 0; index < children.length; index++) ...[
            if (index > 0)
              Divider(
                height: 1,
                thickness: 1,
                indent: 20,
                endIndent: 20,
                color: colorScheme.onSurface.withValues(alpha: 0.12),
              ),
            children[index],
          ],
        ],
      ),
    );
  }
}
