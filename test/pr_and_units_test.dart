import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymmane/app/gymmane_app.dart';
import 'package:gymmane/l10n/l10n.dart';
import 'package:gymmane/models/pr.dart';
import 'package:gymmane/models/workout.dart';
import 'package:gymmane/screens/home_screen.dart';
import 'package:gymmane/screens/progress_screen.dart';
import 'package:gymmane/screens/session_screen.dart';
import 'package:gymmane/services/local_store.dart';
import 'package:gymmane/services/progress_reminder.dart';
import 'package:gymmane/state/fit_state.dart';
import 'package:gymmane/widgets/pr_popup.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late String bench;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await Store.instance.init();
    ProgressReminder.instance.enabled = false;
    fit.resetAllData();
    fit.onboarded = true;
    fit.setUnits('kg');
    setAppLanguage('en');
    bench = fit.allExercises.firstWhere((e) => e.primary == 'chest').id;
  });

  void logPast(List<LoggedSet> sets, {int daysAgo = 3}) {
    fit.sessions.add(LoggedSession(DateTime.now().subtract(Duration(days: daysAgo)), 600,
        [LoggedExercise(bench, 'Bench', 'chest', sets)]));
  }

  void startBench() {
    fit.startWorkout();
    fit.toggleMuscle('chest');
    fit.trainContinue();
    fit.sessionPicks
      ..clear()
      ..add(bench);
    fit.startSession();
    expect(fit.session!.exercises.single.id, bench);
  }

  void doSet(int i, double kg, int reps) {
    while (fit.session!.exercises[0].sets.length <= i) {
      fit.addSet(0);
    }
    fit.setSessionWeight(0, i, kg);
    fit.setSessionReps(0, i, reps);
    fit.toggleSet(0, i);
  }

  group('records are worked out from the whole history', () {
    test('30 kg × 10 beats 20 kg × 20 on estimated 1RM even with fewer reps', () {
      logPast([LoggedSet(20, 20)]);
      final before = fit.exercisePr(bench)!;
      expect(before.oneRm, closeTo(20 * (1 + 20 / 30), 0.01));

      startBench();
      final tick = fit.prTick;
      doSet(0, 30, 10);
      expect(fit.prTick, tick + 1, reason: 'a heavier top weight is a record');
      expect(fit.lastPr!.kind, PrEventKind.weight);
      expect(fit.lastPr!.exerciseId, bench);
      fit.finishSession();
      expect(fit.summaryPrs, 1);
      final after = fit.exercisePr(bench)!;
      expect(after.topWeight, 30);
      expect(after.oneRm, closeTo(40, 0.01));
      fit.saveAndExit();
    });

    test('more reps at a weight lifted before is a rep record', () {
      logPast([LoggedSet(8, 60)]);
      startBench();
      doSet(0, 60, 12);
      expect(fit.lastPr!.kind, PrEventKind.reps);
      expect(fit.lastPr!.value, 12);
      expect(fit.lastPr!.previous, 8);
      fit.saveAndExit();
    });

    test('the first ever set gets one "first log" card, then the session is the baseline', () {
      startBench();
      final tick = fit.prTick;
      doSet(0, 60, 5);
      expect(fit.prTick, tick + 1);
      expect(fit.lastPr!.kind, PrEventKind.first);
      doSet(1, 80, 5);
      doSet(2, 100, 5);
      expect(fit.prTick, tick + 1, reason: 'ramping up in the first session is not a string of records');
      fit.saveAndExit();
    });

    test('lighter warm-up or back-off sets never count as rep records', () {
      logPast([LoggedSet(5, 100), LoggedSet(5, 100), LoggedSet(5, 100)]); // 1500 kg, so no volume record
      startBench();
      final tick = fit.prTick;
      doSet(0, 50, 6);
      doSet(1, 70, 12);
      expect(fit.prTick, tick, reason: '50 kg and 70 kg were never lifted before');
      fit.saveAndExit();
    });

    test('a 1RM record needs a clear gain from a strength-range set', () {
      logPast([for (var i = 0; i < 6; i++) LoggedSet(5, 100)]); // 1RM 116.7, 3000 kg total
      startBench();
      final tick = fit.prTick;
      doSet(0, 97.5, 6); // 117.0 — under 1% better
      doSet(1, 60, 25); // 110 but 25 reps: estimate is unreliable anyway
      expect(fit.prTick, tick);
      doSet(2, 95, 9); // 123.5 at a weight not lifted before
      expect(fit.prTick, tick + 1);
      expect(fit.lastPr!.kind, PrEventKind.oneRm);
      fit.saveAndExit();
    });

    test('one set record per exercise per session, volume still gets its own', () {
      logPast([LoggedSet(5, 60)]);
      startBench();
      doSet(0, 80, 5);
      expect(fit.lastPr!.kind, PrEventKind.weight);
      final tick = fit.prTick;
      doSet(1, 80, 5);
      expect(fit.lastPr!.kind, PrEventKind.volume, reason: 'set 2 only ties set 1, but the total is new');
      expect(fit.prTick, tick + 1);
      doSet(2, 80, 5);
      expect(fit.prTick, tick + 1, reason: 'nothing new in set 3');
      doSet(3, 82.5, 5);
      expect(fit.prTick, tick + 1, reason: 'a heavier set later in the pyramid stays quiet');
      fit.saveAndExit();
    });

    test('lifting more total than any past session is a volume record', () {
      logPast([LoggedSet(10, 50), LoggedSet(10, 50)]); // 1000 kg, top 50, 1RM 66.7
      startBench();
      doSet(0, 40, 10); // lighter, fewer reps at ≥40? past has 10 @ 50 → no rep PR
      doSet(1, 40, 10);
      final tick = fit.prTick;
      doSet(2, 40, 10); // 1200 kg total
      expect(fit.prTick, tick + 1);
      expect(fit.lastPr!.kind, PrEventKind.volume);
      expect(fit.lastPr!.value, 1200);
      doSet(3, 40, 10);
      expect(fit.prTick, tick + 1, reason: 'volume is celebrated once per exercise per session');
      fit.saveAndExit();
    });

    test('a lighter day breaks nothing', () {
      logPast([LoggedSet(5, 80), LoggedSet(5, 80)]);
      startBench();
      final tick = fit.prTick;
      doSet(0, 60, 5);
      doSet(1, 60, 5);
      expect(fit.prTick, tick);
      fit.finishSession();
      expect(fit.summaryPrs, 0);
      fit.saveAndExit();
    });

    test('the exercise page remembers reps at the top weight and best volume', () {
      logPast([LoggedSet(5, 80), LoggedSet(3, 80)], daysAgo: 10);
      logPast([LoggedSet(10, 60), LoggedSet(10, 60), LoggedSet(10, 60)], daysAgo: 2);
      final pr = fit.exercisePr(bench)!;
      expect(pr.topWeight, 80);
      expect(pr.topReps, 5);
      expect(pr.bestVolume, 1800);
      expect(pr.date, isNotNull);
    });
  });

  group('kg or lb per exercise', () {
    test('an exercise can be shown in lb while the app stays in kg', () {
      fit.setExerciseUnits(bench, 'lb');
      expect(fit.units, 'kg');
      expect(fit.unitsFor(bench), 'lb');
      expect(fit.weightLabelFor(bench, 100), '220.5 lb');
      expect(fit.weightStepFor(bench), 5);
      expect(fit.weightLabelFor('other', 100), '100 kg');
    });

    test('the choice is saved and comes back after a reload', () {
      fit.setExerciseUnits(bench, 'lb');
      fit.persistNow();
      fit.exerciseUnits.clear();
      fit.loadFromStore();
      expect(fit.unitsFor(bench), 'lb');
    });

    test('stored weights stay in kg whichever unit the exercise shows', () {
      fit.setExerciseUnits(bench, 'lb');
      startBench();
      fit.setSessionWeightShown(0, 0, 225);
      expect(fit.session!.exercises[0].sets[0].weight, closeTo(102.06, 0.01));
      expect(fit.weightValueFor(bench, fit.session!.exercises[0].sets[0].weight), '225');
      fit.bumpSessionWeight(0, 0, 1);
      expect(fit.weightValueFor(bench, fit.session!.exercises[0].sets[0].weight), '230');
      fit.saveAndExit();
    });

    test('picking the app default clears the override', () {
      fit.setExerciseUnits(bench, 'lb');
      fit.setExerciseUnits(bench, fit.units);
      expect(fit.hasOwnUnits(bench), isFalse);
      fit.setExerciseUnits(bench, 'kg');
      expect(fit.hasOwnUnits(bench), isFalse, reason: 'same as the app setting is no override');
      fit.toggleExerciseUnits(bench);
      expect(fit.unitsFor(bench), 'lb');
    });
  });

  testWidgets('a broken record pops a card that goes away on its own', (tester) async {
    logPast([LoggedSet(5, 60)]);
    await tester.pumpWidget(const GymManeApp());
    await tester.pump();

    startBench();
    await tester.pump();
    doSet(0, 80, 5);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 700));
    expect(find.byType(PrPopup), findsOneWidget);
    expect(find.text(t.prKindWeight.toUpperCase()), findsOneWidget);
    // Without a Material ancestor overlay text renders with the debug
    // double underline.
    expect(
        find.descendant(of: find.byType(PrPopup), matching: find.byType(Material)), findsOneWidget);

    await tester.pump(PrPopup.stay);
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.byType(PrPopup), findsNothing);
    await tester.pump(const Duration(seconds: 4));
    fit.saveAndExit();
    await tester.pump();
  });

  testWidgets('a sideways flick moves between the main tabs', (tester) async {
    await tester.pumpWidget(const GymManeApp());
    await tester.pump();
    expect(fit.route, 'home');

    await tester.fling(find.byType(HomeScreen), const Offset(-260, 0), 900);
    await tester.pump(const Duration(milliseconds: 600));
    expect(fit.route, 'progress');

    await tester.fling(find.byType(ProgressScreen), const Offset(260, 0), 900);
    await tester.pump(const Duration(milliseconds: 600));
    expect(fit.route, 'home');

    await tester.fling(find.byType(HomeScreen), const Offset(260, 0), 900);
    await tester.pump(const Duration(milliseconds: 600));
    expect(fit.route, 'home', reason: 'there is nothing to the left of home');

    await tester.fling(find.byType(HomeScreen), const Offset(0, -300), 900);
    await tester.pump(const Duration(milliseconds: 600));
    expect(fit.route, 'home', reason: 'scrolling is not a tab swipe');
    await tester.pump(const Duration(seconds: 2));
  });

  testWidgets('swiping sideways in a live session moves between exercises', (tester) async {
    final chest = fit.allExercises.where((e) => e.primary == 'chest').take(3).map((e) => e.id).toList();
    fit.startWorkout();
    fit.toggleMuscle('chest');
    fit.trainContinue();
    fit.sessionPicks
      ..clear()
      ..addAll(chest);
    fit.startSession();
    fit.endCountdown();
    Future<void> settle() async {
      for (var i = 0; i < 12; i++) {
        await tester.pump(const Duration(milliseconds: 50));
      }
    }

    await tester.pumpWidget(const GymManeApp());
    await settle();
    expect(fit.session!.currentIndex, 0);

    Finder name() {
      final ex = fit.currentExercise!;
      return find.descendant(of: find.byType(SessionScreen), matching: find.text(t.catalogName(ex.id, ex.name))).first;
    }

    await tester.fling(name(), const Offset(-260, 0), 900);
    await settle();
    expect(fit.session!.currentIndex, 1);

    await tester.fling(name(), const Offset(260, 0), 900);
    await settle();
    expect(fit.session!.currentIndex, 0);

    await tester.fling(name(), const Offset(260, 0), 900);
    await settle();
    expect(fit.session!.currentIndex, 0, reason: 'there is nothing before the first exercise');

    await tester.drag(name(), const Offset(-40, 0));
    await settle();
    expect(fit.session!.currentIndex, 0, reason: 'a short drag springs back');

    // Over a set row, which used to delete the set instead.
    final sets = fit.currentExercise!.sets.length;
    final row = find.descendant(of: find.byType(SessionScreen), matching: find.text('1')).first;
    await tester.ensureVisible(row);
    await tester.fling(row, const Offset(-260, 0), 900);
    await settle();
    expect(fit.session!.currentIndex, 1);
    expect(fit.session!.exercises[0].sets.length, sets);
    fit.goToExercise(0);
    await settle();

    // The empty space under the last button answers too.
    final page = tester.getRect(find.byType(SessionScreen));
    await tester.flingFrom(Offset(page.right - 40, page.bottom - 8), const Offset(-260, 0), 900);
    await settle();
    expect(fit.session!.currentIndex, 1);
    fit.goToExercise(0);
    await settle();

    // Adding mid-workout offers the whole library, not just suggestions.
    showAddToSessionSheet(tester.element(find.byType(SessionScreen)));
    await settle();
    await tester.enterText(find.byType(TextField).last, 'rope climb');
    await settle();
    await tester.tap(find.text('Rope Climb'));
    await settle();
    expect(fit.inSession('rope-climb'), isTrue);
    fit.goToExercise(0);
    await settle();

    fit.toggleSessionLock();
    await tester.pump();
    await tester.fling(name(), const Offset(-260, 0), 900);
    await settle();
    expect(fit.session!.currentIndex, 0, reason: 'a locked screen ignores swipes');
    fit.discardSession();
    await tester.pump(const Duration(seconds: 2));
  });

  testWidgets('progress tab always offers weight and measurement logging', (tester) async {
    await tester.pumpWidget(const GymManeApp());
    await tester.pump();
    fit.goProgress();
    await tester.pump(const Duration(milliseconds: 600));

    expect(find.text(t.logWeightAction), findsOneWidget);
    expect(find.text(t.logMeasuresAction), findsOneWidget);
    // Lift the card clear of the floating nav bar on the short test screen.
    await tester.drag(find.byType(ProgressScreen), const Offset(0, -220));
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tap(find.text(t.logMeasuresAction));
    await tester.pump(const Duration(milliseconds: 600));
    expect(fit.route, 'measures');
    fit.goProgress();
    await tester.pump(const Duration(seconds: 1));
  });
}
