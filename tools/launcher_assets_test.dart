import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter_test/flutter_test.dart';

// Package the original FitVisions artwork at Android launcher densities.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('Export legacy and adaptive launcher resources', () async {
    final codec = await ui
        .instantiateImageCodec(await File('images/fv.png').readAsBytes());
    final logo = (await codec.getNextFrame()).image;
    for (final entry in {
      'mdpi': 1.0,
      'hdpi': 1.5,
      'xhdpi': 2.0,
      'xxhdpi': 3.0,
      'xxxhdpi': 4.0
    }.entries) {
      for (final adaptive in [true, false]) {
        final size = (adaptive ? 108 : 48) * entry.value;
        final recorder = ui.PictureRecorder();
        final canvas = ui.Canvas(recorder);
        if (!adaptive)
          canvas.drawColor(const ui.Color(0xfffff4f7), ui.BlendMode.src);
        final width = size * (adaptive ? 0.90 : 1.30);
        final height = width * logo.height / logo.width;
        canvas.drawImageRect(
            logo,
            ui.Rect.fromLTWH(
                0, 0, logo.width.toDouble(), logo.height.toDouble()),
            ui.Rect.fromCenter(
                center: ui.Offset(size * .512, size * .5 + height * .047),
                width: width,
                height: height),
            ui.Paint()..filterQuality = ui.FilterQuality.high);
        final picture = recorder.endRecording();
        final image = await picture.toImage(size.round(), size.round());
        final data = await image.toByteData(format: ui.ImageByteFormat.png);
        final out = File(
            'android/app/src/main/res/mipmap-${entry.key}/${adaptive ? 'launcher_brand' : 'ic_launcher'}.png');
        await out.writeAsBytes(data!.buffer.asUint8List());
        image.dispose();
        picture.dispose();
      }
    }
    logo.dispose();
    codec.dispose();
  });
}
