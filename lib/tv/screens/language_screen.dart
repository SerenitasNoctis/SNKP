import 'package:fl_clash/common/common.dart';
import 'package:fl_clash/l10n/l10n.dart';
import 'package:fl_clash/providers/providers.dart';
import 'package:fl_clash/tv/tv_metrics.dart';
import 'package:fl_clash/tv/widgets/tv_focus_scope.dart';
import 'package:fl_clash/tv/widgets/tv_list.dart';
import 'package:fl_clash/tv/widgets/tv_screen.dart';
import 'package:fl_clash/ui/icons/icons.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

class LanguageScreen extends ConsumerStatefulWidget {
  const LanguageScreen({super.key});

  @override
  ConsumerState<LanguageScreen> createState() => _LanguageScreenState();
}

class _LanguageScreenState extends ConsumerState<LanguageScreen> {
  final TvFocusMemory _rowMemory = TvFocusMemory();

  @override
  void dispose() {
    _rowMemory.dispose();
    super.dispose();
  }

  void _select(Locale? locale) {
    ref
        .read(appSettingProvider.notifier)
        .update((state) => state.copyWith(locale: locale?.toString()));
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final appLocalizations = context.appLocalizations;
    final metrics = TvMetrics.of(context);
    final locale = ref.watch(
      appSettingProvider.select((state) => state.locale),
    );
    final current = getLocaleForString(locale);
    final options = <Locale?>[
      null,
      ...AppLocalizations.delegate.supportedLocales,
    ];
    final target = options.contains(current) ? current : null;
    final targetKey = target?.toString() ?? '__default__';
    _rowMemory.prune({
      for (final item in options) item?.toString() ?? '__default__',
    });

    return TvScaffold(
      title: appLocalizations.language,
      child: TvFocusScope(
        focusNode: _rowMemory.nodeFor(targetKey),
        child: Center(
          child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: metrics.contentMaxWidth),
            child: SingleChildScrollView(
              padding: const EdgeInsets.only(bottom: tvGap),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (var index = 0; index < options.length; index++) ...[
                    if (index > 0) const SizedBox(height: 10),
                    TvListRow(
                      compact: true,
                      glyph: AppGlyphs.language,
                      title:
                          options[index]?.label ?? appLocalizations.defaultText,
                      selected: options[index] == current,
                      showChevron: false,
                      focusNode: _rowMemory.nodeFor(
                        options[index]?.toString() ?? '__default__',
                      ),
                      onPressed: () => _select(options[index]),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
