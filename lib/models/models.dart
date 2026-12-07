// Kern-Datenmodelle fuer Project newPrime.
// Hierarchie: Program -> SessionTemplate -> ExerciseTemplate (Plan)
//             ActiveWorkout -> ExerciseInstance -> SetEntry (laufend)
//             WorkoutLog -> CompletedSet (Historie)
// Uebungen werden ueber ihren Namen identifiziert; die Stammdaten (Muskeln,
// Equipment, Art) liegen in der Uebungsbibliothek (ExerciseDefinition).

enum MuscleGroup {
  chest,
  back,
  shoulders,
  rearDelts,
  traps,
  biceps,
  triceps,
  forearms,
  core,
  lowerBack,
  quads,
  hamstrings,
  glutes,
  adductors,
  abductors,
  calves,
  cardio,
  fullBody,
}

extension MuscleGroupLabel on MuscleGroup {
  String get label {
    switch (this) {
      case MuscleGroup.chest:
        return 'Brust';
      case MuscleGroup.back:
        return 'Rücken';
      case MuscleGroup.shoulders:
        return 'Schulter';
      case MuscleGroup.rearDelts:
        return 'Hintere Schulter';
      case MuscleGroup.traps:
        return 'Nacken/Trapez';
      case MuscleGroup.biceps:
        return 'Bizeps';
      case MuscleGroup.triceps:
        return 'Trizeps';
      case MuscleGroup.forearms:
        return 'Unterarme';
      case MuscleGroup.core:
        return 'Bauch/Core';
      case MuscleGroup.lowerBack:
        return 'Unterer Rücken';
      case MuscleGroup.quads:
        return 'Quadrizeps';
      case MuscleGroup.hamstrings:
        return 'Beinbeuger';
      case MuscleGroup.glutes:
        return 'Gesäß';
      case MuscleGroup.adductors:
        return 'Adduktoren';
      case MuscleGroup.abductors:
        return 'Abduktoren';
      case MuscleGroup.calves:
        return 'Waden';
      case MuscleGroup.cardio:
        return 'Cardio';
      case MuscleGroup.fullBody:
        return 'Ganzkörper';
    }
  }
}

MuscleGroup? _muscleOrNull(Object? name) {
  if (name is! String) return null;
  for (final m in MuscleGroup.values) {
    if (m.name == name) return m;
  }
  return null;
}

enum Equipment {
  barbell,
  dumbbell,
  machine,
  cable,
  smith,
  bodyweight,
  kettlebell,
  band,
  other,
}

extension EquipmentLabel on Equipment {
  String get label {
    switch (this) {
      case Equipment.barbell:
        return 'Langhantel';
      case Equipment.dumbbell:
        return 'Kurzhantel';
      case Equipment.machine:
        return 'Maschine';
      case Equipment.cable:
        return 'Kabelzug';
      case Equipment.smith:
        return 'Multipresse';
      case Equipment.bodyweight:
        return 'Körpergewicht';
      case Equipment.kettlebell:
        return 'Kettlebell';
      case Equipment.band:
        return 'Band';
      case Equipment.other:
        return 'Sonstiges';
    }
  }
}

/// Wie eine Uebung getrackt wird.
enum ExerciseKind {
  weightReps, // Gewicht x Wdh (Standard)
  repsOnly, // Koerpergewicht, optional Zusatzgewicht
  duration, // Zeit (z.B. Plank)
}

extension ExerciseKindLabel on ExerciseKind {
  String get label {
    switch (this) {
      case ExerciseKind.weightReps:
        return 'Gewicht × Wdh';
      case ExerciseKind.repsOnly:
        return 'Wiederholungen';
      case ExerciseKind.duration:
        return 'Zeit';
    }
  }
}

/// Art eines Satzes (wie in Hevy).
enum SetType { normal, warmup, dropset, failure }

extension SetTypeLabel on SetType {
  String get label {
    switch (this) {
      case SetType.normal:
        return 'Arbeitssatz';
      case SetType.warmup:
        return 'Aufwärmsatz';
      case SetType.dropset:
        return 'Dropsatz';
      case SetType.failure:
        return 'Bis Versagen';
    }
  }

