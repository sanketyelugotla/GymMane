# GymMane: guide for Claude

Offline gym log in Flutter (Android, iOS, Wear OS, web build for self-hosting).
Read this first. Do not scan the whole repo to find something.

## Finding things: graphify first

1. Check the map below.
2. If it does not answer, ask the graph before any broad grep or file read:
   - `graphify explain "<Symbol>"` for one node and its neighbours (the most useful one)
   - `graphify path "<A>" "<B>"` for how two things connect
   - `graphify query "<SymbolA> <SymbolB>" --budget 1500` for wider context. Use real symbol or
     file names: plain-English questions match common words and return noise.
3. Then open only the files and lines it names.

After changing code, run `graphify update .` (local, no LLM tokens). `graphify-out/` is
gitignored, so on a fresh clone that same command builds it.

Known gaps in the graph, use a targeted `grep` for these:
- Dart has no call edges, so "who calls X" needs grep.
- Flutter to native links are channel name strings: `grep -rn "gymmane/<name>" lib ios android`.
- Generated `app_localizations*.dart`, docs and images are left out (`.graphifyignore`).

## Memory

Before finishing a task, save what a later session could not get from the code, this file or
git: decisions and their reasons, user preferences, gotchas, environment quirks. Update an
existing memory instead of adding a duplicate. If the project's structure changes, update this file.

## Map

| Looking for | Where |
|---|---|
| Startup and session side effects | `lib/main.dart` |
| Shell, tabs, nav bar, parked workout pill | `lib/app/app_shell.dart` |
| App state | `lib/state/`: `FitState` is the single source of truth, `fit` its global instance |
| State core (save, notify) | `lib/state/fit_core.dart` |
| Live workout logic, sets, rest | `lib/state/workout_state.dart`, UI in `lib/screens/session_screen.dart` |
| Picking muscles and exercises | `lib/screens/train_screen.dart`, `lib/state/library_state.dart` |
| Exercise data / search aliases | `lib/catalog/exercise_catalog.dart` / `exercise_aliases.dart` |
| Jefit exercises (`jefit-<n>`) / Jefit display names and aliases | `lib/catalog/jefit_exercises.dart` / `jefit_names.dart` |
| Matching names from other apps | `lib/services/exercise_match.dart` |
| Statistics, PRs | `lib/state/stats_state.dart`, `lib/models/pr.dart` |
| Progression rules, 5/3/1, warm-up ramp | `lib/models/progression.dart`, `lib/state/workout_state.dart`, `lib/widgets/progression_sheet.dart` |
| Detailed muscles | `lib/catalog/detailed_muscles.dart`, `lib/state/detailed_muscle_state.dart` |
| Nutrition | `lib/state/nutrition_state.dart`, `lib/screens/nutrition_screen.dart`, `lib/screens/nutrition/` |
| Local storage, backup | `lib/services/local_store.dart`, `backup_zip.dart`, `auto_backup.dart` |
| Importing from other apps | `lib/services/workout_import.dart` and the `*_backup.dart` files |
| Colours, text styles | `lib/theme/` (`context.gc`, `AppTheme.f`) |
| Shared widgets, sheets | `lib/widgets/ui_kit.dart`, `dialogs.dart`, `sheet_page.dart` |
| Wear OS | `lib/wear/`, scripts in `wear/`, `WEAR.md` |
| Android native | `android/app/src/main/kotlin/com/gymmane/app/` |
| iOS native | `ios/Runner/Bridges/`, widgets in `ios/GymManeWidgets/`, shared types in `ios/Shared/` |
| Device sync, server, MCP | `packages/sync/`, `server/` (`SELFHOST.md`), `mcp/` (`MCP.md`) |

The files in `lib/state/` are `part`s of `fit_state.dart`: add imports there, not in the part.
`exercise_catalog.dart`, `catalog_*.dart` and `session_screen.dart` are very large: grep, then
read a range.

### Live workout notification

`lib/services/live_workout.dart` builds one state and sends it two ways:
- iOS: `gymmane/live_activity` → `LiveActivityBridge.swift` → `WorkoutActivityAttributes.ContentState`
  → `WorkoutLiveActivity.swift`
- Android: `gymmane/live` (through `live_channel.dart`) → `LiveNotifier.kt`

Both native sides fall back to defaults when a key is missing, so a misspelled key shows wrong
data with no error. Change the Dart payload and both native readers together.

## Rules

- No accounts, no remote user data, no network (`CONTRIBUTING.md`).
- House style: no code comments, reasons go in the commit message. Small widgets, pure functions.
- Statistics come from real logged sets, never estimated or faked.
- User-visible text goes through `t.<key>`. Add the key to every `lib/l10n/app_*.arb` by text
  append (do not re-serialize the JSON), run `flutter gen-l10n`, and commit the generated files.
- A new catalog exercise also needs its text in `catalog_es.dart`, `catalog_ru.dart` and
  `catalog_uk.dart`. Tests enforce it.
  `jefit-` exercises are exempt: English only, some without a picture.
- English names come from `jefit_names.dart` first, so renaming an exercise in `kExercises` alone
  does not show. Only names come from Jefit: never copy its instructions or pictures.
- Weights of one exercise use the `...For(id)` helpers (`weightLabelFor`, `toShownFor`, `fromShownFor`,
  `weightStepFor`): each exercise can have its own kg or lb. Check new upstream code for this on merges.
- Keep AGP 8.11.1 and Kotlin 2.2.20 in `android/settings.gradle.kts` when merging upstream.

## Commands

```bash
flutter analyze --no-fatal-infos      # what CI runs
flutter test test/session_test.dart   # one file, while working
flutter test                          # everything, before committing
flutter run -d <device>               # see running.md for devices
```

Add a test with each behaviour change. `origin` is the upstream `InlitX/GymMane`, default branch `main`.
