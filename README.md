# HomeRef — Module 1 (Offside Detection)

This repository contains a starter implementation for **Module 1: Offside detection from a single camera angle** using Flutter + TFLite.

## Included in this MVP module

- Camera frame streaming via `camera` plugin.
- YOLO-style TFLite model loading and inference pipeline.
- Detection parsing for players / ball / goalkeeper / referee / pitch lines.
- A first-pass IFAB Law 11 offside evaluator (kick-moment frame + second-last defender comparison).
- Real-time decision panel with:
  - Decision (`OFFSIDE`, `ONSIDE`, `CHECK INCOMPLETE`)
  - Confidence percentage
  - Law reference text

## Notes

- The model file in `assets/models/yolov8n_football.tflite` is a placeholder and must be replaced with a trained model.
- Team assignment in `TFLiteDetector` currently assumes a model output token; replace with robust jersey color classification for production.
- For production performance (<1s latency), move frame preprocessing + inference to an isolate and/or native plugin.

## Legal / product disclaimer

Add this disclaimer in onboarding before release:

> HomeRef is an independent educational tool. Not affiliated with FIFA/IFAB. Decisions are unofficial.
