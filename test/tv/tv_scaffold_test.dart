import 'package:fl_clash/l10n/l10n.dart';
import 'package:fl_clash/tv/tv_metrics.dart';
import 'package:fl_clash/tv/widgets/tv_button.dart';
import 'package:fl_clash/tv/widgets/tv_screen.dart';
import 'package:fl_clash/ui/icons/icons.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../helpers/test_app.dart';

void main() {
  setUpAll(() async {
    await AppLocalizations.load(const Locale('en'));
  });

  for (final size in const [
    Size(1280, 720),
    Size(1920, 1080),
    Size(2560, 1440),
    Size(3840, 2160),
  ]) {
    testWidgets('TvScaffold fits ${size.width.toInt()}x${size.height.toInt()}', (
      tester,
    ) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        TestApp(
          includeNavigatorKey: false,
          child: TvScaffold(
            title: 'Settings',
            subtitle: 'Network & Core',
            actions: TvButton(
              glyph: AppGlyphs.edit,
              circular: true,
              size: 56,
              onPressed: () {},
            ),
            child: SingleChildScrollView(
              child: Column(
                children: [
                  for (var index = 0; index < 8; index++)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: SizedBox(
                        height: tvRowHeight,
                        child: Text('Row $index'),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      );
      await tester.pump();

      expect(tester.takeException(), isNull);
      expect(find.text('Settings'), findsOneWidget);
      expect(find.byType(TvButton), findsWidgets);
    });
  }
}
