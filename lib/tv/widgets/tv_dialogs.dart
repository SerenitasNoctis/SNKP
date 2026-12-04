import 'dart:async';

import 'package:fl_clash/tv/theme/tv_theme.dart';
import 'package:fl_clash/tv/tv_metrics.dart';
import 'package:fl_clash/tv/widgets/tv_button.dart';
import 'package:fl_clash/tv/widgets/tv_focus_scope.dart';
import 'package:fl_clash/tv/widgets/tv_list.dart';
import 'package:fl_clash/ui/icons/icons.dart';
import 'package:fl_clash/ui/ui.dart';
import 'package:material_ui/material_ui.dart';

class TvDialogAction {
  const TvDialogAction({
    required this.label,
    required this.onPressed,
    this.glyph,
    this.filled = false,
    this.destructive = false,
    this.autofocus = false,
  });

  final String label;
  final VoidCallback onPressed;
  final Glyph? glyph;
  final bool filled;
  final bool destructive;
  final bool autofocus;
}

/// Modal dialog tailored for Android TV remote control (D-pad + Back).
Future<T?> showTvDialog<T>({
  required BuildContext context,
  required String title,
  String? message,
  Widget? content,
  List<TvDialogAction> actions = const [],
  bool dismissible = true,
}) {
  return showCommonDialogOrTv<T>(
    context: context,
    dismissible: dismissible,
    child: _TvModalDialog(
      title: title,
      message: message,
      content: content,
      actions: actions,
    ),
  );
}

Future<T?> showCommonDialogOrTv<T>({
  required BuildContext context,
  required Widget child,
  bool dismissible = true,
}) {
  return showFloatingDialog<T>(
    context: context,
    dismissible: dismissible,
    child: child,
  );
}

class _TvModalDialog extends StatefulWidget {
  const _TvModalDialog({
    required this.title,
    this.message,
    this.content,
    required this.actions,
  });

  final String title;
  final String? message;
  final Widget? content;
  final List<TvDialogAction> actions;

  @override
  State<_TvModalDialog> createState() => _TvModalDialogState();
}

class _TvModalDialogState extends State<_TvModalDialog> {
  final FocusNode _primaryFocus = FocusNode(debugLabel: 'tv_dialog_primary');

