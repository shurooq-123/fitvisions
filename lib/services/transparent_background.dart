import 'dart:ui' as ui;
import 'dart:typed_data';
import 'dart:async';

// Remove only matte pixels connected to the image edges, preserving enclosed detail.
Future<Uint8List> removeStudioMatte(Uint8List source) async {
  // FV | Decode the image for background removal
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
  // Sample the actual outer corners: generators do not reproduce an exact RGB
  // matte, and often introduce tint and soft shadows. Keep removal connected
  // to the border so matching colours enclosed inside the outfit survive.
  final backgrounds = <List<int>>[];
  final patch = (width < height ? width : height) ~/ 40 + 1;
  // Sample the perimeter too: coloured studio gradients may be absent at
  // the four corners but still touch the side edges. No interior sampling.
  final samples = <List<int>>[];
  for (var step = 0; step <= 8; step++) {
    final x = ((width - patch) * step / 8).round();
    final y = ((height - patch) * step / 8).round();
    samples.addAll([[x, 0], [x, height - patch], [0, y], [width - patch, y]]);
  }
  for (final corner in samples) {
    final channels = [<int>[], <int>[], <int>[]];
    for (var y = corner[1]; y < corner[1] + patch; y++) {
      for (var x = corner[0]; x < corner[0] + patch; x++) {
        final p = (y * width + x) * 4;
        if (pixels[p + 3] < 250) continue;
        for (var c = 0; c < 3; c++) channels[c].add(pixels[p + c]);
      }
    }
    if (channels[0].isEmpty) continue;
    for (final channel in channels) channel.sort();
    backgrounds
        .add([for (final channel in channels) channel[channel.length ~/ 2]]);
  }
  final seen = Uint8List(width * height);
  final queue = Int32List(width * height);
  var head = 0, tail = 0;
  void add(int x, int y) {
    if (x < 0 || x >= width || y < 0 || y >= height) return;
    final i = y * width + x;
    if (seen[i] != 0) return;
    seen[i] = 1;
    final p = i * 4;
    final matches = pixels[p + 3] == 0 ||
        backgrounds.any((bg) {
          var distance = 0;
          for (var c = 0; c < 3; c++) {
            final delta = pixels[p + c] - bg[c];
            distance += delta * delta;
          }
          return distance <= 48 * 48;
        });
    if (!matches) return;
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
    // Fully clear RGB too: decodeImageFromPixels expects premultiplied RGBA.
    for (var c = 0; c < 4; c++) pixels[i * 4 + c] = 0;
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
