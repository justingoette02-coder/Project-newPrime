import 'dart:async';
import 'dart:convert';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../data/exercise_catalog.dart';
import '../data/hevy_seed.dart';
import '../data/templates.dart';
import '../models/models.dart';
import '../platform/platform_api.dart';
import '../platform/platform_services.dart';
import 'gamification.dart';
import 'hevy_csv_importer.dart';
import 'local_store.dart';

// Ergebnis eines abgeschlossenen Workouts (fuer die Belohnungs-Anzeige).
class WorkoutResult {
  final int xpEarned;
  final List<String> prExercises;
  final bool leveledUp;
  final int newLevel;
  final int streak;
  final int? durationMinutes;
  final int setCount;
  final double volume;
  // Plan, dessen Trainingstag vom absolvierten Training abweicht (Uebungen
  // getauscht/hinzugefuegt/entfernt oder Satzanzahl geaendert).
  final String? changedProgram;
  final String? changedSession;
  final List<ExerciseTemplate> performedExercises;

  WorkoutResult({
    required this.xpEarned,
    required this.prExercises,
    required this.leveledUp,
    required this.newLevel,
    required this.streak,
    this.durationMinutes,
    this.setCount = 0,
    this.volume = 0,
    this.changedProgram,
    this.changedSession,
    this.performedExercises = const [],
  });
}

/// Ergebnis eines Imports (CSV, Seed, Backup).
class ImportSummary {
  final int sessions; // Sessions in der Quelle
  final int added; // davon neu
  final int totalSessions;
  final int sets;
  final int xp;
  final int streak;
  const ImportSummary(this.sessions, this.added, this.totalSessions, this.sets,
      this.xp, this.streak);
}

// Zentraler App-Zustand (Orchestrator). Persistenz laeuft ueber LocalStore,
// der CSV-Import ueber HevyCsvImporter, Browser-Funktionen ueber PlatformApi.
class AppState extends ChangeNotifier {
  AppState({LocalStore? store, PlatformApi? platform})
      : _store = store ?? LocalStore(),
        platform = platform ?? createPlatform();

  final LocalStore _store;
  final PlatformApi platform;

  // ======================================================================
  // Zustand
  // ======================================================================

  List<Program> get suggestedPrograms => Templates.suggested;
  final List<Program> customPrograms = [];
  String? selectedProgramName;

  int xp = 0;
  int streak = 0;
  int shields = 1;
  DateTime? lastWorkoutDate;
  DateTime? streakStartDate;
  String displayName = 'Athlet';
  AppSettings settings = const AppSettings();

  int _appliedSeedVersion = 0;
  final Map<String, int> _restOverrides = {};

  // Historie aller abgeschlossenen Saetze — immer aus [logs] abgeleitet.
  final List<CompletedSet> history = [];
  final List<WorkoutLog> logs = [];

  // Uebungsbibliothek
  final List<ExerciseDefinition> customExercises = [];
  final Set<String> hiddenExercises = {};

  // Laufendes Training
  ActiveWorkout? activeWorkout;
  Timer? _restTimer;
  Timer? _persistDebounce;
  String? _lastNotificationText;

  /// true, wenn das letzte Speichern fehlschlug (z.B. Speicher voll).
  bool saveFailed = false;

  // ======================================================================
  // Abgeleitete Werte
  // ======================================================================

  List<Program> get allPrograms => [...customPrograms, ...suggestedPrograms];

  Program get activeProgram {
    final name = selectedProgramName;
    if (name != null) {
      for (final p in allPrograms) {
        if (p.name == name) return p;
      }
    }
    return customPrograms.isNotEmpty
        ? customPrograms.first
        : suggestedPrograms.first;
  }

  Program? programByName(String name) {
    for (final p in allPrograms) {
      if (p.name == name) return p;
    }
    return null;
  }

  int get level => LevelSystem.levelForXp(xp);
  double get levelProgress => LevelSystem.levelProgress(xp);
  int get xpIntoLevel => LevelSystem.xpIntoLevel(xp);
  int get xpForNextLevel => LevelSystem.xpForNextLevel(xp);
  int get effectiveStreak =>
      AuraDecay.effectiveStreak(streak, lastWorkoutDate, DateTime.now());
  AuraTier get auraTier => AuraTier.forStreak(effectiveStreak);

  bool get isStreakAtRisk {
    if (lastWorkoutDate == null) return false;
    final today = DateTime.now();
    final diff = DateTime(today.year, today.month, today.day)
        .difference(DateTime(lastWorkoutDate!.year, lastWorkoutDate!.month,
            lastWorkoutDate!.day))
        .inDays;
    return diff >= 2;
  }

  int get nextSessionIndex =>
      Rotation.nextSessionIndex(logs, activeProgram.sessions);

  SessionTemplate get nextSession {
    final sessions = activeProgram.sessions;
    if (sessions.isEmpty) {
      return const SessionTemplate(name: 'Freies Training', exercises: []);
    }
    return sessions[nextSessionIndex.clamp(0, sessions.length - 1)];
  }

  // ======================================================================
  // Uebungsbibliothek
  // ======================================================================

  List<ExerciseDefinition>? _libraryCache;
  Map<String, ExerciseDefinition>? _defsCache;

  void _invalidateLibrary() {
    _libraryCache = null;
    _defsCache = null;
  }

  /// Alle bekannten Definitionen nach Name (inkl. ausgeblendeter).
  /// Prioritaet: eigene > eingebaute > nur aus Historie/Plaenen bekannte.
  Map<String, ExerciseDefinition> get _defs {
    final cached = _defsCache;
    if (cached != null) return cached;
    final map = <String, ExerciseDefinition>{};
    // Namen, die nur in Historie/Plaenen vorkommen (z.B. alte Hevy-Uebungen).
    final fallbackMuscle = <String, MuscleGroup>{};
    for (final s in history) {
      if (s.muscle != null) fallbackMuscle[s.exerciseName] = s.muscle!;
    }
    for (final p in allPrograms) {
      for (final sess in p.sessions) {
        for (final ex in sess.exercises) {
          fallbackMuscle.putIfAbsent(ex.name, () => ex.muscle);
        }
      }
    }
    final names = <String>{
      ...history.map((s) => s.exerciseName),
      ...fallbackMuscle.keys,
    };
    for (final n in names) {
      map[n] = ExerciseDefinition(
          name: n, primary: fallbackMuscle[n] ?? MuscleGroup.fullBody);
    }
    map.addAll(ExerciseCatalog.byName);
    for (final c in customExercises) {
      map[c.name] = c;
    }
    return _defsCache = map;
  }

