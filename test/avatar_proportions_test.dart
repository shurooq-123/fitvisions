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
    expect(width(165), greaterThan(80));
    expect(width(196), closeTo(80, 2));
    expect(width(45), 28);
    out.dispose();
    codec.dispose();
  });
}