  String get short {
    switch (this) {
      case SetType.normal:
        return '';
      case SetType.warmup:
        return 'W';
      case SetType.dropset:
        return 'D';
      case SetType.failure:
        return 'F';
    }
  }
}

SetType _setTypeFromJson(Map<String, dynamic> j) {
  final raw = j['setType'];
  if (raw is String) {
    for (final t in SetType.values) {
      if (t.name == raw) return t;
    }
  }
  return (j['isWarmup'] as bool? ?? false) ? SetType.warmup : SetType.normal;
}

/// Stammdaten einer Uebung in der Bibliothek. Primaere Muskelgruppe ist
/// Pflicht, sekundaere sind optional.
class ExerciseDefinition {
  final String name;
  final MuscleGroup primary;
  final List<MuscleGroup> secondary;
  final Equipment equipment;
  final ExerciseKind kind;
  final bool isCustom;

  const ExerciseDefinition({
    required this.name,
    required this.primary,
    this.secondary = const [],
    this.equipment = Equipment.other,
    this.kind = ExerciseKind.weightReps,
    this.isCustom = false,
  });

  ExerciseDefinition copyWith({
    String? name,
    MuscleGroup? primary,
    List<MuscleGroup>? secondary,
    Equipment? equipment,
    ExerciseKind? kind,
    bool? isCustom,
  }) =>
      ExerciseDefinition(
        name: name ?? this.name,
        primary: primary ?? this.primary,
        secondary: secondary ?? this.secondary,
        equipment: equipment ?? this.equipment,
        kind: kind ?? this.kind,
        isCustom: isCustom ?? this.isCustom,
      );

  Map<String, dynamic> toJson() => {
        'name': name,
        'primary': primary.name,
        'secondary': secondary.map((m) => m.name).toList(),
        'equipment': equipment.name,
        'kind': kind.name,
        'isCustom': isCustom,
      };

  factory ExerciseDefinition.fromJson(Map<String, dynamic> j) =>
      ExerciseDefinition(
        name: j['name'] as String,
        primary: _muscleOrNull(j['primary']) ?? MuscleGroup.fullBody,
        secondary: [
          for (final s in (j['secondary'] as List? ?? const []))
            if (_muscleOrNull(s) != null) _muscleOrNull(s)!,
        ],
        equipment: Equipment.values.firstWhere(
            (e) => e.name == j['equipment'],
            orElse: () => Equipment.other),
        kind: ExerciseKind.values.firstWhere((k) => k.name == j['kind'],
            orElse: () => ExerciseKind.weightReps),
        isCustom: j['isCustom'] as bool? ?? true,
      );
}

// Eine Uebung als Teil eines Trainingstags (Plan-Eintrag). Wiederholungsbereich,
// Satzanzahl und Pause sind je Eintrag individuell.
class ExerciseTemplate {
  final String name;
  final MuscleGroup muscle; // primaere Muskelgruppe (Kopie aus der Bibliothek)
  final int repMin;
  final int repMax;
  final int targetSets;
  final int? restSeconds; // null = Standard der Uebung
  final String? note;

  const ExerciseTemplate({
    required this.name,
    required this.muscle,
    required this.repMin,
    required this.repMax,
    this.targetSets = 3,
    this.restSeconds,
    this.note,
  });

  ExerciseTemplate copyWith({
    String? name,
    MuscleGroup? muscle,
    int? repMin,
    int? repMax,
    int? targetSets,
    int? restSeconds,
    bool clearRest = false,
    String? note,
  }) =>
      ExerciseTemplate(
        name: name ?? this.name,
        muscle: muscle ?? this.muscle,
        repMin: repMin ?? this.repMin,
        repMax: repMax ?? this.repMax,
        targetSets: targetSets ?? this.targetSets,
        restSeconds: clearRest ? null : (restSeconds ?? this.restSeconds),
        note: note ?? this.note,
      );

