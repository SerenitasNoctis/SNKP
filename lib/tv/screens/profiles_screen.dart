import 'dart:async';

import 'package:fl_clash/common/common.dart';
import 'package:fl_clash/enum/enum.dart';
import 'package:fl_clash/models/models.dart';
import 'package:fl_clash/providers/providers.dart';
import 'package:fl_clash/state.dart';
import 'package:fl_clash/tv/theme/tv_theme.dart';
import 'package:fl_clash/tv/tv_metrics.dart';
import 'package:fl_clash/tv/widgets/tv_button.dart';
import 'package:fl_clash/tv/widgets/tv_dialogs.dart';
import 'package:fl_clash/tv/widgets/tv_focus_scope.dart';
import 'package:fl_clash/tv/widgets/tv_list.dart';
import 'package:fl_clash/tv/widgets/tv_screen.dart';
import 'package:fl_clash/ui/icons/icons.dart';
import 'package:fl_clash/views/profiles/add.dart';
import 'package:fl_clash/views/profiles/custom/custom.dart';
import 'package:fl_clash/views/profiles/edit.dart';
import 'package:fl_clash/views/profiles/preview.dart';
import 'package:fl_clash/widgets/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

class ProfilesScreen extends ConsumerStatefulWidget {
  const ProfilesScreen({super.key});

  @override
  ConsumerState<ProfilesScreen> createState() => _ProfilesScreenState();
}

class _ProfilesScreenState extends ConsumerState<ProfilesScreen> {
  final TvFocusMemory _rowMemory = TvFocusMemory();
  final FocusNode _addFocus = FocusNode(debugLabel: 'tv_profiles_add');
  final ValueNotifier<int?> _focusedId = ValueNotifier(null);
  var _revealed = false;

  @override
  void dispose() {
    _focusedId.dispose();
    _addFocus.dispose();
    _rowMemory.dispose();
    super.dispose();
  }

  FocusNode _focusNodeOf(int id) {
    final key = '$id';
    final existing = _rowMemory.nodeFor(key, debugLabel: 'tv_profiles_row_$id');
    return existing;
  }

