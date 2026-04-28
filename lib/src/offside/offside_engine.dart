import 'dart:math';

import 'models.dart';

/// Module 1 scope: single camera-angle offside estimation.
///
/// Simplified IFAB Law 11 logic:
/// - Determine kick-point frame by ball acceleration heuristic (in pipeline).
/// - Compare attacking player's projected x-position against second-last defender.
/// - The line uses players' feet projected on the calibrated pitch plane.
class OffsideEngine {
  OffsideDecision? evaluate(FrameDetections frame, {required bool isKickMoment}) {
    if (!isKickMoment) return null;

    final ball = frame.ball;
    if (ball == null) return null;

    final attackers = frame.players.where((p) => p.teamSide == TeamSide.attacking).toList();
    final defenders = frame.players.where((p) => p.teamSide == TeamSide.defending).toList();

    if (attackers.isEmpty || defenders.length < 2) {
      return OffsideDecision(
        decision: 'CHECK INCOMPLETE',
        confidence: 0.40,
        lawReference: 'IFAB Law 11 - Offside',
        reason: 'Insufficient tracked players to compute second-last defender line.',
        timestamp: frame.timestamp,
      );
    }

    defenders.sort((a, b) => a.feetPoint.dx.compareTo(b.feetPoint.dx));

    final secondLastDefenderX = defenders[defenders.length - 2].feetPoint.dx;

    final offenders = attackers
        .where((a) => a.feetPoint.dx > secondLastDefenderX && a.feetPoint.dx > ball.feetPoint.dx)
        .toList();

    if (offenders.isEmpty) {
      return OffsideDecision(
        decision: 'ONSIDE',
        confidence: _confidenceFromSpread(attackers, defenders),
        lawReference: 'IFAB Law 11.1 + 11.2',
        reason: 'No attacking player was beyond both the ball and second-last defender at kick moment.',
        timestamp: frame.timestamp,
      );
    }

    return OffsideDecision(
      decision: 'OFFSIDE',
      confidence: _confidenceFromSpread(attackers, defenders),
      lawReference: 'IFAB Law 11.1 + 11.2',
      reason: '${offenders.length} attacking player(s) were beyond second-last defender when ball was played.',
      timestamp: frame.timestamp,
    );
  }

  double _confidenceFromSpread(List<Detection> attackers, List<Detection> defenders) {
    final attackerXs = attackers.map((p) => p.feetPoint.dx).toList();
    final defenderXs = defenders.map((p) => p.feetPoint.dx).toList();

    final spread = (attackerXs.reduce(max) - attackerXs.reduce(min)).abs() +
        (defenderXs.reduce(max) - defenderXs.reduce(min)).abs();

    return (0.75 + min(spread / 3000, 0.22)).clamp(0.5, 0.97);
  }
}
