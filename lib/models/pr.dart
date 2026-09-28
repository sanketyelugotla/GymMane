/// [first] is the very first working set ever logged for an exercise — not
/// a record to beat, but the baseline every later one is measured against.
enum PrEventKind { weight, oneRm, reps, volume, first }

/// Everything the app remembers as a record for one exercise, derived from
/// the logged sessions so it can never drift from the history.
class ExercisePr {
  const ExercisePr({
    required this.topWeight,
    required this.topReps,
    required this.oneRm,
    required this.bestVolume,
    this.date,
  });

  /// Heaviest working-set weight ever lifted (kg).
  final double topWeight;

  /// Most reps done at [topWeight].
  final int topReps;

  /// Best estimated one-rep max (kg): 30 kg × 10 beats 20 kg × 20 even though
  /// 20 reps is the bigger number, which is what makes PRs comparable across
  /// different rep ranges.
  final double oneRm;

  /// Highest volume (kg) for this exercise in a single session.
  final double bestVolume;

  /// When the current 1RM record was set.
  final DateTime? date;
}

class PrEvent {
  const PrEvent({
    required this.exerciseId,
    required this.name,
    required this.kind,
    required this.value,
    required this.previous,
    required this.weightKg,
    required this.reps,
  });

  final String exerciseId;
  final String name;
  final PrEventKind kind;

  /// New record in the kind's own unit: kg for weight/1RM/volume, reps for reps.
  final double value;
  final double previous;

  /// The set that set the record (0 for volume).
  final double weightKg;
  final int reps;
}
