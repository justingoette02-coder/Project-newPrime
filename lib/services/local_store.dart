import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/models.dart';

/// Persistierter App-Zustand (DTO). Kapselt die JSON-(De)Serialisierung,
/// getrennt vom AppState — damit die Persistenz austauschbar ist (spaeter
/// Supabase). Die Keys sind exakt die bisherigen (rueckwaertskompatibel).
class PersistedState {
  final int xp;
  final int streak;
  final int shields;
  final DateTime? lastWorkoutDate;
  final DateTime? streakStartDate;
  final String displayName;
  final int seedVersion;
  final Map<String, int> restOverrides;
  final String? selectedProgramName;
  final List<Program> customPrograms;
  final List<CompletedSet> history;
  final List<WorkoutLog> logs;
  final List<ExerciseDefinition> customExercises;
  final List<String> hiddenExercises;
  final AppSettings settings;

  const PersistedState({
    required this.xp,
    required this.streak,
    required this.shields,
    required this.lastWorkoutDate,
    required this.streakStartDate,
    required this.displayName,
    required this.seedVersion,
    required this.restOverrides,
    required this.selectedProgramName,
    required this.customPrograms,
    required this.history,
    required this.logs,
    this.customExercises = const [],
    this.hiddenExercises = const [],
    this.settings = const AppSettings(),
  });

  Map<String, dynamic> toJson() => {
        'xp': xp,
        'streak': streak,
        'shields': shields,
        'displayName': displayName,
        'seedVersion': seedVersion,
        'lastWorkoutDate': lastWorkoutDate?.toIso8601String(),
        'streakStartDate': streakStartDate?.toIso8601String(),
        'restOverrides': restOverrides,
        'selectedProgramName': selectedProgramName,
        'customPrograms': customPrograms.map((p) => p.toJson()).toList(),
        // Die Satz-Historie steckt vollstaendig in den Logs und wird beim
        // Laden daraus abgeleitet — nicht doppelt speichern (Web-Quota ~5 MB).
        'logs': logs.map((e) => e.toJson()).toList(),
        'customExercises': customExercises.map((e) => e.toJson()).toList(),
        'hiddenExercises': hiddenExercises,
        'settings': settings.toJson(),
      };

  factory PersistedState.fromJson(Map<String, dynamic> data) {
    final lwd = data['lastWorkoutDate'] as String?;
    final ssd = data['streakStartDate'] as String?;
    final ro = data['restOverrides'] as Map<String, dynamic>? ?? {};
    return PersistedState(
      xp: data['xp'] as int? ?? 0,
      streak: data['streak'] as int? ?? 0,
      shields: data['shields'] as int? ?? 1,
      displayName: data['displayName'] as String? ?? 'Athlet',
      seedVersion: data['seedVersion'] as int? ?? 0,
      lastWorkoutDate: lwd != null ? DateTime.tryParse(lwd) : null,
      streakStartDate: ssd != null ? DateTime.tryParse(ssd) : null,
      restOverrides: ro.map((k, v) => MapEntry(k, v as int)),
      selectedProgramName: data['selectedProgramName'] as String?,
      customPrograms: (data['customPrograms'] as List? ?? [])
          .map((e) => Program.fromJson(e as Map<String, dynamic>))
          .toList(),
      history: (data['history'] as List? ?? [])
          .map((e) => CompletedSet.fromJson(e as Map<String, dynamic>))
          .toList(),
      logs: (data['logs'] as List? ?? [])
          .map((e) => WorkoutLog.fromJson(e as Map<String, dynamic>))
          .toList(),
      customExercises: (data['customExercises'] as List? ?? [])
          .map((e) => ExerciseDefinition.fromJson(e as Map<String, dynamic>))
          .toList(),
      hiddenExercises:
          (data['hiddenExercises'] as List? ?? []).cast<String>().toList(),
      settings: AppSettings.fromJson(
          data['settings'] as Map<String, dynamic>? ?? const {}),
    );
  }
}

/// Nutzer-Einstellungen.
class AppSettings {
  final bool autoStartRest; // Pause startet beim Abhaken automatisch
  final bool notifications; // Benachrichtigung bei laufendem Training
  final bool keepScreenOn; // Bildschirm waehrend des Trainings anlassen
  final double weightStep; // Schrittweite +/- und Progressionsvorschlag

  const AppSettings({
    this.autoStartRest = true,
    this.notifications = true,
    this.keepScreenOn = true,
    this.weightStep = 2.5,
  });

  AppSettings copyWith({
    bool? autoStartRest,
    bool? notifications,
    bool? keepScreenOn,
    double? weightStep,
  }) =>
      AppSettings(
        autoStartRest: autoStartRest ?? this.autoStartRest,
        notifications: notifications ?? this.notifications,
        keepScreenOn: keepScreenOn ?? this.keepScreenOn,
        weightStep: weightStep ?? this.weightStep,
      );

  Map<String, dynamic> toJson() => {
        'autoStartRest': autoStartRest,
        'notifications': notifications,
        'keepScreenOn': keepScreenOn,
        'weightStep': weightStep,
      };

  factory AppSettings.fromJson(Map<String, dynamic> j) => AppSettings(
        autoStartRest: j['autoStartRest'] as bool? ?? true,
        notifications: j['notifications'] as bool? ?? true,
        keepScreenOn: j['keepScreenOn'] as bool? ?? true,
        weightStep: (j['weightStep'] as num?)?.toDouble() ?? 2.5,
      );
}

/// Lokale Persistenz ueber shared_preferences (JSON). Einzige Stelle, die den
/// konkreten Speicher kennt.
class LocalStore {
  static const String _key = 'newprime_state_v1';
  static const String _activeKey = 'newprime_active_workout_v1';

  /// Liest den gespeicherten Zustand. Gibt null zurueck, wenn nichts vorhanden
  /// ODER die Daten beschaedigt sind (Aufrufer behandelt beides als Neustart).
  Future<PersistedState?> load() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_key);
    if (raw == null) return null;
    try {
      return PersistedState.fromJson(jsonDecode(raw) as Map<String, dynamic>);
    } catch (_) {
      return null;
    }
  }

  /// Speichert den Zustand. Liefert false, wenn der Speicher voll ist oder
  /// das Schreiben fehlschlaegt (statt die App abstuerzen zu lassen).
  Future<bool> save(PersistedState state) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return await prefs.setString(_key, jsonEncode(state.toJson()));
    } catch (_) {
      return false;
    }
  }

  /// Nur das laufende Training sichern (wird bei jeder Satz-Eingabe
  /// aufgerufen — deutlich billiger als der komplette Zustand).
  Future<void> saveActiveWorkout(ActiveWorkout? workout) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      if (workout == null) {
        await prefs.remove(_activeKey);
      } else {
        await prefs.setString(_activeKey, jsonEncode(workout.toJson()));
      }
    } catch (_) {
      // Best effort — der naechste Speicherversuch folgt beim naechsten Satz.
    }
  }

  Future<ActiveWorkout?> loadActiveWorkout() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_activeKey);
    if (raw == null) return null;
    try {
      return ActiveWorkout.fromJson(jsonDecode(raw) as Map<String, dynamic>);
    } catch (_) {
      return null;
    }
  }
}
