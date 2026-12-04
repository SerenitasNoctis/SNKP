import 'dart:async';

import 'package:fl_clash/common/common.dart';
import 'package:fl_clash/enum/enum.dart';
import 'package:fl_clash/providers/providers.dart';
import 'package:fl_clash/tv/tv_metrics.dart';
import 'package:fl_clash/tv/widgets/tv_card.dart';
import 'package:fl_clash/tv/widgets/tv_list.dart';
import 'package:fl_clash/tv/widgets/tv_screen.dart';
import 'package:fl_clash/ui/icons/icons.dart';
import 'package:fl_clash/ui/ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'access_screen.dart';
import 'language_screen.dart';

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  void _push(BuildContext context, Widget screen) {
    unawaited(
      Navigator.of(context).push<void>(
        CommonRoute<void>(builder: (_) => screen),
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final appLocalizations = context.appLocalizations;
    final tunEnabled = ref.watch(
      patchClashConfigProvider.select((state) => state.tun.enable),
    );
    final locale = ref.watch(
      appSettingProvider.select((state) => state.locale),
    );
    final autoRun = ref.watch(
      appSettingProvider.select((state) => state.autoRun),
    );
    final currentLocale = getLocaleForString(locale);
    return TvScaffold(
      title: appLocalizations.settings,
      child: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: tvReadingWidth),
          child: SingleChildScrollView(
            padding: const EdgeInsets.only(bottom: tvGap),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const _ModeCard(),
                const SizedBox(height: tvGap),
                TvRowGroup(
                  children: [
                    TvListRow(
                      glyph: AppGlyphs.vpn,
                      title: appLocalizations.tun,
                      color: Colors.transparent,
                      trailing: ExcludeFocus(
                        child: IgnorePointer(
                          child: CommonSwitch(
                            value: tunEnabled,
                            onChanged: (value) {
                              ref
                                  .read(patchClashConfigProvider.notifier)
                                  .update(
                                    (state) =>
                                        state.copyWith.tun(enable: value),
                                  );
                            },
                          ),
                        ),
                      ),
                      onPressed: () {
                        ref
                            .read(patchClashConfigProvider.notifier)
                            .update(
                              (state) => state.copyWith.tun(
                                enable: !state.tun.enable,
                              ),
                            );
                      },
                    ),
                    TvListRow(
                      glyph: AppGlyphs.bolt,
                      title: appLocalizations.autoRun,
                      color: Colors.transparent,
                      trailing: ExcludeFocus(
                        child: IgnorePointer(
                          child: CommonSwitch(
                            value: autoRun,
                            onChanged: (value) {
                              ref
                                  .read(appSettingProvider.notifier)
                                  .update(
                                    (state) => state.copyWith(autoRun: value),
                                  );
                            },
                          ),
                        ),
                      ),
                      onPressed: () {
                        ref
                            .read(appSettingProvider.notifier)
                            .update(
                              (state) =>
                                  state.copyWith(autoRun: !state.autoRun),
                            );
                      },
                    ),
                    TvListRow(
                      glyph: AppGlyphs.language,
                      title: appLocalizations.language,
                      value: currentLocale?.label ?? appLocalizations.defaultText,
                      color: Colors.transparent,
                      onPressed: () => _push(context, const LanguageScreen()),
                    ),
                    TvListRow(
                      glyph: AppGlyphs.appsList,
                      title: appLocalizations.accessControl,
                      color: Colors.transparent,
                      onPressed: () => _push(context, const AccessScreen()),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ModeCard extends ConsumerWidget {
  const _ModeCard();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final appLocalizations = context.appLocalizations;
    final colorScheme = context.colorScheme;
    final mode = ref.watch(
      patchClashConfigProvider.select((state) => state.mode),
    );
    return TvCard(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              GlyphIcon(
                AppGlyphs.rules,
                size: 32,
                color: colorScheme.onSurfaceVariant,
              ),
              const SizedBox(width: 16),
              Text(
                appLocalizations.mode,
                style: AppTextStyle.title2.of(context),
              ),
            ],
          ),
          const SizedBox(height: 20),
          SizedBox(
            height: 64,
            child: FittedBox(
              fit: BoxFit.contain,
              child: SizedBox(
                width: 520,
                height: 44,
                child: SegmentedControl<Mode>(
                  segments: [
                    for (final mode in Mode.values) (mode, mode.label),
                  ],
                  value: mode,
                  onChanged: (next) {
                    if (next == mode) {
                      return;
                    }
                    ref.read(setupActionProvider.notifier).changeMode(next);
                  },
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