  Map<String, dynamic> toJson() => {
        'name': name,
        'muscle': muscle.name,
        'repMin': repMin,
        'repMax': repMax,
        'targetSets': targetSets,
        if (restSeconds != null) 'restSeconds': restSeconds,
        if (note != null && note!.isNotEmpty) 'note': note,
      };

  factory ExerciseTemplate.fromJson(Map<String, dynamic> j) => ExerciseTemplate(
        name: j['name'] as String,
        muscle: _muscleOrNull(j['muscle']) ?? MuscleGroup.fullBody,
        repMin: j['repMin'] as int? ?? 8,
        repMax: j['repMax'] as int? ?? 12,
        targetSets: j['targetSets'] as int? ?? 3,
        restSeconds: j['restSeconds'] as int?,
        note: j['note'] as String?,
      );
}

// Ein einzelner Satz im laufenden Training — die Kern-Einheit des Trackings.
class SetEntry {
  double? weight; // kg
  int? reps;
  int? durationSeconds; // nur bei Zeit-Uebungen
  double? rpe; // 1..10
  int? restSeconds; // eigene Pause NACH diesem Satz (null = Uebungs-Standard)
  String? tempo; // z.B. "3-1-1"
  String? note;
  SetType type;
  bool done;
  // Referenzwerte der letzten Einheit (nur Anzeige, "Vorher"-Spalte).
  double? prevWeight;
  int? prevReps;

  SetEntry({
    this.weight,
    this.reps,
    this.durationSeconds,
    this.rpe,
    this.restSeconds,
    this.tempo,
    this.note,
    this.type = SetType.normal,
    bool isWarmup = false,
    this.done = false,
    this.prevWeight,
    this.prevReps,
  }) {
    if (isWarmup) type = SetType.warmup;
  }

  bool get isWarmup => type == SetType.warmup;
  set isWarmup(bool v) => type = v ? SetType.warmup : SetType.normal;

  // Tonnage dieses Satzes (zaehlt nur bei Arbeitssaetzen).
  double get volume {
    if (isWarmup || weight == null || reps == null) return 0;
    return weight! * reps!;
  }

  Map<String, dynamic> toJson() => {
        'weight': weight,
        'reps': reps,
        'durationSeconds': durationSeconds,
        'rpe': rpe,
        'restSeconds': restSeconds,
        'tempo': tempo,
        'note': note,
        'setType': type.name,
        'done': done,
        'prevWeight': prevWeight,
        'prevReps': prevReps,
      };

  factory SetEntry.fromJson(Map<String, dynamic> j) => SetEntry(
        weight: (j['weight'] as num?)?.toDouble(),
        reps: j['reps'] as int?,
        durationSeconds: j['durationSeconds'] as int?,
        rpe: (j['rpe'] as num?)?.toDouble(),
        restSeconds: j['restSeconds'] as int?,
        tempo: j['tempo'] as String?,
        note: j['note'] as String?,
        type: _setTypeFromJson(j),
        done: j['done'] as bool? ?? false,
        prevWeight: (j['prevWeight'] as num?)?.toDouble(),
        prevReps: j['prevReps'] as int?,
      );
}

// Eine Uebung innerhalb einer laufenden Session, inkl. der geloggten Saetze.
class ExerciseInstance {
  ExerciseTemplate template; // veraenderbar: Pause/Ziel aendern, tauschen
  final List<SetEntry> sets;
  String? note;

  ExerciseInstance({required this.template, List<SetEntry>? sets, this.note})
      : sets = sets ?? <SetEntry>[];

  String get name => template.name;

  Map<String, dynamic> toJson() => {
        'template': template.toJson(),
        'sets': sets.map((s) => s.toJson()).toList(),
        'note': note,
      };

  factory ExerciseInstance.fromJson(Map<String, dynamic> j) => ExerciseInstance(
        template:
            ExerciseTemplate.fromJson(j['template'] as Map<String, dynamic>),
        sets: (j['sets'] as List? ?? [])
            .map((s) => SetEntry.fromJson(s as Map<String, dynamic>))
            .toList(),
        note: j['note'] as String?,
      );
}