  /// Sichtbare Bibliothek, alphabetisch.
  List<ExerciseDefinition> get library {
    final cached = _libraryCache;
    if (cached != null) return cached;
    final list = _defs.values
        .where((d) => !hiddenExercises.contains(d.name))
        .toList()
      ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
    return _libraryCache = list;
  }

  List<ExerciseDefinition> get hiddenLibrary => _defs.values
      .where((d) => hiddenExercises.contains(d.name))
      .toList()
    ..sort((a, b) => a.name.compareTo(b.name));

  ExerciseDefinition? definitionFor(String name) => _defs[name];

  bool isBuiltInExercise(String name) =>
      ExerciseCatalog.byName.containsKey(name);

  bool exerciseExists(String name) => _defs.containsKey(name.trim());

  /// Wie oft eine Uebung trainiert wurde (Anzahl Trainingstage).
  int sessionCountFor(String name) =>
      logs.where((l) => l.sets.any((s) => s.exerciseName == name)).length;

  /// Zuletzt genutzte Uebungen (fuer die Auswahl ganz oben).
  List<String> recentExerciseNames({int limit = 12}) {
    final seen = <String>[];
    for (int i = logs.length - 1; i >= 0 && seen.length < limit; i--) {
      for (final s in logs[i].sets) {
        if (!seen.contains(s.exerciseName) &&
            !hiddenExercises.contains(s.exerciseName)) {
          seen.add(s.exerciseName);
          if (seen.length >= limit) break;
        }
      }
    }
    return seen;
  }

  /// Eigene Uebung anlegen. Liefert eine Fehlermeldung oder null.
  String? addCustomExercise(ExerciseDefinition def) {
    final name = def.name.trim();
    if (name.isEmpty) return 'Bitte einen Namen eingeben.';
    if (_defs.containsKey(name)) {
      return 'Eine Übung mit diesem Namen gibt es schon.';
    }
    customExercises.add(def.copyWith(name: name, isCustom: true));
    hiddenExercises.remove(name);
    _invalidateLibrary();
    save();
    notifyListeners();
    return null;
  }

  /// Uebung bearbeiten (auch eingebaute: wird als eigene Version gespeichert).
  /// Ein neuer Name benennt die Uebung ueberall um — Historie, Plaene,
  /// Pausen und laufendes Training. Existiert der neue Name schon, werden die
  /// beiden Uebungen zusammengefuehrt ([merge] muss dann true sein).
  String? updateExercise(String oldName, ExerciseDefinition def,
      {bool merge = false}) {
    final newName = def.name.trim();
    if (newName.isEmpty) return 'Bitte einen Namen eingeben.';
    final renaming = newName != oldName;
    if (renaming && _defs.containsKey(newName) && !merge) {
      return 'Eine Übung mit diesem Namen gibt es schon.';
    }
    customExercises.removeWhere((c) => c.name == oldName);
    if (renaming) {
      _renameEverywhere(oldName, newName, def.primary);
      if (merge && _defs.containsKey(newName)) {
        // Ziel-Definition behalten, nur Daten zusammenfuehren.
        _invalidateLibrary();
        save();
        notifyListeners();
        return null;
      }
    }
    customExercises.removeWhere((c) => c.name == newName);
    final builtIn = ExerciseCatalog.byName[newName];
    final changed = builtIn == null ||
        builtIn.primary != def.primary ||
        !listEquals(builtIn.secondary, def.secondary) ||
        builtIn.equipment != def.equipment ||
        builtIn.kind != def.kind;
    if (changed) {
      customExercises.add(def.copyWith(name: newName, isCustom: true));
    }
    // Primaere Muskelgruppe in den Plaenen aktuell halten.
    _updatePlanMuscle(newName, def.primary);
    _invalidateLibrary();
    save();
    notifyListeners();
    return null;
  }

  /// Uebung aus der Bibliothek entfernen. Eigene werden geloescht, eingebaute
  /// ausgeblendet. Historie bleibt immer erhalten.
  void removeExercise(String name) {
    final wasCustom = customExercises.any((c) => c.name == name);
    customExercises.removeWhere((c) => c.name == name);
    _invalidateLibrary();
    // Eingebaute bzw. noch in Historie/Plaenen bekannte Uebungen ausblenden.
    if (!wasCustom || _defs.containsKey(name)) hiddenExercises.add(name);
    _invalidateLibrary();
    save();
    notifyListeners();
  }

  void restoreExercise(String name) {
    hiddenExercises.remove(name);
    _invalidateLibrary();
    save();
    notifyListeners();
  }

  void _renameEverywhere(String from, String to, MuscleGroup muscle) {
    for (int i = 0; i < logs.length; i++) {
      final l = logs[i];
      if (!l.sets.any((s) => s.exerciseName == from)) continue;
      logs[i] = l.copyWith(
          sets: [
        for (final s in l.sets)
          s.exerciseName == from ? s.renamed(to, muscle: muscle) : s
      ]);
    }
    for (int p = 0; p < customPrograms.length; p++) {
      final prog = customPrograms[p];
      customPrograms[p] = Program(
        name: prog.name,
        isCustom: true,
        sessions: [
          for (final s in prog.sessions)
            SessionTemplate(name: s.name, exercises: [
              for (final e in s.exercises)
                e.name == from ? e.copyWith(name: to, muscle: muscle) : e
            ])
        ],
      );
    }
    final rest = _restOverrides.remove(from);
    if (rest != null) _restOverrides.putIfAbsent(to, () => rest);
    final active = activeWorkout;
    if (active != null) {
      for (final e in active.exercises) {
        if (e.name == from) {
          e.template = e.template.copyWith(name: to, muscle: muscle);
        }
      }
      _persistActive();
    }
    _recomputeFromLogs();
  }

