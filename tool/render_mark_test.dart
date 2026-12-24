import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter_test/flutter_test.dart';
import 'package:luma_player/core/widgets/luma_mark.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('render launcher and splash from the Luma vector', () async {
    Future<void> mark(
      String name,
      int pixels,
      double fraction, {
      bool solid = false,
      bool mask = false,
      bool legacy = false,
    }) async {
      final recorder = ui.PictureRecorder();
      final canvas = ui.Canvas(recorder);
      if (solid) canvas.drawColor(const ui.Color(0xFF0C0E12), ui.BlendMode.src);
      if (legacy) {
        final dimension = pixels.toDouble();
        canvas.drawRRect(
          ui.RRect.fromRectAndRadius(
            ui.Rect.fromLTWH(
              0,
              0,
              dimension,
              dimension,
            ).deflate(dimension * .045),
            ui.Radius.circular(dimension * .21),
          ),
          ui.Paint()..color = const ui.Color(0xFF0C0E12),
        );
      }
      final inset = pixels * (1 - fraction) / 2;
      canvas.translate(inset, inset);
      LumaPainter(
        monochrome: mask,
      ).paint(canvas, ui.Size.square(pixels * fraction));
      final picture = recorder.endRecording();
      final image = await picture.toImage(pixels, pixels);
      final data = await image.toByteData(format: ui.ImageByteFormat.png);
      final target = File(name);
      await target.parent.create(recursive: true);
      await target.writeAsBytes(data!.buffer.asUint8List());
      image.dispose();
      picture.dispose();
    }

    await mark('assets/branding/icon.png', 1024, .68, solid: true);
    await mark('assets/branding/foreground.png', 1024, .97);
    await mark('assets/branding/mono.png', 1024, .97, mask: true);
    await mark('assets/branding/splash.png', 400, .9);
    await mark('assets/branding/android-legacy.png', 1024, .62, legacy: true);
    for (final entry in {
      'mdpi': 24,
      'hdpi': 36,
      'xhdpi': 48,
      'xxhdpi': 72,
      'xxxhdpi': 96,
    }.entries) {
      final directory = 'android/app/src/main/res/drawable-${entry.key}';
      await mark('$directory/android12splash.png', entry.value * 12, .34);
      await mark('$directory/splash.png', entry.value * 100 ~/ 24, .9);
      await mark('$directory/ic_luma_media.png', entry.value, .9, mask: true);
    }
  });
}
