import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

// Preserve the original textile pixels for measurement-only edits.
// This is a front-view approximation, not a physical garment simulation.
Future<Uint8List> resizeDressedAvatar(Uint8List source,
    Map<String, String> before, Map<String, String> after) async {
  final codec = await ui.instantiateImageCodec(source);
  final image = (await codec.getNextFrame()).image;
  codec.dispose();
  try {
    final w = image.width, h = image.height;
    final pixels = (await image.toByteData(format: ui.ImageByteFormat.rawRgba))!
        .buffer
        .asUint8List();
    // Estimate the crown, ground line and shoulder level from the studio backdrop.
    int span(int y) {
      final row = y * w * 4;
      int left = w, right = 0;
      for (int x = w ~/ 10; x < w * 9 ~/ 10; x += 2) {
        final i = row + x * 4;
        int distance = 0;
        for (int c = 0; c < 4; c++) {
          final bg =
              (pixels[row + c] * (w - x) + pixels[row + (w - 1) * 4 + c] * x) /
                  w;
          distance += (pixels[i + c] - bg).abs().round();
        }
        if (distance > 105) {
          left = math.min(left, x);
          right = x;
        }
      }
      return math.max(0, right - left);
    }

    final widths = List.generate(h, span);
    int top = widths.indexWhere((x) => x > w * .045);
    int bottom = widths.lastIndexWhere((x) => x > w * .045);
    if (top < 0 || bottom - top < h * .4) {
      top = 0;
      bottom = h - 1;
    }
    final length = bottom - top;
    if (length < 32 || w < 32) return source;
    final head = widths
        .sublist(top + length ~/ 25, top + length ~/ 8)
        .fold<int>(0, math.max);
    int shoulder = widths.indexWhere((x) => x > head * 1.6, top + length ~/ 8);
    if (shoulder < 0 || shoulder > top + length * .34)
      shoulder = top + (length * .18).round();
    final estimate = (shoulder - top) / .19;
    final cropped = bottom >= h * .98 && estimate > length * 1.25;
    final unit = cropped ? estimate : length.toDouble();
    double ratio(String key) {
      final old = double.tryParse(before[key] ?? '');
      final next = double.tryParse(after[key] ?? '');
      return old == null || next == null || old <= 0 ? 1 : next / old;
    }

    final sy = ratio('Height').clamp(.68, 1.45);
    double scale(String key) =>
        math.pow(ratio(key), .55).toDouble().clamp(.65, 1.58);
    final hip = scale('Hips');
    final knots = <(double, double)>[
      (0, 1),
      (.135, 1),
      (.19, scale('Shoulders')),
      (cropped ? .218 : .27, scale('Chest')),
      (cropped ? .285 : .405, scale('Waist')),
      (cropped ? .42 : .49, hip),
      (.72, 1 + (hip - 1) * .55),
      (.96, 1)
    ];
    double widthAt(double t) {
      for (int i = 1; i < knots.length; i++) {
        final (end, b) = knots[i];
        if (t > end) continue;
        final (start, a) = knots[i - 1];
        final f = ((t - start) / (end - start)).clamp(0.0, 1.0);
        return a + (b - a) * f * f * (3 - 2 * f);
      }
      return 1;
    }

    final recorder = ui.PictureRecorder();
    final canvas = ui.Canvas(recorder);
    final paint = ui.Paint()
      ..filterQuality = ui.FilterQuality.low
      ..isAntiAlias = false;
    final headHeight = math.min(unit * .135, length * .26);
    final bodyHeight = length - headHeight;
    final newHeight =
        math.max(h, (bodyHeight * sy + headHeight + top + h - bottom).ceil());
    final base = newHeight - (h - bottom);
    for (int y = 0; y < newHeight; y++) {
      final offset = y - base;
      final src = (offset < -bodyHeight * sy
              ? bottom + offset + bodyHeight * (sy - 1)
              : bottom + offset / sy)
          .clamp(0.0, h - 1.0);
      final row = src.floor();
      final sx = widthAt((src - top) / unit)
          .clamp(.6, math.max(1.0, w * .96 / math.max(1, widths[row])))
          .toDouble();
      final radius = w * .115;
      final shift = radius * (sx - 1);
      final left = -shift;
      void strip(double x, double width, double dx, double dw) {
        canvas.drawImageRect(image, ui.Rect.fromLTWH(x, src, width, 1),
            ui.Rect.fromLTWH(dx, y.toDouble(), dw, 1), paint);
      }

      if (left > 0) {
        strip(0, 1, 0, left + 1);
        strip(w - 1.0, 1, w - left - 1, left + 1);
      }
      final edge = w / 2 - radius;
      strip(0, edge, left, edge);
      strip(edge, 2 * radius, edge - shift, 2 * radius * sx);
      strip(w - edge, edge, w - edge + shift, edge);
    }
    final picture = recorder.endRecording();
    final result = await picture.toImage(w, newHeight);
    picture.dispose();
    final bytes = await result.toByteData(format: ui.ImageByteFormat.png);
    result.dispose();
    return bytes!.buffer.asUint8List();
  } finally {
    image.dispose();
  }
}