  void _updatePlanMuscle(String name, MuscleGroup muscle) {
    for (int p = 0; p < customPrograms.length; p++) {
      final prog = customPrograms[p];
      customPrograms[p] = Program(
        name: prog.name,
        isCustom: true,
        sessions: [
          for (final s in prog.sessions)
            SessionTemplate(name: s.name, exercises: [
              for (final e in s.exercises)
                e.name == name ? e.copyWith(muscle: muscle) : e
            ])
        ],
      );
    }
  }

  /// Plan-Eintrag mit sinnvollen Standards fuer eine Uebung.
  ExerciseTemplate templateFor(String name) {
    final def = definitionFor(name);
    final kind = def?.kind ?? ExerciseKind.weightReps;
    final isolation = def != null &&
        def.secondary.isEmpty &&
        kind == ExerciseKind.weightReps;
    return ExerciseTemplate(
      name: name,
      muscle: def?.primary ?? MuscleGroup.fullBody,
      targetSets: 3,
      repMin: kind == ExerciseKind.duration ? 30 : (isolation ? 10 : 8),
      repMax: kind == ExerciseKind.duration ? 60 : (isolation ? 15 : 12),
    );
  }

  ExerciseKind kindOf(String name) =>
      definitionFor(name)?.kind ?? ExerciseKind.weightReps;

  // ======================================================================
  // Statistik
  // ======================================================================

  /// Harte Saetze pro Muskelgruppe der letzten 7 Tage (sekundaer = 0,5).
  Map<MuscleGroup, double> weeklySets() {
    final cutoff = DateTime.now().subtract(const Duration(days: 7));
    return MuscleVolume.setsPerMuscle(
        history.where((s) => !s.date.isBefore(cutoff)), definitionFor);
  }

  /// Tonnage (kg) der letzten 7 Tage.
  double weeklyTonnage() {
    final cutoff = DateTime.now().subtract(const Duration(days: 7));
    return history
        .where((s) => !s.date.isBefore(cutoff))
        .fold(0.0, (sum, s) => sum + s.volume);
  }

  int workoutsThisWeek() {
    final now = DateTime.now();
    final monday = DateTime(now.year, now.month, now.day)
        .subtract(Duration(days: now.weekday - 1));
    return logs.where((l) => !l.date.isBefore(monday)).length;
  }

  /// Alle Trainingstage einer Uebung (neueste zuerst) mit ihren Saetzen.
  List<(DateTime, List<CompletedSet>)> sessionsForExercise(String name) {
    final result = <(DateTime, List<CompletedSet>)>[];
    for (int i = logs.length - 1; i >= 0; i--) {
      final sets = logs[i].sets.where((s) => s.exerciseName == name).toList();
      if (sets.isNotEmpty) result.add((logs[i].date, sets));
    }
    return result;
  }

  // ======================================================================
  // Pausenzeiten
  // ======================================================================

  /// Standard-Pause einer Uebung (gespeicherter Wert oder aus Wdh-Bereich).
  int restFor(ExerciseTemplate ex) =>
      ex.restSeconds ?? _restOverrides[ex.name] ?? RestDefaults.forExercise(ex);

  int defaultRestForName(String name) =>
      _restOverrides[name] ?? RestDefaults.forExercise(templateFor(name));

  /// Pause nach einem bestimmten Satz: eigener Satz-Wert > Uebungs-Wert.
  /// Nach Aufwaermsaetzen standardmaessig hoechstens 60 s.
  int restAfterSet(ExerciseInstance ex, SetEntry set) {
    if (set.restSeconds != null) return set.restSeconds!;
    final rest = restFor(ex.template);
    return set.isWarmup && rest > warmupRestSeconds ? warmupRestSeconds : rest;
  }

  static const int warmupRestSeconds = 60;

  void setRestOverride(String exerciseName, int seconds) {
    _restOverrides[exerciseName] = seconds;
    save();
    notifyListeners();
  }

  void setDisplayName(String name) {
    if (name.isEmpty) return;
    displayName = name;
    save();
    notifyListeners();
  }

  void updateSettings(AppSettings s) {
    final before = settings;
    settings = s;
    if (activeWorkout != null) {
      if (before.keepScreenOn != s.keepScreenOn) {
        platform.setKeepScreenOn(s.keepScreenOn);
      }
      if (!s.notifications) platform.clearWorkoutNotifications();
      _lastNotificationText = null;
      _syncPlatform();
    }
    save();
    notifyListeners();
  }

  // ======================================================================
  // Programm-Verwaltung
  // ======================================================================

  void selectProgram(String name) {
    selectedProgramName = name;
    save();
    notifyListeners();
  }

  /// Eigenen Plan anlegen oder ersetzen. [replacing] = alter Name beim
  /// Umbenennen (Position in der Liste bleibt erhalten).
  void addOrUpdateCustomProgram(Program program, {String? replacing}) {
    final custom = Program(
        name: program.name, sessions: program.sessions, isCustom: true);
    final key = replacing ?? program.name;
    final idx = customPrograms.indexWhere((p) => p.name == key);
    if (idx >= 0) {
      customPrograms[idx] = custom;
    } else {
      customPrograms.add(custom);
    }
    if (replacing != null && replacing != program.name) {
      customPrograms.removeWhere(
          (p) => p.name == program.name && !identical(p, custom));
      if (activeWorkout?.programName == replacing) {
        // laufendes Training bleibt dem umbenannten Plan zugeordnet
        activeWorkout = ActiveWorkout(
          name: activeWorkout!.name,
          startedAt: activeWorkout!.startedAt,
          programName: program.name,
          exercises: activeWorkout!.exercises,
          note: activeWorkout!.note,
          restEndsAt: activeWorkout!.restEndsAt,
          restTotalSeconds: activeWorkout!.restTotalSeconds,
          restLabel: activeWorkout!.restLabel,
        );
        _persistActive();
      }
    }
    selectedProgramName = program.name;
    _invalidateLibrary();
    save();
    notifyListeners();
  }