/// Ein laufendes Training. Wird bei jeder Aenderung gespeichert, damit es
/// App-Neustarts, Tab-Wechsel und Abstuerze uebersteht.
class ActiveWorkout {
  String name;
  final DateTime startedAt;
  final String? programName; // Plan, aus dem das Training gestartet wurde
  final List<ExerciseInstance> exercises;
  String? note;
  // Laufende Pause (persistiert, damit sie Reloads/Neustarts uebersteht).
  DateTime? restEndsAt;
  int restTotalSeconds;
  String? restLabel;

  ActiveWorkout({
    required this.name,
    required this.startedAt,
    this.programName,
    List<ExerciseInstance>? exercises,
    this.note,
    this.restEndsAt,
    this.restTotalSeconds = 0,
    this.restLabel,
  }) : exercises = exercises ?? <ExerciseInstance>[];

  int get doneSets =>
      exercises.fold(0, (n, e) => n + e.sets.where((s) => s.done).length);
  int get totalSets => exercises.fold(0, (n, e) => n + e.sets.length);

  Map<String, dynamic> toJson() => {
        'name': name,
        'startedAt': startedAt.toIso8601String(),
        'programName': programName,
        'note': note,
        'restEndsAt': restEndsAt?.toIso8601String(),
        'restTotalSeconds': restTotalSeconds,
        'restLabel': restLabel,
        'exercises': exercises.map((e) => e.toJson()).toList(),
      };

  factory ActiveWorkout.fromJson(Map<String, dynamic> j) => ActiveWorkout(
        name: j['name'] as String? ?? 'Training',
        startedAt: DateTime.parse(j['startedAt'] as String),
        programName: j['programName'] as String?,
        note: j['note'] as String?,
        restEndsAt: DateTime.tryParse(j['restEndsAt'] as String? ?? ''),
        restTotalSeconds: j['restTotalSeconds'] as int? ?? 0,
        restLabel: j['restLabel'] as String?,
        exercises: (j['exercises'] as List? ?? [])
            .map((e) => ExerciseInstance.fromJson(e as Map<String, dynamic>))
            .toList(),
      );
}

// Ein Trainingstag als Vorlage (z.B. "Upper A").
class SessionTemplate {
  final String name;
  final List<ExerciseTemplate> exercises;

  const SessionTemplate({required this.name, required this.exercises});

  Map<String, dynamic> toJson() => {
        'name': name,
        'exercises': exercises.map((e) => e.toJson()).toList(),
      };

  factory SessionTemplate.fromJson(Map<String, dynamic> j) => SessionTemplate(
        name: j['name'] as String,
        exercises: (j['exercises'] as List)
            .map((e) => ExerciseTemplate.fromJson(e as Map<String, dynamic>))
            .toList(),
      );
}

// Ein vollstaendiges Programm (Split / Trainingsblock).
class Program {
  final String name;
  final List<SessionTemplate> sessions;
  final bool isCustom; // true = vom Nutzer erstellt (editier-/loeschbar)

  const Program({
    required this.name,
    required this.sessions,
    this.isCustom = false,
  });

  Map<String, dynamic> toJson() => {
        'name': name,
        'isCustom': isCustom,
        'sessions': sessions.map((s) => s.toJson()).toList(),
      };

  factory Program.fromJson(Map<String, dynamic> j) => Program(
        name: j['name'] as String,
        isCustom: j['isCustom'] as bool? ?? true,
        sessions: (j['sessions'] as List)
            .map((s) => SessionTemplate.fromJson(s as Map<String, dynamic>))
            .toList(),
      );
}

// Ein abgeschlossener Satz fuer die Historie (Basis fuer Progression & PR).
class CompletedSet {
  final String exerciseName;
  final double weight;
  final int reps;
  final int? durationSeconds;
  final double? rpe;
  final int? restSeconds;
  final String? tempo;
  final String? note;
  final MuscleGroup? muscle;
  final DateTime date;
  final SetType type;

