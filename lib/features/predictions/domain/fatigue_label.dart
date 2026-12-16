/// What a prediction label from the model / EOG server means.
enum FatigueState { rested, fatigued, badSignal, needsBaseline, unknown }

/// The server's healthy label is "no fatigue", which *contains* "fatigue", so
/// the negative forms must be checked before the positive ones.
FatigueState fatigueStateOf(String prediction) {
  final p = prediction.toLowerCase().replaceAll(RegExp(r'[_-]+'), ' ').trim();
  if (p.contains('baseline')) return FatigueState.needsBaseline;
  if (p.contains('bad')) return FatigueState.badSignal;
  if (RegExp(r'\b(no|not|non) (fatigue|fatigued|tired|drowsy)\b').hasMatch(p) ||
      RegExp(r'\b(alert|normal|awake|rested)\b').hasMatch(p)) {
    return FatigueState.rested;
  }
  if (RegExp(r'fatigue|tired|drowsy').hasMatch(p)) return FatigueState.fatigued;
  return FatigueState.unknown;
}
