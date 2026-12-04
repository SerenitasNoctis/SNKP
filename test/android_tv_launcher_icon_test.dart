import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('launcher icons meet density-specific sizes', () async {
    const expectedSizes = {
      'mdpi': 48,
      'hdpi': 72,
      'xhdpi': 96,
      'xxhdpi': 144,
      'xxxhdpi': 192,
    };

    for (final MapEntry(key: density, value: size) in expectedSizes.entries) {
      final file = File(
        'android/app/src/main/res/mipmap-$density/ic_launcher.webp',
      );
      expect(file.existsSync(), isTrue, reason: 'missing ${file.path}');

      final codec = await ui.instantiateImageCodec(await file.readAsBytes());
      final frame = await codec.getNextFrame();
      expect(
        (frame.image.width, frame.image.height),
        (size, size),
        reason: file.path,
      );
      frame.image.dispose();
      codec.dispose();
    }
  });

  test('the adaptive launcher icon carries a foreground and background', () {
    final adaptiveIcon = File(
      'android/app/src/main/res/mipmap-anydpi-v26/ic_launcher.xml',
    ).readAsStringSync();
    for (final element in ['background', 'foreground', 'monochrome']) {
      expect(
        adaptiveIcon.contains('<$element '),
        isTrue,
        reason: 'missing <$element> in ic_launcher.xml',
      );
    }
  });

  test('the android tv banner carries the required size', () async {
    final file = File('android/app/src/main/res/mipmap-xhdpi/ic_banner.png');
    expect(file.existsSync(), isTrue, reason: 'missing ${file.path}');

    final codec = await ui.instantiateImageCodec(await file.readAsBytes());
    final frame = await codec.getNextFrame();
    expect(
      (frame.image.width, frame.image.height),
      (320, 180),
      reason: file.path,
    );
    frame.image.dispose();
    codec.dispose();
  });
}
