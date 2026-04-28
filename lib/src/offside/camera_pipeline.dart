import 'dart:async';

import 'package:camera/camera.dart';

import 'models.dart';
import 'offside_engine.dart';
import 'tflite_detector.dart';

typedef StatusCallback = void Function(String message);
typedef DecisionCallback = void Function(OffsideDecision decision);

class OffsidePipeline {
  OffsidePipeline({
    required this.cameraController,
    required this.detector,
    required this.offsideEngine,
    required this.minFrameFps,
    required this.onStatus,
    required this.onDecision,
  });

  final CameraController cameraController;
  final TFLiteDetector detector;
  final OffsideEngine offsideEngine;
  final int minFrameFps;
  final StatusCallback onStatus;
  final DecisionCallback onDecision;

  bool _isRunning = false;
  bool _busy = false;
  DateTime? _lastFrameAt;

  Future<void> start() async {
    if (_isRunning) return;
    _isRunning = true;

    await cameraController.startImageStream((image) async {
      if (_busy || !_isRunning) return;

      final now = DateTime.now();
      if (_lastFrameAt != null) {
        final deltaMs = now.difference(_lastFrameAt!).inMilliseconds;
        if (deltaMs < (1000 / minFrameFps)) {
          return;
        }
      }

      _busy = true;
      _lastFrameAt = now;

      try {
        final detections = detector.detect(image);
        final decision = offsideEngine.evaluate(
          detections,
          isKickMoment: _isPotentialKickMoment(detections),
        );

        if (decision != null) {
          onDecision(decision);
          onStatus('Decision issued in ${DateTime.now().difference(now).inMilliseconds}ms');
        }
      } catch (e) {
        onStatus('Frame pipeline warning: $e');
      } finally {
        _busy = false;
      }
    });
  }

  bool _isPotentialKickMoment(FrameDetections frame) {
    final ball = frame.ball;
    if (ball == null) return false;

    final playersNearBall = frame.players.where((p) {
      final dx = (p.feetPoint.dx - ball.feetPoint.dx).abs();
      final dy = (p.feetPoint.dy - ball.feetPoint.dy).abs();
      return dx < 40 && dy < 60;
    }).length;

    return playersNearBall > 0;
  }

  Future<void> dispose() async {
    _isRunning = false;
    if (cameraController.value.isStreamingImages) {
      await cameraController.stopImageStream();
    }
    detector.close();
  }
}
