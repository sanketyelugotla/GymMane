import 'package:flutter/material.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';

import '../l10n/l10n.dart';
import '../models/exercise.dart';
import '../models/workout.dart';
import '../state/fit_state.dart';
import '../theme/app_colors.dart';
import '../theme/app_theme.dart';
import 'exercise_media.dart';
import 'glass.dart';
import 'svg_icon.dart';
import 'ui_kit.dart';

/// The 7-day "which routine runs on which weekday" list, shared by the
/// Routines screen and the Home screen.
class WeeklyPlanCard extends StatelessWidget {
  const WeeklyPlanCard({super.key});

  @override
  Widget build(BuildContext context) {
    final gc = context.gc;
    return SoftCard(
      radius: 22,
      borderColor: Colors.transparent,
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
      child: Column(children: [for (int i = 0; i < 7; i++) _dayRow(context, gc, i)]),
    );
  }

  Widget _dayRow(BuildContext context, GymColors gc, int i) {
    final weekday = fit.weekdayAt(i);
    final day = fit.dateForWeekday(i);
    final assigned = fit.routinesOn(day);
    final isToday = todayDate().weekday == weekday;
    final only = assigned.length == 1 ? assigned.first : null;
    return Pressable(
      scale: 0.98,
      onTap: () => only != null && only.exerciseIds.isNotEmpty
          ? showDayPlanSheet(context, weekday, day, only)
          : pickRoutineForDay(context, weekday, day),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        child: Row(
          children: [
            Text(t.weekdayShort(weekday),
                maxLines: 1,
                softWrap: false,
                style: AppTheme.f(14, weight: FontWeight.w600, color: isToday ? gc.ember : gc.text)),
            const SizedBox(width: 14),
            if (fit.movedOn(day)) ...[
              Icon(PhosphorIconsBold.arrowsLeftRight, size: 12, color: gc.brass),
              const SizedBox(width: 6),
            ],
            Expanded(
              child: Text(assigned.isEmpty ? t.restDayShort : assigned.map(fit.routineTitle).join(' + '),
                  textAlign: TextAlign.right,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTheme.f(14, weight: FontWeight.w500, color: assigned.isNotEmpty ? gc.text : gc.textTertiary)),
            ),
            const SizedBox(width: 8),
            SvgPathIcon(Ic.chevronRight, size: 14, color: gc.textTertiary),
          ],
        ),
      ),
    );
  }
}

/// Opens the "assign a routine to this weekday" sheet — a permanent change
/// to [FitState.weeklyPlan], independent of starting a session today.
void pickRoutineForDay(BuildContext context, int weekday, DateTime day) {
  final gc = context.gc;
  final routines = [
    for (final group in fit.routineGroups) ...fit.routinesInGroup(group),
    ...fit.routinesInGroup(''),
  ];
  showAppSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (sheet) => AnimatedBuilder(
      animation: fit,
      builder: (sheet, _) => Container(
        constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(sheet).height * 0.72),
        padding: sheetPad(sheet),
        decoration: sheetDecoration(gc),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const SheetHandle(),
            const SizedBox(height: 16),
            SheetTitle(titleCase(t.setDay(t.weekday(weekday).toUpperCase()))),
            if (fit.multiPlan) ...[
              const SizedBox(height: 4),
              Text(t.multiPlanHint, style: AppTheme.f(12.5, weight: FontWeight.w500, color: gc.textSecondary)),
            ],
            if (fit.movedOn(day)) ...[
              const SizedBox(height: 14),
              OptionGroup([
                OptionItem(
                  t.backToPlan,
                  icon: PhosphorIconsRegular.arrowCounterClockwise,
                  detail: fit.routinesOn(day).map(fit.routineTitle).join(' + '),
                  onTap: () {
                    fit.undoMoves(day);
                    Navigator.pop(sheet);
                  },
                ),
              ]),
            ],
            const SizedBox(height: 14),
            Flexible(
              child: OptionGroup(
                scroll: true,
                [
                  OptionItem(
                    t.newRoutine,
                    icon: PhosphorIconsRegular.plusCircle,
                    onTap: () {
                      final id = fit.createRoutine();
                      if (fit.multiPlan) {
                        fit.togglePlanDay(weekday, id);
                      } else {
                        fit.assignRoutineToDay(weekday, id);
                      }
                      Navigator.pop(sheet);
                      fit.openRoutine(id);
                    },
                  ),
                  OptionItem(
                    t.restDayShort,
                    icon: PhosphorIconsRegular.moonStars,
                    selected: fit.planIdsOn(weekday).isEmpty,
                    onTap: () {
                      fit.assignRoutineToDay(weekday, null);
                      Navigator.pop(sheet);
                    },
                  ),
                  for (final r in routines)
                    OptionItem(
                      fit.routineTitle(r),
                      detail: r.group.isEmpty ? null : r.group,
                      selected: fit.plannedOn(weekday, r.id),
                      onTap: () {
                        if (fit.multiPlan) return fit.togglePlanDay(weekday, r.id);
                        fit.assignRoutineToDay(weekday, r.id);
                        Navigator.pop(sheet);
                      },
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

/// Shows what's actually planned for a weekday that already has a routine
/// assigned — its exercise list, plus quick actions to edit or start it.
void showDayPlanSheet(BuildContext context, int weekday, DateTime day, Routine routine) {
  final gc = context.gc;
  final exercises = fit.routineExercises(routine);
  showAppSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (sheet) => Container(
      constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(sheet).height * 0.82),
      padding: sheetPad(sheet),
      decoration: sheetDecoration(gc),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SheetHandle(),
          const SizedBox(height: 16),
          SheetTitle(fit.routineTitle(routine),
              subtitle: '${titleCase(t.weekday(weekday))} · ${t.exerciseCount(exercises.length)}'),
          const SizedBox(height: 14),
          Flexible(
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (final ex in exercises) _exerciseRow(gc, routine, ex),
                  const SizedBox(height: 6),
                  GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () {
                      Navigator.pop(sheet);
                      pickRoutineForDay(context, weekday, day);
                    },
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 10),
                      child: Text(titleCase(t.setDay(t.weekday(weekday))),
                          textAlign: TextAlign.center,
                          style: AppTheme.f(13, weight: FontWeight.w600, color: gc.textSecondary)),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          Row(children: [
            GhostButton(
              label: t.editEntry,
              icon: PhosphorIconsRegular.pencilSimple,
              onTap: () {
                Navigator.pop(sheet);
                fit.openRoutine(routine.id);
              },
            ),
            const SizedBox(width: 10),
            Expanded(
              child: PrimaryButton(
                label: t.startWorkout,
                onTap: () {
                  Navigator.pop(sheet);
                  fit.startRoutine(routine);
                },
              ),
            ),
          ]),
        ],
      ),
    ),
  );
}

Widget _exerciseRow(GymColors gc, Routine routine, Exercise ex) {
  return Padding(
    padding: const EdgeInsets.symmetric(vertical: 6),
    child: Row(children: [
      SizedBox(width: 40, child: ExerciseMedia(ex: ex, height: 40, radius: 10, bordered: false)),
      const SizedBox(width: 12),
      Expanded(
        child: Text(exerciseName(ex),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppTheme.f(14.5, weight: FontWeight.w600, color: gc.text)),
      ),
      const SizedBox(width: 8),
      Text(t.setCount(fit.routineSets(routine, ex.id)),
          style: AppTheme.f(12.5, weight: FontWeight.w500, color: gc.textTertiary)),
    ]),
  );
}
