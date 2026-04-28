import 'dart:async';

import 'package:camera/camera.dart';
import 'package:flutter/material.dart';

import 'offside/camera_pipeline.dart';
import 'offside/models.dart';
import 'offside/offside_engine.dart';
import 'offside/tflite_detector.dart';

class HomeRefApp extends StatelessWidget {
  const HomeRefApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'HomeRef - Module 1',
      theme: ThemeData.dark(useMaterial3: true),
      home: const OffsideDemoScreen(),
    );
  }
}

class OffsideDemoScreen extends StatefulWidget {
  const OffsideDemoScreen({super.key});

  @override
  State<OffsideDemoScreen> createState() => _OffsideDemoScreenState();
}

class _OffsideDemoScreenState extends State<OffsideDemoScreen> {
  CameraController? _cameraController;
  OffsidePipeline? _pipeline;

  OffsideDecision? _lastDecision;
  String _status = 'Initializing camera...';

  @override
  void initState() {
    super.initState();
    _bootstrap();
  }

  Future<void> _bootstrap() async {
    try {
      final cameras = await availableCameras();
      final camera = cameras.firstWhere(
        (c) => c.lensDirection == CameraLensDirection.back,
        orElse: () => cameras.first,
      );

      final controller = CameraController(
        camera,
        ResolutionPreset.medium,
        enableAudio: false,
        imageFormatGroup: ImageFormatGroup.yuv420,
      );
      await controller.initialize();

      final detector = await TFLiteDetector.create(
        modelAssetPath: 'assets/models/yolov8n_football.tflite',
        labels: const {
          0: 'player',
          1: 'ball',
          2: 'goalkeeper',
          3: 'referee',
          4: 'pitch_line',
        },
      );

      final engine = OffsideEngine();
      final pipeline = OffsidePipeline(
        cameraController: controller,
        detector: detector,
        offsideEngine: engine,
        minFrameFps: 24,
        onStatus: (s) => setState(() => _status = s),
        onDecision: (decision) => setState(() => _lastDecision = decision),
      );

      await pipeline.start();

      setState(() {
        _cameraController = controller;
        _pipeline = pipeline;
        _status = 'Live offside detection started';
      });
    } catch (e) {
      setState(() => _status = 'Initialization failed: $e');
    }
  }

  @override
  Future<void> dispose() async {
    await _pipeline?.dispose();
    await _cameraController?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('HomeRef • Offside Module 1')),
      body: Column(
        children: [
          Expanded(
            child: _cameraController == null || !_cameraController!.value.isInitialized
                ? const Center(child: CircularProgressIndicator())
                : CameraPreview(_cameraController!),
          ),
          _DecisionPanel(status: _status, decision: _lastDecision),
        ],
      ),
    );
  }
}

class _DecisionPanel extends StatelessWidget {
  const _DecisionPanel({required this.status, required this.decision});

  final String status;
  final OffsideDecision? decision;

  @override
  Widget build(BuildContext context) {
    final decisionText = decision == null
        ? 'No offside incident detected yet'
        : '${decision!.decision} • ${(decision!.confidence * 100).toStringAsFixed(1)}%';

    return Container(
      padding: const EdgeInsets.all(12),
      color: Colors.black87,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(status, style: const TextStyle(fontSize: 13)),
          const SizedBox(height: 8),
          Text(
            decisionText,
            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
          ),
          if (decision != null)
            Text(
              '${decision!.lawReference}\n${decision!.reason}',
              style: const TextStyle(fontSize: 12, color: Colors.white70),
            ),
        ],
      ),
    );
  }
}
