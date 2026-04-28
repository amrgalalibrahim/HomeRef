import 'dart:math';
import 'dart:ui';

import 'package:camera/camera.dart';
import 'package:image/image.dart' as img;
import 'package:tflite_flutter/tflite_flutter.dart';

import 'models.dart';

class TFLiteDetector {
  TFLiteDetector._({required this.interpreter, required this.labels});

  final Interpreter interpreter;
  final Map<int, String> labels;

  static Future<TFLiteDetector> create({
    required String modelAssetPath,
    required Map<int, String> labels,
  }) async {
    final interpreter = await Interpreter.fromAsset(modelAssetPath);
    return TFLiteDetector._(interpreter: interpreter, labels: labels);
  }

  FrameDetections detect(CameraImage cameraImage) {
    final rgb = _yuv420ToImage(cameraImage);
    final resized = img.copyResize(rgb, width: 640, height: 640);

    final input = List.generate(
      1,
      (_) => List.generate(
        640,
        (y) => List.generate(640, (x) {
          final p = resized.getPixel(x, y);
          return [p.r / 255.0, p.g / 255.0, p.b / 255.0];
        }),
      ),
    );

    final output = List.generate(1, (_) => List.generate(8400, (_) => List.filled(10, 0.0)));

    interpreter.run(input, output);

    final detections = _decodeDetections(output[0], cameraImage.width, cameraImage.height);

    return FrameDetections(
      timestamp: DateTime.now().toUtc(),
      width: cameraImage.width,
      height: cameraImage.height,
      items: detections,
    );
  }

  List<Detection> _decodeDetections(List<List<double>> raw, int originalW, int originalH) {
    final parsed = <Detection>[];
    var trackIdSeed = 1;

    for (final row in raw) {
      if (row.length < 7) continue;
      final cx = row[0];
      final cy = row[1];
      final w = row[2];
      final h = row[3];
      final score = row[4];
      final classId = row[5].toInt();
      final teamToken = row[6];

      if (score < 0.30) continue;
      final label = labels[classId] ?? 'unknown';

      final left = ((cx - w / 2) * originalW).clamp(0, originalW - 1).toDouble();
      final top = ((cy - h / 2) * originalH).clamp(0, originalH - 1).toDouble();
      final right = ((cx + w / 2) * originalW).clamp(0, originalW - 1).toDouble();
      final bottom = ((cy + h / 2) * originalH).clamp(0, originalH - 1).toDouble();

      parsed.add(
        Detection(
          className: label,
          confidence: score,
          boundingBox: Rect.fromLTRB(left, top, max(left + 1, right), max(top + 1, bottom)),
          trackId: trackIdSeed++,
          teamSide: _resolveTeam(teamToken, label),
        ),
      );
    }

    return parsed;
  }

  TeamSide _resolveTeam(double token, String label) {
    if (label == 'goalkeeper') return TeamSide.defending;
    if (label != 'player') return TeamSide.unknown;

    if (token > 0.66) return TeamSide.attacking;
    if (token > 0.33) return TeamSide.defending;
    return TeamSide.unknown;
  }

  img.Image _yuv420ToImage(CameraImage image) {
    final width = image.width;
    final height = image.height;
    final out = img.Image(width: width, height: height);

    final yPlane = image.planes[0];
    final uPlane = image.planes[1];
    final vPlane = image.planes[2];

    for (var y = 0; y < height; y++) {
      for (var x = 0; x < width; x++) {
        final yIndex = y * yPlane.bytesPerRow + x;
        final uvIndex = (y ~/ 2) * uPlane.bytesPerRow + (x ~/ 2) * uPlane.bytesPerPixel!;

        final yp = yPlane.bytes[yIndex];
        final up = uPlane.bytes[uvIndex];
        final vp = vPlane.bytes[uvIndex];

        final r = (yp + 1.370705 * (vp - 128)).round().clamp(0, 255);
        final g = (yp - 0.337633 * (up - 128) - 0.698001 * (vp - 128)).round().clamp(0, 255);
        final b = (yp + 1.732446 * (up - 128)).round().clamp(0, 255);

        out.setPixelRgb(x, y, r, g, b);
      }
    }

    return out;
  }

  void close() {
    interpreter.close();
  }
}
