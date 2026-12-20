import 'package:flutter_test/flutter_test.dart';
import 'package:gymmane/catalog/exercise_catalog.dart';
import 'package:gymmane/catalog/jefit_exercises.dart';
import 'package:gymmane/catalog/jefit_names.dart';
import 'package:gymmane/l10n/l10n.dart';
import 'package:gymmane/models/exercise.dart';
import 'package:gymmane/models/workout.dart';
import 'package:gymmane/services/exercise_match.dart';
import 'package:gymmane/services/local_store.dart';
import 'package:gymmane/state/fit_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'jefit_ids.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final byId = {for (final e in kExercises) e.id: e};

  setUp(() => setAppLanguage('en'));

  test('all 1273 Jefit exercises lead to one in the catalogue', () {
    expect(jefitIds, hasLength(1273));
    expect(jefitIds.values.where((id) => !byId.containsKey(id)), isEmpty);
    expect(kJefitExercises.map((e) => e.id).toSet().difference(jefitIds.values.toSet()), isEmpty);
  });

  test('the 658 exercises we had are still there and come first', () {
    expect(kExercises.length - kJefitExercises.length, 658);
    expect(kExercises.take(658).where((e) => e.id.startsWith('jefit-')), isEmpty);
  });

  test('renamed and aliased ids exist, and shown names stay unique', () {
    expect({...kJefitNames.keys, ...kJefitAliases.keys, ...kJefitModes.keys}.difference(byId.keys.toSet()), isEmpty);
    final shown = kExercises.map((e) => exerciseName(e).toLowerCase()).toList();
    expect(shown.toSet(), hasLength(shown.length));
  });

  test('every Jefit name imports to its own exercise in any language', () {
    for (final language in ['en', 'es']) {
      setAppLanguage(language);
      final wrong = [
        for (final e in kJefitExercises)
          if (matchExercise(e.name, kExercises)?.id != e.id) e.name,
        for (final entry in kJefitAliases.entries)
          for (final name in entry.value)
            if (matchExercise(name, kExercises)?.id != entry.key)
              '$name: ${matchExercise(name, kExercises)?.name} / ${byId[entry.key]!.name}',
      ];
      expect(wrong, isEmpty, reason: language);
    }
  });

  test('a renamed exercise is found by its old and its new name', () {
    final pecDeck = byId['pec-deck']!;
    expect(exerciseName(pecDeck), 'Machine Fly');
    expect(exerciseSearch('pec deck')(pecDeck), isTrue);
    expect(exerciseSearch('machine fly')(pecDeck), isTrue);
  });

  test('history and routines of a renamed exercise survive a restart', () async {
    SharedPreferences.setMockInitialValues({});
    await Store.instance.init();
    fit.resetAllData();
    fit.sessions.add(LoggedSession(DateTime(2026, 12, 1), 1800, [
      LoggedExercise('pec-deck', 'Pec Deck', 'chest', [LoggedSet(10, 40)]),
    ]));
    final routine = fit.createRoutine('Push');
    fit.toggleRoutineExercise(routine, 'pec-deck');
    fit.toggleRoutineExercise(routine, 'jefit-1270');
    fit.persistNow();
    fit.loadFromStore();
    expect(fit.sessions.single.exercises.single.id, 'pec-deck');
    expect(fit.routines.firstWhere((r) => r.id == routine).exerciseIds, ['pec-deck', 'jefit-1270']);
    fit.resetAllData();
  });
}
