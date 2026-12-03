import 'package:fl_clash/tv/widgets/tv_focus_scope.dart';
import 'package:fl_clash/tv/widgets/tv_list.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('TvFocusScope focuses its node after the first frame', (
    tester,
  ) async {
    final node = FocusNode(debugLabel: 'tv_focus_target');
    addTearDown(node.dispose);
    await tester.pumpWidget(
      MaterialApp(
        home: TvFocusScope(
          focusNode: node,
          child: Focus(
            focusNode: node,
            child: const SizedBox(width: 48, height: 48),
          ),
        ),
      ),
    );
    await tester.pump();
    expect(node.hasFocus, isTrue);
  });

  testWidgets('a focused TvListRow answers the remote select key', (
    tester,
  ) async {
    final node = FocusNode(debugLabel: 'tv_row_target');
    addTearDown(node.dispose);
    var presses = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: TvFocusScope(
            focusNode: node,
            child: TvListRow(
              focusNode: node,
              title: 'Row',
              onPressed: () => presses++,
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    expect(node.hasFocus, isTrue);
    await tester.sendKeyEvent(LogicalKeyboardKey.select);
    await tester.pump();
    expect(presses, 1);
  });
}