  void deleteCustomProgram(String name) {
    customPrograms.removeWhere((p) => p.name == name);
    if (selectedProgramName == name) {
      selectedProgramName = activeProgram.name;
    }
    _invalidateLibrary();
    save();
    notifyListeners();
  }

  /// Freien Namen finden ("Plan (Kopie)", "Plan (Kopie 2)", ...).
  String uniqueProgramName(String base) {
    final names = allPrograms.map((p) => p.name).toSet();
    if (!names.contains(base)) return base;
    var i = 1;
    while (true) {
      final candidate = i == 1 ? '$base (Kopie)' : '$base (Kopie $i)';
      if (!names.contains(candidate)) return candidate;
      i++;
    }
  }

  // ======================================================================
  // Laufendes Training
  // ======================================================================

  bool get hasActiveWorkout => activeWorkout != null;

  /// Saetze fuer eine Uebung vorbereiten: Aufwaermsaetze und Arbeitssaetze
  /// wie in der letzten Einheit, Werte vorbelegt + "Vorher"-Referenz.
  List<SetEntry> _prefilledSets(ExerciseTemplate ex) {
    final last = lastSessionSetsFor(ex.name);
    final warm = last.where((s) => s.isWarmup).toList();
    final work = last.where((s) => !s.isWarmup).toList();
    final sets = <SetEntry>[];
    for (final w in warm) {
      sets.add(SetEntry(
        type: SetType.warmup,
        weight: w.weight,
        reps: w.reps,
        durationSeconds: w.durationSeconds,
        prevWeight: w.weight,
        prevReps: w.reps,
      ));
    }
    for (int i = 0; i < ex.targetSets; i++) {
      final prev = i < work.length ? work[i] : null;
      final fill = prev ?? (work.isNotEmpty ? work.last : null);
      sets.add(SetEntry(
        type: prev != null && prev.type != SetType.warmup
            ? prev.type
            : SetType.normal,
        weight: fill?.weight,
        reps: fill?.reps,
        durationSeconds: fill?.durationSeconds,
        prevWeight: prev?.weight,
        prevReps: prev?.reps,
      ));
    }
    return sets;
  }

  void startSession(SessionTemplate template, {String? programName}) {
    _startWorkout(ActiveWorkout(
      name: template.name,
      startedAt: DateTime.now(),
      programName: programName ?? _programContaining(template),
      exercises: [
        for (final ex in template.exercises)
          ExerciseInstance(template: ex, sets: _prefilledSets(ex)),
      ],
    ));
  }

  void startEmptyWorkout() {
    _startWorkout(
        ActiveWorkout(name: 'Freies Training', startedAt: DateTime.now()));
  }

  String? _programContaining(SessionTemplate t) {
    for (final p in allPrograms) {
      if (p.sessions.any((s) => identical(s, t))) return p.name;
    }
    for (final p in allPrograms) {
      if (p.sessions.any((s) => s.name == t.name)) return p.name;
    }
    return null;
  }

  void _startWorkout(ActiveWorkout w) {
    _restTimer?.cancel();
    activeWorkout = w;
    _lastNotificationText = null;
    if (settings.keepScreenOn) platform.setKeepScreenOn(true);
    _persistActive(immediate: true);
    _syncPlatform();
    notifyListeners();
  }

  /// Benachrichtigungs-Berechtigung anfragen (aus einer Nutzer-Geste).
  Future<String> requestNotificationPermission() async {
    final r = await platform.requestNotificationPermission();
    _lastNotificationText = null;
    _syncPlatform();
    notifyListeners();
    return r;
  }

  void renameActiveWorkout(String name) {
    if (activeWorkout == null || name.trim().isEmpty) return;
    activeWorkout!.name = name.trim();
    _changed();
  }

  void setWorkoutNote(String note) {
    if (activeWorkout == null) return;
    activeWorkout!.note = note;
    _changed(notify: false);
  }

  void addExercisesToActive(List<String> names) {
    final w = activeWorkout;
    if (w == null) return;
    for (final n in names) {
      final t = templateFor(n);
      w.exercises.add(ExerciseInstance(template: t, sets: _prefilledSets(t)));
    }
    _changed();
  }

  void removeExerciseFromActive(int index) {
    activeWorkout?.exercises.removeAt(index);
    _changed();
  }

  void moveActiveExercise(int oldIndex, int newIndex) {
    final list = activeWorkout?.exercises;
    if (list == null) return;
    if (newIndex < 0 || newIndex >= list.length) return;
    final e = list.removeAt(oldIndex);
    list.insert(newIndex, e);
    _changed();
  }

  /// Uebung tauschen: Satzanzahl, Wdh-Bereich und Pause bleiben, die Werte
  /// kommen aus der Historie der neuen Uebung.
  void replaceActiveExercise(int index, String newName) {
    final w = activeWorkout;
    if (w == null) return;
    final old = w.exercises[index];
    final def = definitionFor(newName);
    final working = old.sets.where((s) => !s.isWarmup).length;
    final t = old.template.copyWith(
      name: newName,
      muscle: def?.primary ?? old.template.muscle,
      targetSets: working == 0 ? old.template.targetSets : working,
    );
    w.exercises[index] = ExerciseInstance(
        template: t, sets: _prefilledSets(t), note: old.note);
    _changed();
  }

  void setExerciseNote(int ei, String note) {
    final w = activeWorkout;
    if (w == null) return;
    w.exercises[ei].note = note;
    _changed(notify: false);
  }

  /// Pause fuer die ganze Uebung im laufenden Training setzen. Eigene
  /// Satz-Pausen werden dabei zurueckgesetzt. Optional als Standard merken.
  void setExerciseRest(int ei, int seconds, {bool saveAsDefault = false}) {
    final w = activeWorkout;
    if (w == null) return;
    final ex = w.exercises[ei];
    ex.template = ex.template.copyWith(restSeconds: seconds);
    for (final s in ex.sets) {
      s.restSeconds = null;
    }
    if (saveAsDefault) _restOverrides[ex.name] = seconds;
    if (saveAsDefault) save();
    _changed();
  }

