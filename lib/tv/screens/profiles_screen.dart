import 'package:fl_clash/common/common.dart';
import 'package:fl_clash/enum/enum.dart';
import 'package:fl_clash/models/models.dart';
import 'package:fl_clash/providers/providers.dart';
import 'package:fl_clash/tv/tv_metrics.dart';
import 'package:fl_clash/tv/widgets/tv_focus_scope.dart';
import 'package:fl_clash/tv/widgets/tv_list.dart';
import 'package:fl_clash/tv/widgets/tv_screen.dart';
import 'package:fl_clash/ui/icons/icons.dart';
import 'package:fl_clash/ui/ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

class ProfilesScreen extends ConsumerStatefulWidget {
  const ProfilesScreen({super.key});

  @override
  ConsumerState<ProfilesScreen> createState() => _ProfilesScreenState();
}

class _ProfilesScreenState extends ConsumerState<ProfilesScreen> {
  final FocusNode _targetFocus = FocusNode(debugLabel: 'tv_profiles_target');

  @override
  void dispose() {
    _targetFocus.dispose();
    super.dispose();
  }

  void _select(int profileId) {
    ref.read(currentProfileIdProvider.notifier).value = profileId;
    Navigator.of(context).pop();
  }

  String _typeLabel(BuildContext context, ProfileType type) {
    final appLocalizations = context.appLocalizations;
    return switch (type) {
      ProfileType.url => appLocalizations.remote,
      ProfileType.file => appLocalizations.local,
      ProfileType.custom => appLocalizations.custom,
    };
  }

  @override
  Widget build(BuildContext context) {
    final appLocalizations = context.appLocalizations;
    final profiles = ref.watch(profilesProvider);
    final currentId = ref.watch(currentProfileIdProvider);
    final fallbackId = profiles.isEmpty ? null : profiles.first.id;
    final targetId = profiles.any((profile) => profile.id == currentId)
        ? currentId
        : fallbackId;
    final content = profiles.isEmpty
        ? Center(
            child: Text(
              appLocalizations.nullTip(appLocalizations.profiles),
              textAlign: TextAlign.center,
              style: AppTextStyle.title3.of(context).copyWith(
                color: context.colorScheme.onSurfaceVariant,
              ),
            ),
          )
        : ListView.separated(
            padding: const EdgeInsets.only(bottom: tvGap),
            itemCount: profiles.length,
            separatorBuilder: (_, _) => const SizedBox(height: 12),
            itemBuilder: (context, index) {
              final profile = profiles[index];
              return TvListRow(
                glyph: AppGlyphs.profiles,
                title: profile.realLabel,
                subtitle: _typeLabel(context, profile.type),
                selected: profile.id == currentId,
                showChevron: false,
                focusNode: profile.id == targetId ? _targetFocus : null,
                onPressed: () => _select(profile.id),
              );
            },
          );
    return TvScaffold(
      title: appLocalizations.profiles,
      child: profiles.isEmpty
          ? content
          : TvFocusScope(focusNode: _targetFocus, child: content),
    );
  }
}
