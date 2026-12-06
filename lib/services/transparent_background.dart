import 'dart:ui' as ui;
import 'dart:typed_data';
import 'dart:async';

// Remove only matte pixels connected to the image edges, preserving enclosed detail.
Future<Uint8List> removeStudioMatte(Uint8List source) async {
  final codec = await ui.instantiateImageCodec(source);
  final frame = await codec.getNextFrame();
  final image = frame.image;
  final width = image.width, height = image.height;
  final raw =
      await image.toByteData(format: ui.ImageByteFormat.rawStraightRgba);
  if (raw == null) {
    image.dispose();
    codec.dispose();
    return source;
  }
  final pixels = raw.buffer.asUint8List();
  final seen = Uint8List(width * height);
  final queue = Int32List(width * height);
  var head = 0, tail = 0;
  void add(int x, int y) {
    if (x < 0 || x >= width || y < 0 || y >= height) return;
    final i = y * width + x;
    if (seen[i] != 0) return;
    seen[i] = 1;
    final p = i * 4;
    if ((pixels[p] - 206).abs() > 20 ||
        (pixels[p + 1] - 209).abs() > 20 ||
        (pixels[p + 2] - 198).abs() > 20) return;
    queue[tail++] = i;
  }

  for (var x = 0; x < width; x++) {
    add(x, 0);
    add(x, height - 1);
  }
  for (var y = 0; y < height; y++) {
    add(0, y);
    add(width - 1, y);
  }
  while (head < tail) {
    final i = queue[head++], x = i % width, y = i ~/ width;
    pixels[i * 4 + 3] = 0;
    add(x - 1, y);
    add(x + 1, y);
    add(x, y - 1);
    add(x, y + 1);
  }
  final result = Completer<ui.Image>();
  ui.decodeImageFromPixels(
      pixels, width, height, ui.PixelFormat.rgba8888, result.complete);
  final cutout = await result.future;
  final png = await cutout.toByteData(format: ui.ImageByteFormat.png);
  cutout.dispose();
  image.dispose();
  codec.dispose();
  return png?.buffer.asUint8List() ?? source;
}