  /// Eigene Pause nach einem einzelnen Satz (null = Uebungs-Standard).
  void setSetRest(int ei, int si, int? seconds) {
    final w = activeWorkout;
    if (w == null) return;
    w.exercises[ei].sets[si].restSeconds = seconds;
    _changed();
  }

  void addSet(int ei, {SetType type = SetType.normal}) {
    final w = activeWorkout;
    if (w == null) return;
    final ex = w.exercises[ei];
    if (type == SetType.warmup) {
      // Aufwaermsatz vor den ersten Arbeitssatz einsortieren.
      final firstWork = ex.sets.indexWhere((s) => !s.isWarmup);
      final at = firstWork < 0 ? ex.sets.length : firstWork;
      ex.sets.insert(at, SetEntry(type: SetType.warmup));
    } else {
      SetEntry? ref;
      for (final s in ex.sets.reversed) {
        if (!s.isWarmup) {
          ref = s;
          break;
        }
      }
      ex.sets.add(SetEntry(
        type: type,
        weight: ref?.weight,
        reps: ref?.reps,
        durationSeconds: ref?.durationSeconds,
        restSeconds: ref?.restSeconds,
      ));
    }
    _changed();
  }

  void removeSet(int ei, int si) {
    final w = activeWorkout;
    if (w == null) return;
    w.exercises[ei].sets.removeAt(si);
    _changed();
  }

  /// Satz abhaken -> Mikro-Reward (Haptik + Ton). Startet ggf. die Pause.
  void toggleSetDone(int ei, int si) {
    final w = activeWorkout;
    if (w == null) return;
    final ex = w.exercises[ei];
    final set = ex.sets[si];
    // Leere Felder beim Abhaken mit der "Vorher"-Referenz fuellen.
    if (!set.done) {
      set.weight ??= set.prevWeight;
      set.reps ??= set.prevReps;
    }
    set.done = !set.done;
    if (set.done) {
      HapticFeedback.mediumImpact();
      SystemSound.play(SystemSoundType.click);
      if (settings.autoStartRest) {
        startRest(restAfterSet(ex, set), ex.name, persist: false);
      }
    }
    _changed();
  }

  void updateSet(
    int ei,
    int si, {
    double? weight,
    int? reps,
    int? durationSeconds,
    double? rpe,
    String? tempo,
    String? note,
    SetType? type,
    bool clearWeight = false,
    bool clearReps = false,
    bool clearRpe = false,
  }) {
    final w = activeWorkout;
    if (w == null) return;
    final s = w.exercises[ei].sets[si];
    if (weight != null || clearWeight) s.weight = weight;
    if (reps != null || clearReps) s.reps = reps;
    if (durationSeconds != null) s.durationSeconds = durationSeconds;
    if (rpe != null || clearRpe) s.rpe = rpe;
    if (tempo != null) s.tempo = tempo;
    if (note != null) s.note = note;
    if (type != null) s.type = type;
    // Texteingaben nicht bei jedem Tastendruck neu aufbauen.
    _changed(notify: type != null);
  }

  // ---- Pausentimer (Ende als Zeitstempel -> laeuft im Hintergrund korrekt) --

  int get restRemaining {
    final end = activeWorkout?.restEndsAt;
    if (end == null) return 0;
    final ms = end.difference(DateTime.now()).inMilliseconds;
    return ms <= 0 ? 0 : (ms / 1000).ceil();
  }

  bool get isResting => restRemaining > 0;
  int get restTotal => activeWorkout?.restTotalSeconds ?? 0;
  String? get restLabel => activeWorkout?.restLabel;

  void startRest(int seconds, String label, {bool persist = true}) {
    final w = activeWorkout;
    if (w == null || seconds <= 0) return;
    w.restEndsAt = DateTime.now().add(Duration(seconds: seconds));
    w.restTotalSeconds = seconds;
    w.restLabel = label;
    _scheduleRestEnd();
    if (persist) _changed();
  }

  void adjustRest(int deltaSeconds) {
    final w = activeWorkout;
    if (w == null || w.restEndsAt == null) return;
    final remaining = restRemaining + deltaSeconds;
    if (remaining <= 0) {
      skipRest();
      return;
    }
    w.restEndsAt = DateTime.now().add(Duration(seconds: remaining));
    w.restTotalSeconds = (w.restTotalSeconds + deltaSeconds)
        .clamp(remaining, 3600);
    _scheduleRestEnd();
    _changed();
  }

  void skipRest() {
    final w = activeWorkout;
    _restTimer?.cancel();
    if (w == null) return;
    w.restEndsAt = null;
    w.restLabel = null;
    _changed();
  }

  void _scheduleRestEnd() {
    _restTimer?.cancel();
    final end = activeWorkout?.restEndsAt;
    if (end == null) return;
    final wait = end.difference(DateTime.now());
    if (wait.isNegative) {
      activeWorkout!.restEndsAt = null;
      return;
    }
    _restTimer = Timer(wait, _onRestFinished);
  }

  void _onRestFinished() {
    final w = activeWorkout;
    if (w == null) return;
    final label = w.restLabel;
    w.restEndsAt = null;
    w.restLabel = null;
    HapticFeedback.heavyImpact();
    SystemSound.play(SystemSoundType.alert);
    if (settings.notifications && !platform.isVisible) {
      platform.showRestFinishedNotification(
          'Pause vorbei — nächster Satz!', label ?? w.name);
    }
    _changed();
  }

  // ---- Persistenz + Hintergrund-Anzeige des laufenden Trainings ----

  void _changed({bool notify = true}) {
    _persistActive();
    _syncPlatform();
    if (notify) notifyListeners();
  }

  void _persistActive({bool immediate = false}) {
    _persistDebounce?.cancel();
    if (immediate) {
      _store.saveActiveWorkout(activeWorkout);
      return;
    }
    _persistDebounce = Timer(const Duration(milliseconds: 400),
        () => _store.saveActiveWorkout(activeWorkout));
  }

  static String _clock(DateTime t) =>
      '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';