  void _onRowFocus(int id, bool focused) {
    if (focused && mounted) {
      _rowMemory.markFocused('$id');
      _focusedId.value = id;
    }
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

  Future<void> _edit(Profile profile) async {
    _rowMemory.markFocused('${profile.id}');
    final Widget page = profile.type == ProfileType.custom
        ? CustomProfileView(profileId: profile.id)
        : EditProfileView(profile: profile);
    await Navigator.of(
      context,
    ).push<void>(CommonRoute<void>(builder: (_) => page));
    _restoreRowFocus(profile.id);
  }

  Future<void> _preview(Profile profile) async {
    _rowMemory.markFocused('${profile.id}');
    await Navigator.of(context).push<void>(
      CommonRoute<void>(builder: (_) => PreviewProfileView(profile: profile)),
    );
    _restoreRowFocus(profile.id);
  }

  Future<void> _updateProfile(Profile profile) async {
    if (profile.type != ProfileType.url) {
      return;
    }
    await globalState.loadingRun(() async {
      await ref
          .read(profilesActionProvider.notifier)
          .updateProfile(profile, showLoading: true);
    }, tag: LoadingTag.profiles);
  }

  Future<void> _updateAll(List<Profile> profiles) async {
    final appLocalizations = context.appLocalizations;
    final failures = await ref
        .read(profilesActionProvider.notifier)
        .updateUrlProfiles(profiles, showLoading: true, concurrent: true);
    dialogs.showFailures([
      for (final (:profile, :error) in failures)
        UpdatingMessage(
          label: profile.realLabel,
          message: userFacingErrorMessage(error, appLocalizations),
        ),
    ]);
  }

  Future<void> _delete(Profile profile) async {
    final action = ref.read(profilesActionProvider.notifier);
    final appLocalizations = context.appLocalizations;
    final users = await action.providerUsers(profile);
    if (!mounted) {
      return;
    }
    final res = await showTvDialog<bool>(
      context: context,
      title: appLocalizations.delete,
      message: users.isEmpty
          ? appLocalizations.deleteTip(appLocalizations.profile)
          : appLocalizations.providerInUse(
              profile.realLabel,
              users.map((item) => item.realLabel).join(', '),
            ),
      actions: [
        TvDialogAction(
          glyph: AppGlyphs.delete,
          label: appLocalizations.delete,
          destructive: true,
          filled: true,
          onPressed: () => Navigator.of(context).pop(true),
        ),
        TvDialogAction(
          glyph: AppGlyphs.close,
          label: appLocalizations.cancel,
          autofocus: true,
          onPressed: () => Navigator.of(context).pop(false),
        ),
      ],
    );
    if (res == true) {
      await action.deleteProfile(profile.id);
    }
    if (mounted) {
      final profiles = ref.read(profilesProvider);
      final target = _rowMemory.resolveTarget([
        for (final item in profiles) '${item.id}',
      ]);
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) {
          return;
        }
        if (target != null && target.canRequestFocus) {
          target.requestFocus();
        } else if (_addFocus.canRequestFocus) {
          _addFocus.requestFocus();
        }
      });
    }
  }

  Future<void> _openProfileActions(Profile profile) async {
    final appLocalizations = context.appLocalizations;
    _rowMemory.markFocused('${profile.id}');
    final isCurrent = ref.read(currentProfileIdProvider) == profile.id;
    await showTvMenuDialog(
      context: context,
      title: profile.realLabel,
      subtitle: _typeLabel(context, profile.type),
      options: [
        if (!isCurrent)
          TvMenuOption(
            glyph: AppGlyphs.checkCircle,
            label: appLocalizations.select,
            selected: isCurrent,
            onSelected: () => _select(profile.id),
          ),
        TvMenuOption(
          glyph: AppGlyphs.edit,
          label: appLocalizations.edit,
          onSelected: () => unawaited(_edit(profile)),
        ),
        if (profile.type == ProfileType.url)
          TvMenuOption(
            glyph: AppGlyphs.sync,
            label: appLocalizations.update,
            onSelected: () => unawaited(_updateProfile(profile)),
          ),
        TvMenuOption(
          glyph: AppGlyphs.eye,
          label: appLocalizations.runtimeConfig,
          onSelected: () => unawaited(_preview(profile)),
        ),
        TvMenuOption(
          glyph: AppGlyphs.delete,
          label: appLocalizations.delete,
          destructive: true,
          onSelected: () => unawaited(_delete(profile)),
        ),
      ],
    );
    _restoreRowFocus(profile.id);
  }

  void _restoreRowFocus(int profileId) {
    if (!mounted) {
      return;
    }
    final profiles = ref.read(profilesProvider);
    final node = _rowMemory.resolveTarget(
      [for (final p in profiles) '${p.id}'],
      preferred: '$profileId',
    );
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) {
        return;
      }
      if (node != null && node.canRequestFocus) {
        node.requestFocus();
      }
    });
  }

  String _typeLabel(BuildContext context, ProfileType type) {
    final appLocalizations = context.appLocalizations;
    return switch (type) {
      ProfileType.url => appLocalizations.remote,
      ProfileType.file => appLocalizations.local,
      ProfileType.custom => appLocalizations.custom,
    };
  }

  String _subtitleFor(BuildContext context, Profile profile) {
    final typeText = _typeLabel(context, profile.type);
    final info = profile.type == ProfileType.url
        ? profile.subscriptionInfo
        : null;
    if (info != null && info.total > 0) {
      final used = info.upload + info.download;
      return '$typeText  ·  ${used.traffic.show} / ${info.total.traffic.show}';
    }
    return typeText;
  }

  @override
  Widget build(BuildContext context) {
    final appLocalizations = context.appLocalizations;
    final metrics = TvMetrics.of(context);
    final profiles = ref.watch(profilesProvider);
    final currentId = ref.watch(currentProfileIdProvider);
    final isLoading = ref.watch(loadingProvider(LoadingTag.profiles));
    final fallbackId = profiles.isEmpty ? null : profiles.first.id;
    final targetId = profiles.any((profile) => profile.id == currentId)
        ? currentId
        : fallbackId;

    _rowMemory.prune({for (final p in profiles) '${p.id}'});
    if (!_revealed && targetId != null) {
      _revealed = true;
      _focusedId.value = targetId;
    }
    final initialNode = targetId == null ? _addFocus : _focusNodeOf(targetId);

    final Widget content = profiles.isEmpty
        ? TvStatePanel(
            glyph: AppGlyphs.profiles,
            title: appLocalizations.nullTip(appLocalizations.profiles),
            description: appLocalizations.nullProfileDesc,
          )
        : SingleChildScrollView(
            padding: const EdgeInsets.only(bottom: tvGap),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (var index = 0; index < profiles.length; index++) ...[
                  if (index > 0) const SizedBox(height: 12),
                  _ProfileRow(
                    profile: profiles[index],
                    subtitle: _subtitleFor(context, profiles[index]),
                    selected: profiles[index].id == currentId,
                    focusNode: _focusNodeOf(profiles[index].id),
                    onFocusChange: (focused) =>
                        _onRowFocus(profiles[index].id, focused),
                    onPressed: () => _select(profiles[index].id),
                    onLongPress: () => _openProfileActions(profiles[index]),
                  ),
                ],
              ],
            ),
          );

    return TvScaffold(
      title: appLocalizations.profiles,
      subtitle: profiles.isEmpty
          ? null
          : '${appLocalizations.profiles} (${profiles.length})',
      actions: ValueListenableBuilder<int?>(
        valueListenable: _focusedId,
        builder: (context, _, _) {
          final focused = _focusedProfile;
          return Row(
            mainAxisSize: MainAxisSize.min,
            spacing: 12,
            children: [
              AddProfileMenu(
                builder: (open) => TvButton(
                  focusNode: _addFocus,
                  glyph: AppGlyphs.addCircle,
                  circular: true,
                  size: metrics.headerHeight,
                  semanticLabel: appLocalizations.addProfile,
                  scrollIntoView: false,
                  onPressed: open,
                ),
              ),
              if (profiles.any((p) => p.type == ProfileType.url))
                TvButton(
                  glyph: AppGlyphs.sync,
                  circular: true,
                  size: metrics.headerHeight,
                  loading: isLoading,
                  semanticLabel: appLocalizations.update,
                  scrollIntoView: false,
                  onPressed: isLoading ? null : () => _updateAll(profiles),
                ),
              TvButton(
                glyph: AppGlyphs.edit,
                circular: true,
                size: metrics.headerHeight,
                semanticLabel: appLocalizations.edit,
                scrollIntoView: false,
                onPressed: focused == null ? null : () => _edit(focused),
              ),
              TvButton(
                glyph: AppGlyphs.more,
                circular: true,
                size: metrics.headerHeight,
                semanticLabel: appLocalizations.action,
                scrollIntoView: false,
                onPressed: focused == null
                    ? null
                    : () => _openProfileActions(focused),
              ),
              TvButton(
                glyph: AppGlyphs.delete,
                circular: true,
                size: metrics.headerHeight,
                semanticLabel: appLocalizations.delete,
                scrollIntoView: false,
                onPressed: focused == null ? null : () => _delete(focused),
              ),
            ],
          );
        },
      ),
      child: TvFocusScope(
        focusNode: initialNode,
        child: Center(
          child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: metrics.contentMaxWidth),
            child: content,
          ),
        ),
      ),
    );
  }
}

class _ProfileRow extends ConsumerWidget {
  const _ProfileRow({
    required this.profile,
    required this.subtitle,
    required this.selected,
    required this.focusNode,
    required this.onFocusChange,
    required this.onPressed,
    required this.onLongPress,
  });

  final Profile profile;
  final String subtitle;
  final bool selected;
  final FocusNode focusNode;
  final ValueChanged<bool> onFocusChange;
  final VoidCallback onPressed;
  final VoidCallback onLongPress;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isUpdating = ref.watch(isUpdatingProvider(profile.updatingKey));
    final tokens = TvThemeTokens.of(context);
    return TvListRow(
      glyph: AppGlyphs.profiles,
      title: profile.realLabel,
      subtitle: subtitle,
      selected: selected,
      showChevron: false,
      focusNode: focusNode,
      onFocusChange: onFocusChange,
      onPressed: onPressed,
      onLongPress: onLongPress,
      trailing: isUpdating
          ? CommonCircleLoading(size: 24, color: tokens.colorScheme.primary)
          : LastUpdateTimeText(
              lastUpdateDate: profile.lastUpdateDate,
              style: TvTypography.caption(context),
              compact: true,
            ),
    );
  }
}
