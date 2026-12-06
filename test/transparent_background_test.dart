import 'dart:ui' as ui;
import 'package:flutter_test/flutter_test.dart';
import 'package:fitvisions/services/transparent_background.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('Matte becomes transparent while garment colour stays opaque', () async {
    final recorder = ui.PictureRecorder();
    final canvas = ui.Canvas(recorder);
    canvas.drawColor(const ui.Color(0xFFCED1C6), ui.BlendMode.src);
    canvas.drawRect(const ui.Rect.fromLTWH(3, 3, 4, 4),
        ui.Paint()..color = const ui.Color(0xFF782040));
    final picture = recorder.endRecording();
    final input = await picture.toImage(10, 10);
    final bytes = await input.toByteData(format: ui.ImageByteFormat.png);
    final output = await removeStudioMatte(bytes!.buffer.asUint8List());
    final codec = await ui.instantiateImageCodec(output);
    final frame = await codec.getNextFrame();
    final pixels =
        await frame.image.toByteData(format: ui.ImageByteFormat.rawRgba);
    expect(pixels!.getUint8(3), 0);
    expect(pixels.getUint8((5 * 10 + 5) * 4 + 3), 255);
    frame.image.dispose();
    codec.dispose();
    input.dispose();
    picture.dispose();
  });
}