  /// Hält Benachrichtigung + Tab-Titel aktuell (nur bei Textaenderung).
  void _syncPlatform() {
    final w = activeWorkout;
    if (w == null) {
      platform.setDocumentTitle(null);
      return;
    }
    final elapsed = DateTime.now().difference(w.startedAt);
    platform.setDocumentTitle('● ${formatDuration(elapsed)} · ${w.name}');
    if (!settings.notifications) return;
    final end = w.restEndsAt;
    final parts = <String>[
      'Seit ${_clock(w.startedAt)} Uhr',
      '${w.doneSets}/${w.totalSets} Sätze',
      if (end != null && end.isAfter(DateTime.now()))
        'Pause bis ${_clock(end)}:${end.second.toString().padLeft(2, '0')}',
    ];
    final body = parts.join(' · ');
    final title = 'Training läuft: ${w.name}';
    final text = '$title|$body';
    if (text == _lastNotificationText) return;
    _lastNotificationText = text;
    platform.showWorkoutNotification(title, body);
  }

  /// Vom UI im Sekundentakt aufgerufen (Tab-Titel mit Laufzeit).
  void tick() {
    if (activeWorkout == null) return;
    final elapsed = DateTime.now().difference(activeWorkout!.startedAt);
    platform.setDocumentTitle(
        '● ${formatDuration(elapsed)} · ${activeWorkout!.name}');
  }

  static String formatDuration(Duration d) {
    final h = d.inHours;
    final m = d.inMinutes % 60;
    final s = d.inSeconds % 60;
    String two(int v) => v.toString().padLeft(2, '0');
    return h > 0 ? '$h:${two(m)}:${two(s)}' : '${two(m)}:${two(s)}';
  }

  void _endWorkout() {
    _restTimer?.cancel();
    _persistDebounce?.cancel();
    activeWorkout = null;
    _lastNotificationText = null;
    _store.saveActiveWorkout(null);
    platform.clearWorkoutNotifications();
    platform.setDocumentTitle(null);
    platform.setKeepScreenOn(false);
  }

  /// Training verwerfen (nichts wird gespeichert).
  void discardWorkout() {
    _endWorkout();
    notifyListeners();
  }

  /// Saetze, die beim Beenden verworfen wuerden (nicht abgehakt).
  int get unfinishedSetCount {
    final w = activeWorkout;
    if (w == null) return 0;
    return w.totalSets - w.doneSets;
  }

  /// Workout abschliessen: XP, Streak, PR-Erkennung, Historie, speichern.
  WorkoutResult finishWorkout() {
    final w = activeWorkout!;
    final now = DateTime.now();
    final durationMinutes = now.difference(w.startedAt).inMinutes;

    final completed = <CompletedSet>[];
    final performed = <ExerciseTemplate>[];
    for (final ex in w.exercises) {
      var first = true;
      var workingDone = 0;
      for (final s in ex.sets) {
        if (!s.done) continue;
        final reps = s.reps ?? 0;
        final dur = s.durationSeconds ?? 0;
        if (reps <= 0 && dur <= 0) continue;
        final notes = [
          if (first && (ex.note?.trim().isNotEmpty ?? false)) ex.note!.trim(),
          if (s.note?.trim().isNotEmpty ?? false) s.note!.trim(),
        ];
        first = false;
        if (!s.isWarmup) workingDone++;
        completed.add(CompletedSet(
          exerciseName: ex.name,
          weight: s.weight ?? 0,
          reps: reps,
          durationSeconds: dur > 0 ? dur : null,
          rpe: s.rpe,
          restSeconds: restAfterSet(ex, s),
          tempo: s.tempo,
          note: notes.isEmpty ? null : notes.join(' · '),
          muscle: definitionFor(ex.name)?.primary ?? ex.template.muscle,
          date: w.startedAt,
          type: s.type,
        ));
      }
      if (workingDone > 0) {
        performed.add(ex.template.copyWith(targetSets: workingDone));
      }
    }

    final score = SessionScorer.scoreSession(
        completed, SessionScorer.bestEst1RMByExercise(history));
    final beforeLevel = level;
    xp += score.xp;

    history.addAll(completed);
    logs.add(WorkoutLog(
      sessionName: w.name,
      date: w.startedAt,
      sets: completed,
      xpEarned: score.xp,
      durationMinutes: durationMinutes,
      note: w.note,
    ));
    logs.sort((a, b) => a.date.compareTo(b.date));
    _applyConsistency();

    // Weicht das Training vom Plan ab? -> Plan-Update anbieten.
    String? changedProgram;
    final prog = w.programName == null ? null : programByName(w.programName!);
    if (prog != null && prog.isCustom && performed.isNotEmpty) {
      final planned = prog.sessions.where((s) => s.name == w.name).firstOrNull;
      if (planned != null && !_sameStructure(planned.exercises, performed)) {
        changedProgram = prog.name;
      }
    }

    final result = WorkoutResult(
      xpEarned: score.xp,
      prExercises: score.prExercises.toList(),
      leveledUp: level > beforeLevel,
      newLevel: level,
      streak: streak,
      durationMinutes: durationMinutes,
      setCount: completed.where((s) => !s.isWarmup).length,
      volume: completed.fold(0.0, (sum, s) => sum + s.volume),
      changedProgram: changedProgram,
      changedSession: changedProgram != null ? w.name : null,
      performedExercises: performed,
    );
    _endWorkout();
    _invalidateLibrary();
    save();
    notifyListeners();
    return result;
  }

  static bool _sameStructure(
      List<ExerciseTemplate> a, List<ExerciseTemplate> b) {
    if (a.length != b.length) return false;
    for (int i = 0; i < a.length; i++) {
      if (a[i].name != b[i].name || a[i].targetSets != b[i].targetSets) {
        return false;
      }
    }
    return true;
  }