  @override
  void dispose() {
    _primaryFocus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final tokens = TvThemeTokens.of(context);
    final metrics = TvMetrics.of(context);
    final colorScheme = tokens.colorScheme;
    final defaultIndex = widget.actions.indexWhere((a) => a.autofocus || a.filled);
    final focusIndex = defaultIndex >= 0 ? defaultIndex : 0;

    return Center(
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: metrics.isCompact ? 560 : 640,
          maxHeight: MediaQuery.sizeOf(context).height * 0.84,
        ),
        child: Material(
          type: MaterialType.transparency,
          child: DecoratedBox(
            decoration: ShapeDecoration(
              color: tokens.floatingBackground,
              shape: AppShape.xxl.copyWith(
                side: BorderSide(color: tokens.dividerColor, width: 1),
              ),
              shadows: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: tokens.isDark ? 0.55 : 0.22),
                  blurRadius: 32,
                  spreadRadius: 4,
                ),
              ],
            ),
            child: SurfaceScope(
              level: SurfaceLevel.floatingOf(colorScheme),
              child: Padding(
                padding: EdgeInsets.all(metrics.isCompact ? 24 : 32),
                child: TvFocusScope(
                  focusNode: _primaryFocus,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        widget.title,
                        style: TvTypography.cardTitle(
                          context,
                          compact: metrics.isCompact,
                        ),
                      ),
                      if (widget.message != null && widget.message!.isNotEmpty) ...[
                        const SizedBox(height: 12),
                        Flexible(
                          child: SingleChildScrollView(
                            child: Text(
                              widget.message!,
                              style: TvTypography.rowSubtitle(context).copyWith(
                                color: colorScheme.onSurfaceVariant,
                              ),
                            ),
                          ),
                        ),
                      ],
                      if (widget.content != null) ...[
                        const SizedBox(height: 16),
                        Flexible(child: widget.content!),
                      ],
                      if (widget.actions.isNotEmpty) ...[
                        SizedBox(height: metrics.gap),
                        for (var i = 0; i < widget.actions.length; i++) ...[
                          if (i > 0) const SizedBox(height: 10),
                          _DialogActionButton(
                            action: widget.actions[i],
                            focusNode: i == focusIndex ? _primaryFocus : null,
                          ),
                        ],
                      ],
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _DialogActionButton extends StatelessWidget {
  const _DialogActionButton({
    required this.action,
    this.focusNode,
  });

  final TvDialogAction action;
  final FocusNode? focusNode;

  @override
  Widget build(BuildContext context) {
    final colorScheme = context.colorScheme;
    final Color? bg;
    final Color? fg;
    if (action.destructive) {
      bg = action.filled ? colorScheme.destructive : colorScheme.errorContainer;
      fg = action.filled ? Colors.white : colorScheme.onErrorContainer;
    } else if (action.filled) {
      bg = colorScheme.primary;
      fg = colorScheme.onPrimary;
    } else {
      bg = null;
      fg = null;
    }
    return TvButton(
      focusNode: focusNode,
      glyph: action.glyph ?? (action.filled ? AppGlyphs.check : AppGlyphs.close),
      label: action.label,
      filled: action.filled || action.destructive,
      color: bg,
      foregroundColor: fg,
      onPressed: action.onPressed,
    );
  }
}

class TvMenuOption {
  const TvMenuOption({
    required this.label,
    this.subtitle,
    this.glyph,
    this.selected = false,
    this.destructive = false,
    required this.onSelected,
  });

  final String label;
  final String? subtitle;
  final Glyph? glyph;
  final bool selected;
  final bool destructive;
  final VoidCallback onSelected;
}

/// D-pad friendly context / option picker modal for TV.
Future<void> showTvMenuDialog({
  required BuildContext context,
  required String title,
  String? subtitle,
  required List<TvMenuOption> options,
}) {
  return showFloatingDialog<void>(
    context: context,
    child: _TvMenuDialog(
      title: title,
      subtitle: subtitle,
      options: options,
    ),
  );
}

class _TvMenuDialog extends StatefulWidget {
  const _TvMenuDialog({
    required this.title,
    this.subtitle,
    required this.options,
  });

  final String title;
  final String? subtitle;
  final List<TvMenuOption> options;

  @override
  State<_TvMenuDialog> createState() => _TvMenuDialogState();
}

class _TvMenuDialogState extends State<_TvMenuDialog> {
  final FocusNode _initialFocus = FocusNode(debugLabel: 'tv_menu_initial');

  @override
  void dispose() {
    _initialFocus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final tokens = TvThemeTokens.of(context);
    final metrics = TvMetrics.of(context);
    final selectedIndex = widget.options.indexWhere((o) => o.selected);
    final targetIndex = selectedIndex >= 0 ? selectedIndex : 0;

    return Center(
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: metrics.isCompact ? 560 : 660,
          maxHeight: MediaQuery.sizeOf(context).height * 0.82,
        ),
        child: Material(
          type: MaterialType.transparency,
          child: DecoratedBox(
            decoration: ShapeDecoration(
              color: tokens.floatingBackground,
              shape: AppShape.xxl.copyWith(
                side: BorderSide(color: tokens.dividerColor, width: 1),
              ),
              shadows: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: tokens.isDark ? 0.55 : 0.22),
                  blurRadius: 32,
                  spreadRadius: 4,
                ),
              ],
            ),
            child: SurfaceScope(
              level: SurfaceLevel.floatingOf(tokens.colorScheme),
              child: Padding(
                padding: EdgeInsets.all(metrics.isCompact ? 22 : 28),
                child: TvFocusScope(
                  focusNode: _initialFocus,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        widget.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TvTypography.cardTitle(
                          context,
                          compact: metrics.isCompact,
                        ),
                      ),
                      if (widget.subtitle != null && widget.subtitle!.isNotEmpty) ...[
                        const SizedBox(height: 4),
                        Text(
                          widget.subtitle!,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TvTypography.caption(context),
                        ),
                      ],
                      const SizedBox(height: 16),
                      Flexible(
                        child: SingleChildScrollView(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              for (var i = 0; i < widget.options.length; i++) ...[
                                if (i > 0) const SizedBox(height: 8),
                                TvListRow(
                                  focusNode: i == targetIndex ? _initialFocus : null,
                                  compact: true,
                                  glyph: widget.options[i].glyph,
                                  title: widget.options[i].label,
                                  subtitle: widget.options[i].subtitle,
                                  selected: widget.options[i].selected,
                                  showChevron: false,
                                  titleStyle: widget.options[i].destructive
                                      ? TvTypography.rowTitle(
                                          context,
                                          compact: true,
                                        ).copyWith(
                                          color: tokens.colorScheme.destructive,
                                        )
                                      : null,
                                  onPressed: () {
                                    Navigator.of(context).pop();
                                    unawaited(
                                      Future<void>.microtask(
                                        widget.options[i].onSelected,
                                      ),
                                    );
                                  },
                                ),
                              ],
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Standardized empty / loading / error panel for TV screens.
class TvStatePanel extends StatelessWidget {
  const TvStatePanel({
    super.key,
    required this.glyph,
    required this.title,
    this.description,
    this.actionLabel,
    this.actionGlyph,
    this.onAction,
    this.actionFocusNode,
    this.loading = false,
    this.isError = false,
  });

  final Glyph glyph;
  final String title;
  final String? description;
  final String? actionLabel;
  final Glyph? actionGlyph;
  final VoidCallback? onAction;
  final FocusNode? actionFocusNode;
  final bool loading;
  final bool isError;

  @override
  Widget build(BuildContext context) {
    final tokens = TvThemeTokens.of(context);
    final metrics = TvMetrics.of(context);
    final colorScheme = tokens.colorScheme;
    final iconColor = isError ? colorScheme.error : colorScheme.onSurfaceVariant;
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 680),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (loading)
              CommonCircleLoading(size: 64, color: colorScheme.primary)
            else
              DecoratedBox(
                decoration: ShapeDecoration(
                  color: isError
                      ? colorScheme.errorContainer
                      : tokens.cardBackground,
                  shape: AppShape.xxl,
                ),
                child: Padding(
                  padding: const EdgeInsets.all(22),
                  child: GlyphIcon(
                    glyph,
                    size: 56,
                    color: isError ? colorScheme.onErrorContainer : iconColor,
                  ),
                ),
              ),
            const SizedBox(height: 20),
            Text(
              title,
              textAlign: TextAlign.center,
              style: TvTypography.cardTitle(context, compact: metrics.isCompact),
            ),
            if (description != null && description!.isNotEmpty) ...[
              const SizedBox(height: 8),
              Text(
                description!,
                textAlign: TextAlign.center,
                style: TvTypography.rowSubtitle(context).copyWith(
                  color: colorScheme.onSurfaceVariant,
                ),
              ),
            ],
            if (actionLabel != null && onAction != null) ...[
              SizedBox(height: metrics.gap),
              TvButton(
                focusNode: actionFocusNode,
                glyph: actionGlyph ?? AppGlyphs.refresh,
                label: actionLabel,
                filled: true,
                onPressed: onAction,
              ),
            ],
          ],
        ),
      ),
    );
  }
}
