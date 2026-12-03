import 'dart:io';

import 'package:fl_clash/common/constant.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('the Core socket carries 128 random bits', () {
    if (Platform.isWindows) {
      return;
    }
    expect(
      unixSocketPath.split('/').last,
      matches(RegExp(r'^FlClashSocket_[0-9a-f]{32}\.sock$')),
    );
  });

  test(
    'the Core socket uses the private runtime directory when available',
    () {
      if (Platform.isWindows) {
        return;
      }
      final runtimeDir = Platform.environment['XDG_RUNTIME_DIR'];
      if (runtimeDir == null ||
          runtimeDir.isEmpty ||
          !Directory(runtimeDir).existsSync()) {
        expect(unixSocketPath, startsWith('/tmp/'));
        return;
      }
      final directory = runtimeDir.endsWith('/')
          ? runtimeDir.substring(0, runtimeDir.length - 1)
          : runtimeDir;
      expect(unixSocketPath, startsWith('$directory/'));
    },
  );
}
