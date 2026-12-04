import 'dart:async';

import 'package:fl_clash/common/common.dart';
import 'package:fl_clash/enum/enum.dart';
import 'package:fl_clash/models/models.dart';
import 'package:fl_clash/providers/providers.dart';
import 'package:fl_clash/tv/tv_metrics.dart';
import 'package:fl_clash/tv/widgets/tv_button.dart';
import 'package:fl_clash/tv/widgets/tv_focus_scope.dart';
import 'package:fl_clash/tv/widgets/tv_list.dart';
import 'package:fl_clash/tv/widgets/tv_screen.dart';
import 'package:fl_clash/ui/icons/icons.dart';
import 'package:fl_clash/ui/ui.dart';
import 'package:fl_clash/views/profiles/add.dart';
import 'package:fl_clash/views/profiles/edit.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

class ProfilesScreen extends ConsumerStatefulWidget {
  const ProfilesScreen({super.key});

  @override
  ConsumerState<ProfilesScreen> createState() => _ProfilesScreenState();
}

class _ProfilesScreenState extends ConsumerState<ProfilesScreen> {
  final FocusNode _targetFocus = FocusNode(debugLabel: 'tv_profiles_target');
  final Map<int, FocusNode> _rowFocus = {};

  /// Only the header actions listen to this, so moving focus between rows
  /// never rebuilds the list.
  final ValueNotifier<int?> _focusedId = ValueNotifier(null);

  @override
  void initState() {
    super.initState();
    _targetFocus.addListener(_onTargetFocus);
  }

  @override
  void dispose() {
    _targetFocus.removeListener(_onTargetFocus);
    _targetFocus.dispose();
    _focusedId.dispose();
    for (final node in _rowFocus.values) {
      node.dispose();
    }
    super.dispose();
  }

  void _onTargetFocus() {
    if (!_targetFocus.hasFocus || !mounted) {
      return;
    }
    final profiles = ref.read(profilesProvider);
    final currentId = ref.read(currentProfileIdProvider);
    final fallbackId = profiles.isEmpty ? null : profiles.first.id;
    final targetId = profiles.any((profile) => profile.id == currentId)
        ? currentId
        : fallbackId;
    if (targetId != null) {
      _focusedId.value = targetId;
    }
  }

  FocusNode _focusNodeOf(int id) {
    return _rowFocus.putIfAbsent(id, () {
      final node = FocusNode(debugLabel: 'tv_profiles_row_$id');
      node.addListener(() {
        if (node.hasFocus && mounted) {
          _focusedId.value = id;
        }
      });
      return node;
    });
  }

  Profile? get _focusedProfile {
    final id = _focusedId.value;
    if (id == null) {
      return null;
    }
    for (final profile in ref.read(profilesProvider)) {
      if (profile.id == id) {
        return profile;
      }
    }
    return null;
  }

  void _select(int profileId) {
    ref.read(currentProfileIdProvider.notifier).value = profileId;
    Navigator.of(context).pop();
  }

  void _edit(Profile profile) {
    unawaited(
      Navigator.of(context).push<void>(
        CommonRoute<void>(builder: (_) => EditProfileView(profile: profile)),
      ),
    );
  }

  Future<void> _delete(Profile profile) async {
    final action = ref.read(profilesActionProvider.notifier);
    final appLocalizations = context.appLocalizations;
    final users = await action.providerUsers(profile);
    final res = await dialogs.showMessage(
      title: appLocalizations.tip,
      message: TextSpan(
        text: users.isEmpty
            ? appLocalizations.deleteTip(appLocalizations.profile)
            : appLocalizations.providerInUse(
                profile.realLabel,
                users.map((item) => item.realLabel).join(', '),
              ),
      ),
      destructive: true,
      confirmText: appLocalizations.delete,
    );
    if (res == true) {
      await action.deleteProfile(profile.id);
    }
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
        : SingleChildScrollView(
            // A scroll view over an eager column lays out every row, so focus
            // can reach the last one and the list scrolls as it moves down.
            padding: const EdgeInsets.only(bottom: tvGap),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (var index = 0; index < profiles.length; index++) ...[
                  if (index > 0) const SizedBox(height: 12),
                  TvListRow(
                    glyph: AppGlyphs.profiles,
                    title: profiles[index].realLabel,
                    subtitle: _typeLabel(context, profiles[index].type),
                    selected: profiles[index].id == currentId,
                    showChevron: false,
                    focusNode: profiles[index].id == targetId
                        ? _targetFocus
                        : _focusNodeOf(profiles[index].id),
                    onPressed: () => _select(profiles[index].id),
                  ),
                ],
              ],
            ),
          );
    return TvScaffold(
      title: appLocalizations.profiles,
      actions: ValueListenableBuilder<int?>(
        valueListenable: _focusedId,
        builder: (context, _, _) {
          final focused = _focusedProfile;
          return Row(
            mainAxisSize: MainAxisSize.min,
            spacing: tvGap,
            children: [
              AddProfileMenu(
                builder: (open) => TvButton(
                  glyph: AppGlyphs.addCircle,
                  circular: true,
                  size: 64,
                  semanticLabel: appLocalizations.addProfile,
                  onPressed: open,
                ),
              ),
              TvButton(
                glyph: AppGlyphs.edit,
                circular: true,
                size: 64,
                semanticLabel: appLocalizations.edit,
                onPressed: focused == null ? null : () => _edit(focused),
              ),
              TvButton(
                glyph: AppGlyphs.delete,
                circular: true,
                size: 64,
                semanticLabel: appLocalizations.delete,
                onPressed: focused == null ? null : () => _delete(focused),
              ),
            ],
          );
        },
      ),
      child: profiles.isEmpty
          ? content
          : TvFocusScope(focusNode: _targetFocus, child: content),
    );
  }
}
