import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

// Preserve the original textile pixels for measurement-only edits.
// This is a front-view approximation, not a physical garment simulation.
Future<Uint8List> resizeDressedAvatar(
    Uint8List source, Map<String, String> before, Map<String, String> after,
    {bool calibrate = false, bool preserveFace = false}) async {
  final codec = await ui.instantiateImageCodec(source);
  final image = (await codec.getNextFrame()).image;
  codec.dispose();
  try {
    final w = image.width, h = image.height;
    final pixels = (await image.toByteData(format: ui.ImageByteFormat.rawRgba))!
        .buffer
        .asUint8List();
    // Estimate the crown, ground line and shoulder level from the studio backdrop.
    final centers = List.filled(h, 0.0);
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
      centers[y] = (left + right) / 2;
      return math.max(0, right - left);
    }

    final widths = List.generate(h, span);
    int top = widths.indexWhere((x) => x > w * .045);
    int bottom = widths.lastIndexWhere((x) => x > w * .045);
    if (top < 0 || bottom - top < h * .4) {
      if (calibrate) return source;
      top = 0;
      bottom = h - 1;
    }
    final length = bottom - top;
    if (length < 32 || w < 32) return source;
    // Ignore wide headwear by sampling the lower face.
    final faceRows = widths.sublist(
        top + (length * .085).round(), top + (length * .15).round())
      ..sort();
    final head = faceRows[faceRows.length ~/ 2];
    int shoulder = widths.indexWhere((x) => x > head * 1.6, top + length ~/ 8);
    if (shoulder < 0 || shoulder > top + length * .34)
      shoulder = top + (length * .18).round();
    final estimate = (shoulder - top) / .19;
    final cropped = bottom >= h * .98 &&
        estimate > length * 1.25 &&
        widths[bottom] > length * .18;
    final unit = cropped ? estimate : length.toDouble();
    double ratio(String key) {
      final old = double.tryParse(before[key] ?? '');
      final next = double.tryParse(after[key] ?? '');
      return old == null || next == null || old <= 0 ? 1 : next / old;
    }

    var sy = ratio('Height').clamp(.2, 5.0);
    // For a new render only, estimate a conservative minimum silhouette
    // including relaxed arms. Never shrink loose clothes to this minimum.
    final height = double.tryParse(after['Height'] ?? '') ?? 0;
    double value(String key) => double.tryParse(after[key] ?? '') ?? 0;
    int at(double t) => top + (length * t).round();
    double median(double t) {
      final rows = widths.sublist(at(t - .015), at(t + .015) + 1)..sort();
      return rows[rows.length ~/ 2].toDouble();
    }

    // FV | Skip calibration for unreliable silhouettes
    if (calibrate &&
        (height <= 0 ||
            cropped ||
            head < length * .06 ||
            head > length * .19 ||
            shoulder < top + length * .13 ||
            [.27, .405, .52, .62, .78].any((t) =>
                (centers[at(t)] - w / 2).abs() > w * .065 ||
                median(t) < length * .09 ||
                median(t) > length * .55))) return source;
    // A saved avatar may be slimmer than its recorded measurements.
    // Recover part of the missing volume only on coordinated size increases.
    final growth = ['Chest', 'Waist', 'Hips'].map(ratio).reduce(math.min) - 1;
    final oldHeight = double.tryParse(before['Height'] ?? '') ?? 0;
    final recover = !calibrate &&
        !cropped &&
        oldHeight > 0 &&
        growth > 0 &&
        head > length * .06 &&
        head < length * .19 &&
        [.28, .395, .52].every((t) =>
            median(t) > length * .09 &&
            (centers[at(t)] - w / 2).abs() < w * .08);
    double scale(String key, double t, double factor) {
      if (!calibrate) {
        final relative = math.pow(ratio(key), .9).toDouble().clamp(.62, 1.7);
        if (!recover) return relative;
        final target = value(key) * factor * length / (oldHeight * median(t));
        final room = (target - relative).clamp(0.0, .45);
        final weight = key == 'Waist'
            ? .65
            : key == 'Chest'
                ? .38
                : .5;
        return (relative + room * weight * (growth / .14).clamp(0.0, 1.0))
            .clamp(.62, 1.7);
      }
      final gain = value(key) * factor * length / (height * median(t));
      if (gain < 1 && value(key) > 0) {
        // Small presets can start from a medium render. Limit correction
        // so loose fabric is still recognisable.
        final small = switch (key) {
          'Chest' => (100 - value(key)) / 19,
          'Waist' => (82 - value(key)) / 19,
          _ => (106 - value(key)) / 19,
        };
        return math.max(gain, 1 - .16 * small.clamp(0.0, 1.0));
      }
      // Ease into the safety limit so adjacent large sizes stay distinct.
      if (gain <= 1.5) return gain;
      return 1.5 + .35 * (1 - math.exp(-(gain - 1.5) / .35));
    }

    // FV | Scale each body region independently
    final fullness = ((value('Waist') - 82) / 40).clamp(0.0, 1.0);
    final chest = scale('Chest', .28, .50);
    // A flared sleeve makes the outer span overestimate torso width.
    // Estimate its contribution from adjacent rows, never from the face.
    final sleeveRatio = median(.47) / math.max(1.0, median(.26));
    final sleeve = ((sleeveRatio - 1.04) / .22).clamp(0.0, 1.0);
    final rawWaist = scale('Waist', .395, .54 + .098 * fullness);
    final requestedWaist = calibrate && value('Waist') >= 82
        ? math.max(rawWaist,
            1 + sleeve * fullness * .34 * (chest - 1).clamp(0.0, .20) * 5)
        : rawWaist;
    final hip = scale('Hips', .52, .49 + .035 * sleeve);
    // FV | Ease isolated waist changes to avoid stretching the sleeves.
    // Keep shared increases across the torso for larger sizes.
    final adjacent = ((chest + hip) / 2)
        .clamp(math.min(1.0, requestedWaist), math.max(1.0, requestedWaist))
        .toDouble();
    final delta = requestedWaist - adjacent;
    final waist = calibrate || requestedWaist == 1
        ? requestedWaist
        : adjacent + delta.sign * .18 * (1 - math.exp(-delta.abs() / .18));
    // The shoulder seam can fall on the neck or a hat-shifted row.
    // Never amplify that narrow slice into a pair of padded shoulders.
    final shoulders = calibrate
        ? (value('Shoulders') > 0
            ? (value('Shoulders') * 1.08 * length / (height * median(.245)))
                .clamp(.85, value('Shoulders') > 56.5 ? 1.65 : 1.15)
            : 1.0)
        : math
            .pow(ratio('Shoulders'), ratio('Chest') == 1 ? 1 : .55)
            .toDouble()
            .clamp(.55, 1.95);
    final thigh = calibrate ? scale('Hips', .62, .40) : hip;
    // Keep trouser seams continuous through knee and ankle.
    final calf = calibrate
        ? math.min(scale('Hips', .78, .36), thigh + .07)
        : 1 + (hip - 1) * .78;
    final lowerLeg = calibrate
        ? scale('Hips', .88, .19)
            .clamp(math.max(.84, calf - .10), math.max(1.35, calf - .10))
        : 1 + (calf - 1) * .86;
    // When width exceeds stature, fit the requested aspect ratio inside
    // the canvas by shortening the figure instead of clipping its arms.
    final extreme =
        height > 0 && value('Shoulders') > height * .50 && median(.245) > 0;
    if (extreme) {
      final span = math.min(w * .96, median(.245) * shoulders);
      sy = span * height / (value('Shoulders') * length);
    }
    if (calibrate &&
        !extreme &&
        [chest, waist, hip, shoulders, thigh, calf, lowerLeg]
            .every((v) => v == 1)) return source;
    // Only simultaneous changes suggest a change in overall build.
    final gains = [chest, waist, hip];
    final build = (gains.reduce(math.min) - 1).clamp(0.0, .5) +
        (gains.reduce(math.max) - 1).clamp(-.4, 0.0);
    // Blend adjacent stations for a continuous drape over loose sleeves.
    final smooth = calibrate ? sleeve * .45 : 0.0;
    final knots = <(double, double)>[
      (0, 1),
      (.08, 1),
      (.115, preserveFace ? 1 : 1 + build * .16),
      (.145, preserveFace ? 1 : 1 + build * .22),
      (.17, 1 + build * .22),
      (.215, shoulders),
      if (extreme) (.245, shoulders),
      (cropped ? .26 : .29, chest),
      (cropped ? .335 : .405, waist + ((chest + hip) / 2 - waist) * smooth),
      (cropped ? .42 : .49, hip + (waist - hip) * smooth),
      (.54, hip + (thigh - hip) * smooth),
      (.62, thigh),
      (.78, calf + (thigh - calf) * smooth),
      (.88, lowerLeg.toDouble()),
      (.96, 1)
    ];
    // FV | Smooth transitions between body regions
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
    final headHeight = extreme ? 0.0 : math.min(unit * .135, length * .26);
    final bodyHeight = length - headHeight;
    final newHeight =
        math.max(h, (bodyHeight * sy + headHeight + top + h - bottom).ceil());
    // A sleeve crossing the backdrop threshold can change a single row's
    // detected width abruptly. Anchor the warp to the entire torso instead.
    final torsoRows = widths.sublist(at(.26), at(.55))..sort();
    final torsoSpan = torsoRows[torsoRows.length ~/ 2];
    final base = newHeight - (h - bottom);
    for (int y = 0; y < newHeight; y++) {
      final offset = y - base;
      final src = (offset < -bodyHeight * sy
              ? bottom + offset + bodyHeight * (sy - 1)
              : bottom + offset / sy)
          .clamp(0.0, h - 1.0);
      final row = src.floor();
      // FV | Resize the image one row at a time
      final sx = widthAt((src - top) / unit)
          .clamp(.6, math.max(1.0, w * .96 / math.max(1, widths[row])))
          .toDouble();
      // Scale the entire row, including sleeves and the outer legs.
      final left = w * (1 - sx) / 2;
      void strip(double x, double width, double dx, double dw) {
        canvas.drawImageRect(image, ui.Rect.fromLTWH(x, src, width, 1),
            ui.Rect.fromLTWH(dx, y.toDouble(), dw, 1), paint);
      }

      if (left > 0) {
        strip(0, 1, 0, left + 1);
        strip(w - 1.0, 1, w - left - 1, left + 1);
      }
      // Expand the torso inside the sleeves, tapering at neck and hips.
      final t = (src - top) / unit;
      final blend = math.min((t - .21) / .10, (.59 - t) / .11).clamp(0.0, 1.0);
      final extra = (sx - 1).clamp(0.0, .65) * blend;
      if (extra == 0 || torsoSpan < 8) {
        strip(0, w.toDouble(), left, w * sx);
      } else {
        final half = torsoSpan * .26;
        final middle = w / 2;
        final inner = half * (sx + extra * .38);
        final side = sx - extra * .78;
        final edge = middle - inner;
        strip(0, middle - half, edge - (middle - half) * side,
            (middle - half) * side);
        strip(middle - half, 2 * half, edge, 2 * inner);
        strip(middle + half, middle - half, middle + inner,
            (middle - half) * side);
      }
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
