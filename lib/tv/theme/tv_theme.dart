import 'package:fl_clash/ui/ui.dart';
import 'package:material_ui/material_ui.dart';

/// Semantic tokens for the TV experience derived from the active [ColorScheme].
/// Works in both light and dark themes with guaranteed contrast and subtle depth.
class TvThemeTokens {
  const TvThemeTokens._({
    required this.colorScheme,
    required this.isDark,
    required this.pageBackground,
    required this.chromeBackground,
    required this.cardBackground,
    required this.cardHighlight,
    required this.cardBorder,
    required this.blockBackground,
    required this.insetBackground,
    required this.floatingBackground,
    required this.dividerColor,
    required this.focusRingColor,
    required this.focusedSurfaceColor,
    required this.disabledForeground,
    required this.disabledSurface,
  });

  factory TvThemeTokens.of(BuildContext context) {
    final colorScheme = context.colorScheme;
    final isDark = colorScheme.brightness == Brightness.dark;
    final page = SurfaceLevel.page.colorOf(colorScheme);
    final card = SurfaceLevel.card.colorOf(colorScheme);
    final block = SurfaceLevel.block.colorOf(colorScheme);
    final inset = SurfaceLevel.inset.colorOf(colorScheme);
    final floating = SurfaceLevel.floatingOf(colorScheme).colorOf(colorScheme);
    final cardHighlight = isDark
        ? Color.alphaBlend(Colors.white.withValues(alpha: 0.035), card)
        : Color.alphaBlend(colorScheme.primary.withValues(alpha: 0.025), card);
    final cardBorder = isDark
        ? Colors.white.withValues(alpha: 0.09)
        : Colors.black.withValues(alpha: 0.08);
    final dividerColor = colorScheme.onSurface.withValues(
      alpha: isDark ? 0.11 : 0.09,
    );
    return TvThemeTokens._(
      colorScheme: colorScheme,
      isDark: isDark,
      pageBackground: page,
      chromeBackground: colorScheme.chromeSurface,
      cardBackground: card,
      cardHighlight: cardHighlight,
      cardBorder: cardBorder,
      blockBackground: block,
      insetBackground: inset,
      floatingBackground: floating,
      dividerColor: dividerColor,
      focusRingColor: colorScheme.primary,
      focusedSurfaceColor: Color.alphaBlend(
        colorScheme.primary.withValues(alpha: isDark ? 0.16 : 0.10),
        block,
      ),
      disabledForeground: colorScheme.onSurface.withValues(alpha: 0.42),
      disabledSurface: colorScheme.onSurface.withValues(alpha: 0.06),
    );
  }

  final ColorScheme colorScheme;
  final bool isDark;
  final Color pageBackground;
  final Color chromeBackground;
  final Color cardBackground;
  final Color cardHighlight;
  final Color cardBorder;
  final Color blockBackground;
  final Color insetBackground;
  final Color floatingBackground;
  final Color dividerColor;
  final Color focusRingColor;
  final Color focusedSurfaceColor;
  final Color disabledForeground;
  final Color disabledSurface;

  BorderSide focusSide({double width = 2.5, bool standsOff = true, Color? color}) {
    return BorderSide(
      color: color ?? focusRingColor,
      width: width,
      strokeAlign: standsOff ? 1.5 : BorderSide.strokeAlignInside,
    );
  }
}

/// Text helpers built exclusively on [AppTextStyle] so TV typography stays
/// readable from 3 metres while complying with repository typography lints.
abstract final class TvTypography {
  static TextStyle heroStatus(BuildContext context, {bool compact = false}) =>
      (compact ? AppTextStyle.title1 : AppTextStyle.display)
          .of(context, emphasized: true)
          .copyWith(letterSpacing: -0.4);

  static TextStyle pageTitle(BuildContext context, {bool compact = false}) =>
      (compact ? AppTextStyle.title1 : AppTextStyle.largeTitle)
          .of(context, emphasized: true)
          .copyWith(letterSpacing: -0.3);

  static TextStyle sectionTitle(BuildContext context) => AppTextStyle.callout
      .of(context, emphasized: true)
      .copyWith(
        color: context.colorScheme.onSurfaceVariant,
        letterSpacing: 0.3,
      );

  static TextStyle cardTitle(BuildContext context, {bool compact = false}) =>
      (compact ? AppTextStyle.title3 : AppTextStyle.title2)
          .of(context, emphasized: true);

  static TextStyle rowTitle(BuildContext context, {bool compact = false}) =>
      (compact ? AppTextStyle.headline : AppTextStyle.title3)
          .of(context, emphasized: true);

  static TextStyle rowSubtitle(BuildContext context) =>
      AppTextStyle.callout.of(context).copyWith(
            color: context.colorScheme.onSurfaceVariant,
          );

  static TextStyle value(BuildContext context, {bool compact = false}) =>
      (compact ? AppTextStyle.headline : AppTextStyle.title3)
          .of(context, emphasized: true);

  static TextStyle badge(BuildContext context) =>
      AppTextStyle.subheadline.of(context, emphasized: true);

  static TextStyle caption(BuildContext context) =>
      AppTextStyle.footnote.of(context).copyWith(
            color: context.colorScheme.onSurfaceVariant,
          );
}