  /// Uebernimmt Reihenfolge/Uebungen/Satzanzahl des absolvierten Trainings in
  /// den Trainingstag des Plans (Wdh-Bereiche & Pausen bleiben erhalten).
  void applyWorkoutToPlan(
      String programName, String sessionName, List<ExerciseTemplate> performed) {
    final idx = customPrograms.indexWhere((p) => p.name == programName);
    if (idx < 0) return;
    final prog = customPrograms[idx];
    customPrograms[idx] = Program(
      name: prog.name,
      isCustom: true,
      sessions: [
        for (final s in prog.sessions)
          s.name == sessionName
              ? SessionTemplate(name: s.name, exercises: [
                  for (final p in performed)
                    (s.exercises.where((e) => e.name == p.name).firstOrNull ??
                            p)
                        .copyWith(targetSets: p.targetSets)
                ])
              : s
      ],
    );
    save();
    notifyListeners();
  }

  // ======================================================================
  // Progression & Referenzwerte
  // ======================================================================

  ProgressionSuggestion? suggestionFor(ExerciseTemplate ex) {
    if (kindOf(ex.name) == ExerciseKind.duration) return null;
    final last = _lastWorkingSetsFor(ex.name);
    return Progression.suggest(last, ex.repMin, ex.repMax,
        increment: settings.weightStep);
  }

  List<CompletedSet> lastWorkingSetsFor(String exerciseName) =>
      _lastWorkingSetsFor(exerciseName);

  /// Alle Saetze (inkl. Aufwaermen) der letzten Einheit dieser Uebung.
  List<CompletedSet> lastSessionSetsFor(String exerciseName) {
    for (int i = logs.length - 1; i >= 0; i--) {
      final sets =
          logs[i].sets.where((s) => s.exerciseName == exerciseName).toList();
      if (sets.isNotEmpty) return sets;
    }
    return const [];
  }

  List<CompletedSet> _lastWorkingSetsFor(String exerciseName) =>
      lastSessionSetsFor(exerciseName).where((s) => !s.isWarmup).toList();

  // ======================================================================
  // Laden & Speichern
  // ======================================================================

  Future<void> load() async {
    final persisted = await _store.load();
    if (persisted == null) {
      // Erster Start oder beschaedigte Daten: echte Hevy-Historie als Seed.
      _mergeSessions(HevySeed.buildSessions());
      _appliedSeedVersion = HevySeed.seedVersion;
      if (displayName == 'Athlet') displayName = 'Justin';
      _ensureCurrentPlan();
    } else {
      _apply(persisted);
      // Migration: neuer eingebetteter Seed -> Historie ergaenzen, eigene
      // in der App geloggte Trainings bleiben erhalten.
      if (_appliedSeedVersion < HevySeed.seedVersion) {
        _cleanupLegacyNames();
        _mergeSessions(HevySeed.buildSessions());
        _ensureCurrentPlan();
        _appliedSeedVersion = HevySeed.seedVersion;
      } else {
        _recomputeFromLogs();
      }
    }
    await save();

    activeWorkout = await _store.loadActiveWorkout();
    if (activeWorkout != null) {
      _scheduleRestEnd();
      if (settings.keepScreenOn) platform.setKeepScreenOn(true);
      _syncPlatform();
    }
    platform.onVisible = () {
      // Nach dem Zurueckkehren: abgelaufene Pause aufraeumen + UI auffrischen.
      if (activeWorkout?.restEndsAt != null && restRemaining == 0) {
        activeWorkout!.restEndsAt = null;
        _persistActive();
      }
      _lastNotificationText = null;
      _syncPlatform();
      notifyListeners();
    };
    notifyListeners();
  }

  // Alte Seeds hatten Namen mit Leerzeichen am Ende ("Beinstrecken ").
  void _cleanupLegacyNames() {
    for (int i = 0; i < logs.length; i++) {
      final l = logs[i];
      if (!l.sets.any((s) => s.exerciseName != s.exerciseName.trim())) {
        continue;
      }
      logs[i] = l.copyWith(sets: [
        for (final s in l.sets)
          s.exerciseName != s.exerciseName.trim()
              ? s.renamed(s.exerciseName.trim())
              : s
      ]);
    }
  }

  /// Legt den aktuellen Plan als eigenen (editierbaren) Plan an.
  void _ensureCurrentPlan() {
    if (customPrograms.any((p) => p.name == Templates.currentPlanName)) {
      return;
    }
    customPrograms.insert(0, Templates.currentPlan);
    final sel = selectedProgramName;
    if (sel == null ||
        sel == Templates.currentPlanName ||
        programByName(sel) == null) {
      selectedProgramName = Templates.currentPlanName;
    }
  }

  void _apply(PersistedState p) {
    xp = p.xp;
    streak = p.streak;
    shields = p.shields;
    displayName = p.displayName;
    lastWorkoutDate = p.lastWorkoutDate;
    streakStartDate = p.streakStartDate;
    _appliedSeedVersion = p.seedVersion;
    settings = p.settings;
    _restOverrides
      ..clear()
      ..addAll(p.restOverrides);
    customPrograms
      ..clear()
      ..addAll(p.customPrograms);
    selectedProgramName = p.selectedProgramName;
    customExercises
      ..clear()
      ..addAll(p.customExercises);
    hiddenExercises
      ..clear()
      ..addAll(p.hiddenExercises);
    logs
      ..clear()
      ..addAll(p.logs);
    history.clear(); // wird aus den Logs neu aufgebaut
    // Unbekannte Auswahl NICHT zuruecksetzen: der Plan kann erst durch die
    // Migration entstehen; activeProgram faellt ohnehin sauber zurueck.
    _invalidateLibrary();
  }

  Future<void> save() async {
    final ok = await _store.save(_snapshot());
    if (ok == saveFailed) {
      saveFailed = !ok;
      notifyListeners();
    }
  }

  PersistedState _snapshot() => PersistedState(
        xp: xp,
        streak: streak,
        shields: shields,
        lastWorkoutDate: lastWorkoutDate,
        streakStartDate: streakStartDate,
        displayName: displayName,
        seedVersion: _appliedSeedVersion,
        restOverrides: _restOverrides,
        selectedProgramName: selectedProgramName,
        customPrograms: customPrograms,
        history: const [],
        logs: logs,
        customExercises: customExercises,
        hiddenExercises: hiddenExercises.toList(),
        settings: settings,
      );

