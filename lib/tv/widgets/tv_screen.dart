import 'package:fl_clash/common/common.dart';
import 'package:fl_clash/tv/theme/tv_theme.dart';
import 'package:fl_clash/tv/tv_metrics.dart';
import 'package:fl_clash/tv/widgets/tv_aurora.dart';
import 'package:fl_clash/tv/widgets/tv_button.dart';
import 'package:fl_clash/ui/icons/icons.dart';
import 'package:fl_clash/ui/ui.dart';
import 'package:material_ui/material_ui.dart';

class TvScaffold extends StatelessWidget {
  const TvScaffold({
    super.key,
    required this.child,
    this.title,
    this.subtitle,
    this.canPop = true,
    this.onBack,
    this.actions,
    this.sidebar,
    this.bottomBar,
    this.backFocusNode,
  });

  final Widget child;
  final String? title;
  final String? subtitle;
  final bool canPop;
  final VoidCallback? onBack;
  final Widget? actions;
  final Widget? sidebar;
  final Widget? bottomBar;
  final FocusNode? backFocusNode;

  @override
  Widget build(BuildContext context) {
    final tokens = TvThemeTokens.of(context);
    final metrics = TvMetrics.of(context);
    final titleText = title;

    final bodyContent = Padding(
      padding: EdgeInsets.all(metrics.screenMargin),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (titleText != null) ...[
            _TvHeader(
              title: titleText,
              subtitle: subtitle,
              canPop: canPop,
              onBack: onBack,
              backFocusNode: backFocusNode,
              actions: actions,
            ),
            SizedBox(height: metrics.gap),
          ],
          Expanded(child: child),
          if (bottomBar != null) ...[
            SizedBox(height: metrics.gap * 0.75),
            bottomBar!,
          ],
        ],
      ),
    );

    return Scaffold(
      backgroundColor: tokens.pageBackground,
      body: SafeArea(
        child: Stack(
          fit: StackFit.expand,
          children: [
            const RepaintBoundary(
              child: Stack(
                fit: StackFit.expand,
                children: [
                  TvAuroraBackground(),
                  _TvScrim(),
                ],
              ),
            ),
            PageFocusScope(
              child: FocusTraversalGroup(
                policy: PageTraversalPolicy(),
                child: sidebar == null
                    ? bodyContent
                    : Row(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          sidebar!,
                          Expanded(child: bodyContent),
                        ],
                      ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _TvScrim extends StatelessWidget {
  const _TvScrim();

  @override
  Widget build(BuildContext context) {
    final tokens = TvThemeTokens.of(context);
    final alphaTop = tokens.isDark ? 0.48 : 0.62;
    final alphaBottom = tokens.isDark ? 0.64 : 0.78;
    return IgnorePointer(
      child: DecoratedBox(
        key: const ValueKey('tv_scrim'),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              tokens.pageBackground.withValues(alpha: alphaTop),
              tokens.pageBackground.withValues(alpha: alphaBottom),
            ],
          ),
        ),
      ),
    );
  }
}

class _TvHeader extends StatelessWidget {
  const _TvHeader({
    required this.title,
    this.subtitle,
    required this.canPop,
    this.onBack,
    this.backFocusNode,
    this.actions,
  });

  final String title;
  final String? subtitle;
  final bool canPop;
  final VoidCallback? onBack;
  final FocusNode? backFocusNode;
  final Widget? actions;

  @override
  Widget build(BuildContext context) {
    final metrics = TvMetrics.of(context);
    final tokens = TvThemeTokens.of(context);
    final subtitleText = subtitle;
    return Row(
      children: [
        if (canPop) ...[
          TvButton(
            focusNode: backFocusNode,
            glyph: AppGlyphs.arrowBack,
            circular: true,
            size: metrics.headerHeight,
            semanticLabel: context.appLocalizations.back,
            onPressed: onBack ?? () => Navigator.maybeOf(context)?.maybePop(),
          ),
          SizedBox(width: metrics.gap),
        ],
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TvTypography.pageTitle(
                  context,
                  compact: metrics.isCompact,
                ),
              ),
              if (subtitleText != null && subtitleText.isNotEmpty) ...[
                const SizedBox(height: 2),
                Text(
                  subtitleText,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TvTypography.caption(context).copyWith(
                    color: tokens.colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ],
          ),
        ),
        if (actions != null) ...[
          SizedBox(width: metrics.gap),
          actions!,
        ],
      ],
    );
  }
}
