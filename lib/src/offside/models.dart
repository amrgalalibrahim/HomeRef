import 'dart:ui';

enum TeamSide { attacking, defending, unknown }

class Detection {
  Detection({
    required this.className,
    required this.confidence,
    required this.boundingBox,
    required this.trackId,
    required this.teamSide,
  });

  final String className;
  final double confidence;
  final Rect boundingBox;
  final int trackId;
  final TeamSide teamSide;

  Offset get feetPoint => Offset(
        boundingBox.center.dx,
        boundingBox.bottom,
      );
}

class FrameDetections {
  FrameDetections({
    required this.timestamp,
    required this.width,
    required this.height,
    required this.items,
  });

  final DateTime timestamp;
  final int width;
  final int height;
  final List<Detection> items;

  List<Detection> get players =>
      items.where((i) => i.className == 'player' || i.className == 'goalkeeper').toList();

  Detection? get ball {
    for (final item in items) {
      if (item.className == 'ball') return item;
    }
    return null;
  }
}

class OffsideDecision {
  OffsideDecision({
    required this.decision,
    required this.confidence,
    required this.lawReference,
    required this.reason,
    required this.timestamp,
  });

  final String decision;
  final double confidence;
  final String lawReference;
  final String reason;
  final DateTime timestamp;
}