  void _applyConsistency() {
    final c = StreakPolicy.replay([for (final l in logs) l.date]);
    streak = c.streakDays;
    streakStartDate = c.streakStart;
    shields = c.shields;
    lastWorkoutDate = c.lastDay;
  }

  // ======================================================================
  // Historie bearbeiten
  // ======================================================================

  void deleteLog(WorkoutLog log) {
    logs.remove(log);
    _recomputeFromLogs();
    _invalidateLibrary();
    save();
    notifyListeners();
  }

  void clearAllHistory() {
    logs.clear();
    history.clear();
    xp = 0;
    _applyConsistency();
    _invalidateLibrary();
    save();
    notifyListeners();
  }

  /// XP, Streak und Historie aus den Logs neu aufbauen (Replay) — EINE
  /// Quelle der Wahrheit fuer Live, Import, Seed, Loeschen.
  void _recomputeFromLogs() {
    logs.sort((a, b) => a.date.compareTo(b.date));
    final bestEst1RM = <String, double>{};
    int totalXp = 0;
    final rebuiltHistory = <CompletedSet>[];
    for (int i = 0; i < logs.length; i++) {
      final log = logs[i];
      rebuiltHistory.addAll(log.sets);
      final score = SessionScorer.scoreSession(log.sets, bestEst1RM);
      totalXp += score.xp;
      if (score.xp != log.xpEarned) logs[i] = log.copyWith(xpEarned: score.xp);
    }
    history
      ..clear()
      ..addAll(rebuiltHistory);
    xp = totalXp;
    _applyConsistency();
  }

  static int _minuteKey(DateTime d) =>
      DateTime(d.year, d.month, d.day, d.hour, d.minute).millisecondsSinceEpoch;

  /// Sessions einfuegen: gleiche Startminute ersetzt das vorhandene Log
  /// (kein Duplikat bei erneutem Import), alles andere bleibt erhalten.
  int _mergeSessions(List<ImportedSession> sessions) {
    final byMinute = <int, int>{
      for (int i = 0; i < logs.length; i++) _minuteKey(logs[i].date): i,
    };
    int added = 0;
    for (final s in sessions) {
      final sets = [
        for (final c in s.sets)
          c.muscle != null
              ? c
              : c.renamed(c.exerciseName,
                  muscle: definitionFor(c.exerciseName)?.primary ??
                      ExerciseCatalog.byName[c.exerciseName]?.primary),
      ];
      final log = WorkoutLog(
        sessionName: s.title,
        date: s.start,
        sets: sets,
        xpEarned: 0,
        durationMinutes: s.durationMinutes,
      );
      final existing = byMinute[_minuteKey(s.start)];
      if (existing != null) {
        logs[existing] = log;
      } else {
        byMinute[_minuteKey(s.start)] = logs.length;
        logs.add(log);
        added++;
      }
    }
    _recomputeFromLogs();
    _invalidateLibrary();
    return added;
  }

  ImportSummary _summary(int sourceSessions, int added) => ImportSummary(
      sourceSessions, added, logs.length, history.length, xp, streak);

  // ======================================================================
  // Import / Export
  // ======================================================================

  /// Eingebettete Hevy-Historie (erneut) einspielen — ergaenzt nur.
  ImportSummary applyEmbeddedSeed() {
    final sessions = HevySeed.buildSessions();
    final added = _mergeSessions(sessions);
    _appliedSeedVersion = HevySeed.seedVersion;
    save();
    notifyListeners();
    return _summary(sessions.length, added);
  }

  /// Hevy-CSV waehlen und importieren. Bestehende Trainings bleiben, gleiche
  /// Trainings (gleiche Startzeit) werden aktualisiert statt verdoppelt.
  Future<ImportSummary?> importHevyCsv() async {
    final picked = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['csv'],
      withData: true,
    );
    if (picked == null || picked.files.isEmpty) return null;
    final bytes = picked.files.first.bytes;
    if (bytes == null) return null;
    return importHevyCsvBytes(bytes);
  }

  ImportSummary? importHevyCsvBytes(List<int> bytes) {
    final sessions = HevyCsvImporter.parse(bytes,
        muscleByName: {for (final d in _defs.values) d.name: d.primary});
    if (sessions == null || sessions.isEmpty) return null;
    final added = _mergeSessions(sessions);
    save();
    notifyListeners();
    return _summary(sessions.length, added);
  }

  /// Komplettes Backup als JSON (Plaene, Uebungen, Historie, Einstellungen).
  String exportBackupJson() {
    final data = _snapshot().toJson()
      ..['backupFormat'] = 1
      ..['exportedAt'] = DateTime.now().toIso8601String();
    return const JsonEncoder.withIndent(' ').convert(data);
  }

  Future<bool> downloadBackup() {
    final d = DateTime.now();
    String two(int v) => v.toString().padLeft(2, '0');
    return platform.downloadTextFile(
        'newprime-backup-${d.year}-${two(d.month)}-${two(d.day)}.json',
        exportBackupJson());
  }

  /// Backup-Datei waehlen und wiederherstellen (ersetzt alle Daten).
  Future<ImportSummary?> restoreBackup() async {
    final picked = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['json'],
      withData: true,
    );
    if (picked == null || picked.files.isEmpty) return null;
    final bytes = picked.files.first.bytes;
    if (bytes == null) return null;
    return restoreBackupJson(utf8.decode(bytes, allowMalformed: true));
  }

  ImportSummary? restoreBackupJson(String raw) {
    try {
      final data = jsonDecode(raw) as Map<String, dynamic>;
      if (data['logs'] is! List) return null;
      final p = PersistedState.fromJson(data);
      _apply(p);
      _recomputeFromLogs();
      _appliedSeedVersion = HevySeed.seedVersion; // Seed nicht erneut mischen
      save();
      notifyListeners();
      return _summary(logs.length, logs.length);
    } catch (_) {
      return null;
    }
  }

  @override
  void dispose() {
    _restTimer?.cancel();
    _persistDebounce?.cancel();
    super.dispose();
  }
}
