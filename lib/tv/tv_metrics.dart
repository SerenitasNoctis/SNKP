import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

enum TvLayoutScale { compact, standard, spacious }

@immutable
class TvMetrics {
  const TvMetrics._({
    required this.scale,
    required this.screenMargin,
    required this.verticalMargin,
    required this.navWidth,
    required this.navCollapsedWidth,
    required this.gap,
    required this.sectionGap,
    required this.rowHeight,
    required this.compactRowHeight,
    required this.vpnButtonSize,
    required this.contentMaxWidth,
    required this.cardPadding,
    required this.headerHeight,
    required this.chipHeight,
    required this.focusRingWidth,
  });

  factory TvMetrics.of(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final shortSide = math.min(size.width, size.height);
    final safeX = (size.width * 0.055).roundToDouble();
    final safeY = (size.height * 0.055).roundToDouble();
    if (shortSide < 800 || size.width < 1100) {
      return TvMetrics._(
        scale: TvLayoutScale.compact,
        screenMargin: math.max(36.0, safeX),
        verticalMargin: math.max(32.0, safeY),
        navWidth: 224,
        navCollapsedWidth: 76,
        gap: 16,
        sectionGap: 24,
        rowHeight: 74,
        compactRowHeight: 62,
        vpnButtonSize: 168,
        contentMaxWidth: 960,
        cardPadding: 18,
        headerHeight: 56,
        chipHeight: 48,
        focusRingWidth: 2.5,
      );
    }
    if (shortSide >= 1200 && size.width >= 2200) {
      return TvMetrics._(
        scale: TvLayoutScale.spacious,
        screenMargin: math.max(72.0, safeX),
        verticalMargin: math.max(60.0, safeY),
        navWidth: 296,
        navCollapsedWidth: 88,
        gap: 24,
        sectionGap: 36,
        rowHeight: 88,
        compactRowHeight: 72,
        vpnButtonSize: 220,
        contentMaxWidth: 1320,
        cardPadding: 24,
        headerHeight: 64,
        chipHeight: 56,
        focusRingWidth: 3.0,
      );
    }
    return TvMetrics._(
      scale: TvLayoutScale.standard,
      screenMargin: math.max(56.0, safeX),
      verticalMargin: math.max(48.0, safeY),
      navWidth: 260,
      navCollapsedWidth: 80,
      gap: 20,
      sectionGap: 28,
      rowHeight: 80,
      compactRowHeight: 66,
      vpnButtonSize: 196,
      contentMaxWidth: 1120,
      cardPadding: 20,
      headerHeight: 60,
      chipHeight: 52,
      focusRingWidth: 2.5,
    );
  }

  final TvLayoutScale scale;
  final double screenMargin;
  final double verticalMargin;
  final double navWidth;
  final double navCollapsedWidth;
  final double gap;
  final double sectionGap;
  final double rowHeight;
  final double compactRowHeight;
  final double vpnButtonSize;
  final double contentMaxWidth;
  final double cardPadding;
  final double headerHeight;
  final double chipHeight;
  final double focusRingWidth;

  EdgeInsets get screenPadding => EdgeInsets.symmetric(
    horizontal: screenMargin,
    vertical: verticalMargin,
  );

  bool get isCompact => scale == TvLayoutScale.compact;
}

const tvScreenMargin = 44.0;
const tvRowHeight = 80.0;
const tvButtonSize = 196.0;
const tvGap = 20.0;
const tvSectionGap = 28.0;
const tvReadingWidth = 1040.0;
