import 'dart:io';

import 'package:fl_clash/common/common.dart';
import 'package:fl_clash/models/profile.dart';
import 'package:fl_clash/pages/editor.dart';
import 'package:fl_clash/providers/action.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class PreviewProfileView extends ConsumerWidget {
  final Profile profile;

  const PreviewProfileView({super.key, required this.profile});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return EditorPage(
      title: profile.realLabel,
      load: () async {
        final path = await ref
            .read(setupActionProvider.notifier)
            .previewProfilePath(profile.id);
        if (path == null) {
          return CodeForgeDocument.fromText('');
        }
        try {
          return await openEditorFile(path);
        } finally {
          try {
            await File(path).safeDelete();
          } on FileSystemException {
            // A Core running elevated may still own its spill file.
          }
        }
      },
    );
  }
}
