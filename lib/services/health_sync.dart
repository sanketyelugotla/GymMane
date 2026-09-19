import 'dart:io' show Platform;

import 'package:flutter/foundation.dart';
import 'package:health/health.dart';

import '../models/workout.dart';

/// Writes finished workouts to Health Connect so Google Fit can pick them up
/// and award Heart Points. Android-only; every call is a no-op elsewhere.
class HealthSync {
  HealthSync._();

  static final Health _health = Health();
  static bool _configured = false;

  static bool get _supported => !kIsWeb && Platform.isAndroid;

  static Future<void> _ensureConfigured() async {
    if (_configured) return;
    await _health.configure();
    _configured = true;
  }

  static Future<bool> isAvailable() async {
    if (!_supported) return false;
    await _ensureConfigured();
    return _health.isHealthConnectAvailable();
  }

  static Future<void> installHealthConnect() async {
    if (!_supported) return;
    await _ensureConfigured();
    await _health.installHealthConnect();
  }

  static Future<bool> requestAuthorization() async {
    if (!_supported) return false;
    await _ensureConfigured();
    try {
      return await _health.requestAuthorization(
        [HealthDataType.WORKOUT],
        permissions: [HealthDataAccess.WRITE],
      );
    } catch (e) {
      debugPrint('HealthSync.requestAuthorization falló: $e');
      return false;
    }
  }

  static const Map<String, HealthWorkoutActivityType> _cardioActivity = {
    'running': HealthWorkoutActivityType.RUNNING,
    'walking': HealthWorkoutActivityType.WALKING,
    'treadmill-incline-walk': HealthWorkoutActivityType.WALKING_TREADMILL,
    'cycling': HealthWorkoutActivityType.BIKING,
    'assault-bike': HealthWorkoutActivityType.BIKING_STATIONARY,
    'elliptical': HealthWorkoutActivityType.ELLIPTICAL,
    'rowing': HealthWorkoutActivityType.ROWING_MACHINE,
    'stair-climber': HealthWorkoutActivityType.STAIR_CLIMBING_MACHINE,
  };

  static HealthWorkoutActivityType _activityFor(LoggedSession session) {
    var cardioSets = 0, strengthSets = 0;
    for (final e in session.exercises) {
      final count = e.workingSets.length;
      if (_cardioActivity.containsKey(e.id)) {
        cardioSets += count;
      } else {
        strengthSets += count;
      }
    }
    if (cardioSets > strengthSets) {
      final lead = session.exercises
          .where((e) => _cardioActivity.containsKey(e.id))
          .fold<Map<String, int>>({}, (m, e) {
            m[e.id] = (m[e.id] ?? 0) + e.workingSets.length;
            return m;
          })
          .entries
          .reduce((a, b) => a.value >= b.value ? a : b)
          .key;
      return _cardioActivity[lead] ?? HealthWorkoutActivityType.STRENGTH_TRAINING;
    }
    return HealthWorkoutActivityType.STRENGTH_TRAINING;
  }

  /// Fire-and-forget: never throws into the caller.
  static Future<void> writeSession(LoggedSession session) async {
    if (!_supported) return;
    try {
      if (!(await isAvailable())) return;
      final start = session.date;
      final end = start.add(Duration(seconds: session.durationSec));
      await _health.writeWorkoutData(
        activityType: _activityFor(session),
        start: start,
        end: end.isAfter(start) ? end : start.add(const Duration(minutes: 1)),
        title: 'GymMane',
      );
    } catch (e) {
      debugPrint('HealthSync.writeSession falló: $e');
    }
  }
}
