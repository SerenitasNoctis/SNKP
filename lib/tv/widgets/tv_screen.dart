import 'package:fl_clash/common/common.dart';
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
    this.canPop = true,
    this.actions,
  });

  final Widget child;
  final String? title;
  final bool canPop;
  final Widget? actions;

  @override
  Widget build(BuildContext context) {
    final title = this.title;
    return Scaffold(
      backgroundColor: const Color(0xFF0E1129),
      body: SafeArea(
        child: Stack(
          fit: StackFit.expand,
          children: [
            // One cached layer for the blurred aurora and its scrim: focus
            // changes and state updates in the content above never repaint it.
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
                child: Padding(
                  padding: const EdgeInsets.all(tvScreenMargin),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (title != null) ...[
                        _TvHeader(
                          title: title,
                          canPop: canPop,
                          actions: actions,
                        ),
                        const SizedBox(height: tvGap),
                      ],
                      Expanded(child: child),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Dims the aurora under the content so rows and text stay readable over its
/// brightest curtains, while leaving the colour visible at the edges.
class _TvScrim extends StatelessWidget {
  const _TvScrim();

  @override
  Widget build(BuildContext context) {
    return const IgnorePointer(
      child: DecoratedBox(
        key: ValueKey('tv_scrim'),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              Color(0x99080B1E),
              Color(0xB30E1129),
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
    required this.canPop,
    this.actions,
  });

  final String title;
  final bool canPop;
  final Widget? actions;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        if (canPop) ...[
          TvButton(
            glyph: AppGlyphs.arrowBack,
            circular: true,
            size: 64,
            semanticLabel: context.appLocalizations.back,
            onPressed: () {
              Navigator.maybeOf(context)?.maybePop();
            },
          ),
          const SizedBox(width: tvGap),
        ],
        Expanded(
          child: Text(
            title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppTextStyle.largeTitle.of(context, emphasized: true),
          ),
        ),
        if (actions != null) ...[
          const SizedBox(width: tvGap),
          actions!,
        ],
      ],
    );
  }
}