  CompletedSet({
    required this.exerciseName,
    required this.weight,
    required this.reps,
    required this.date,
    this.durationSeconds,
    this.rpe,
    this.restSeconds,
    this.tempo,
    this.note,
    this.muscle,
    SetType type = SetType.normal,
    bool isWarmup = false,
  }) : type = isWarmup ? SetType.warmup : type;

  bool get isWarmup => type == SetType.warmup;

  double get volume => isWarmup ? 0 : weight * reps;

  // Geschaetztes 1RM (Epley-Formel) — fuer PR-Vergleich.
  double get estimated1RM => reps <= 0 ? 0 : weight * (1 + reps / 30.0);

  CompletedSet renamed(String newName, {MuscleGroup? muscle}) => CompletedSet(
        exerciseName: newName,
        weight: weight,
        reps: reps,
        date: date,
        durationSeconds: durationSeconds,
        rpe: rpe,
        restSeconds: restSeconds,
        tempo: tempo,
        note: note,
        muscle: muscle ?? this.muscle,
        type: type,
      );

  // Kompakt: leere Felder werden weggelassen (localStorage-Quota im Web).
  Map<String, dynamic> toJson() => {
        'exerciseName': exerciseName,
        'weight': weight,
        'reps': reps,
        if (durationSeconds != null) 'durationSeconds': durationSeconds,
        if (rpe != null) 'rpe': rpe,
        if (restSeconds != null) 'restSeconds': restSeconds,
        if (tempo != null && tempo!.isNotEmpty) 'tempo': tempo,
        if (note != null && note!.isNotEmpty) 'note': note,
        if (muscle != null) 'muscle': muscle!.name,
        'date': date.toIso8601String(),
        if (isWarmup) 'isWarmup': true,
        if (type != SetType.normal) 'setType': type.name,
      };

  factory CompletedSet.fromJson(Map<String, dynamic> j) => CompletedSet(
        exerciseName: j['exerciseName'] as String,
        weight: (j['weight'] as num).toDouble(),
        reps: j['reps'] as int,
        durationSeconds: j['durationSeconds'] as int?,
        rpe: (j['rpe'] as num?)?.toDouble(),
        restSeconds: j['restSeconds'] as int?,
        tempo: j['tempo'] as String?,
        note: j['note'] as String?,
        muscle: _muscleOrNull(j['muscle']),
        date: DateTime.parse(j['date'] as String),
        type: _setTypeFromJson(j),
      );
}

// Ein abgeschlossenes Workout fuer die Historie.
class WorkoutLog {
  final String sessionName;
  final DateTime date;
  final List<CompletedSet> sets;
  final int xpEarned;
  final int? durationMinutes;
  final String? note;

  WorkoutLog({
    required this.sessionName,
    required this.date,
    required this.sets,
    required this.xpEarned,
    this.durationMinutes,
    this.note,
  });

  double get totalVolume => sets.fold(0.0, (sum, s) => sum + s.volume);

  WorkoutLog copyWith({
    List<CompletedSet>? sets,
    int? xpEarned,
  }) =>
      WorkoutLog(
        sessionName: sessionName,
        date: date,
        sets: sets ?? this.sets,
        xpEarned: xpEarned ?? this.xpEarned,
        durationMinutes: durationMinutes,
        note: note,
      );

  Map<String, dynamic> toJson() => {
        'sessionName': sessionName,
        'date': date.toIso8601String(),
        'xpEarned': xpEarned,
        'durationMinutes': durationMinutes,
        if (note != null && note!.isNotEmpty) 'note': note,
        'sets': sets.map((s) => s.toJson()).toList(),
      };

  factory WorkoutLog.fromJson(Map<String, dynamic> j) => WorkoutLog(
        sessionName: j['sessionName'] as String,
        date: DateTime.parse(j['date'] as String),
        xpEarned: j['xpEarned'] as int? ?? 0,
        durationMinutes: j['durationMinutes'] as int?,
        note: j['note'] as String?,
        sets: (j['sets'] as List)
            .map((e) => CompletedSet.fromJson(e as Map<String, dynamic>))
            .toList(),
      );
}
