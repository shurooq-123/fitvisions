import 'package:fitvisions/services/body_size_presets.dart';
import 'dart:ui' as ui;
import 'package:flutter_test/flutter_test.dart';
import 'package:fitvisions/services/avatar_resize.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('Wider waist and smaller chest affect separate rows of a full figure',
      () async {
    final recorder = ui.PictureRecorder();
    final canvas = ui.Canvas(recorder);
    final paint = ui.Paint()..color = const ui.Color(0xff152535);
    canvas.drawRect(const ui.Rect.fromLTWH(86, 20, 28, 60), paint);
    canvas.drawRect(const ui.Rect.fromLTWH(60, 80, 80, 300), paint);
    final picture = recorder.endRecording();
    final image = await picture.toImage(200, 400);
    final png = await image.toByteData(format: ui.ImageByteFormat.png);
    image.dispose();
    picture.dispose();
    final bytes = await resizeDressedAvatar(png!.buffer.asUint8List(),
        {'Chest': '100', 'Waist': '80'}, {'Chest': '80', 'Waist': '120'});
    final codec = await ui.instantiateImageCodec(bytes);
    final out = (await codec.getNextFrame()).image;
    final pixels = await out.toByteData();
    int width(int y) =>
        List.generate(200, (x) => pixels!.getUint8((200 * y + x) * 4 + 3))
            .where((a) => a > 127)
            .length;
    expect(width(117), lessThan(80));
    expect(width(165), inInclusiveRange(81, 95));
    expect(width(196), closeTo(80, 2));
    expect(width(45), 28);
    out.dispose();
    codec.dispose();
  });

  test('Same medium render grows progressively from XL through 5XL', () async {
    final recorder = ui.PictureRecorder();
    final canvas = ui.Canvas(recorder);
    final paint = ui.Paint()..color = const ui.Color(0xff152535);
    canvas.drawRect(const ui.Rect.fromLTWH(104, 20, 32, 60), paint);
    canvas.drawRect(const ui.Rect.fromLTWH(74, 80, 92, 100), paint);
    canvas.drawRect(const ui.Rect.fromLTWH(84, 180, 72, 70), paint);
    canvas.drawRect(const ui.Rect.fromLTWH(92, 250, 56, 110), paint);
    final pic = recorder.endRecording();
    final image = await pic.toImage(240, 380);
    final png = (await image.toByteData(format: ui.ImageByteFormat.png))!
        .buffer
        .asUint8List();
    image.dispose();
    pic.dispose();
    var last = List.filled(5, 0);
    for (final row in avatarSizeRows.skip(4)) {
      final values = {
        'Height': '170',
        ...bodySizeMidpoints(row).map((k, v) => MapEntry(k, v.toString()))
      };
      final result = await resizeDressedAvatar(png, values, values,
          calibrate: true, preserveFace: true);
      final codec = await ui.instantiateImageCodec(result);
      final frame = (await codec.getNextFrame()).image;
      final data = (await frame.toByteData())!;
      int width(int y) =>
          List.generate(240, (x) => data.getUint8((240 * y + x) * 4 + 3))
              .where((a) => a > 127)
              .length;
      expect(width(58), 32);
      final current = [112, 158, 196, 231, 285].map(width).toList();
      for (var i = 0; i < 5; i++) {
        expect(current[i], greaterThan(last[i]),
            reason: '${row.first} region $i $current vs $last');
      }
      last = current;
      frame.dispose();
      codec.dispose();
    }
  });
}
