import '../models/models.dart';

typedef _M = MuscleGroup;
typedef _E = Equipment;

ExerciseDefinition _x(
  String name,
  MuscleGroup primary,
  List<MuscleGroup> secondary,
  Equipment equipment, [
  ExerciseKind kind = ExerciseKind.weightReps,
]) =>
    ExerciseDefinition(
      name: name,
      primary: primary,
      secondary: secondary,
      equipment: equipment,
      kind: kind,
    );

const _reps = ExerciseKind.repsOnly;
const _time = ExerciseKind.duration;

/// Eingebaute Uebungsbibliothek: alle Uebungen aus der Hevy-Historie (exakt
/// gleiche Namen, damit Historie/Progression greifen) plus typische Uebungen,
/// die man jederzeit hinzufuegen kann.
class ExerciseCatalog {
  static final List<ExerciseDefinition> builtIn = [
    // ---------------- Brust ----------------
    _x('Bankdrücken (Kurzhantel)', _M.chest, [_M.triceps, _M.shoulders], _E.dumbbell),
    _x('Bankdrücken (Langhantel)', _M.chest, [_M.triceps, _M.shoulders], _E.barbell),
    _x('Bankdrücken (Smith Machine)', _M.chest, [_M.triceps, _M.shoulders], _E.smith),
    _x('Brust Dip (Gewichtet)', _M.chest, [_M.triceps, _M.shoulders], _E.bodyweight, _reps),
    _x('Brustpresse (Maschine)', _M.chest, [_M.triceps, _M.shoulders], _E.machine),
    _x('Butterfly', _M.chest, [_M.shoulders], _E.machine),
    _x('Cable Crossovers', _M.chest, [_M.shoulders], _E.cable),
    _x('Einarmige Cable Crossover', _M.chest, [_M.shoulders], _E.cable),
    _x('Flache Brustpresse', _M.chest, [_M.triceps, _M.shoulders], _E.machine),
    _x('Fliegende (Kurzhantel)', _M.chest, [_M.shoulders], _E.dumbbell),
    _x('Fliegende (Maschine)', _M.chest, [_M.shoulders], _E.machine),
    _x('Fliegende auf der Schrägbank (Kurzhantel)', _M.chest, [_M.shoulders], _E.dumbbell),
    _x('Negativer Liegestütz', _M.chest, [_M.triceps, _M.shoulders], _E.bodyweight, _reps),
    _x('Schrägbankdrücken (Kurzhantel)', _M.chest, [_M.shoulders, _M.triceps], _E.dumbbell),
    _x('Schrägbankdrücken (Langhantel)', _M.chest, [_M.shoulders, _M.triceps], _E.barbell),
    _x('Schrägbankdrücken (Multipresse)', _M.chest, [_M.shoulders, _M.triceps], _E.smith),
    _x('Schrägbankdrücken (Smith Machine)', _M.chest, [_M.shoulders, _M.triceps], _E.smith),
    _x('Schräge Brustpresse (Maschine)', _M.chest, [_M.shoulders, _M.triceps], _E.machine),
    _x('Tiefe Cable Crossovers', _M.chest, [_M.shoulders], _E.cable),
    // typisch
    _x('Liegestütz', _M.chest, [_M.triceps, _M.shoulders], _E.bodyweight, _reps),
    _x('Negativbankdrücken (Langhantel)', _M.chest, [_M.triceps], _E.barbell),
    _x('Schrägbank-Fliegende (Kabel)', _M.chest, [_M.shoulders], _E.cable),
    _x('Dips (Brust)', _M.chest, [_M.triceps, _M.shoulders], _E.bodyweight, _reps),

    // ---------------- Rücken ----------------
    _x('Chin Up', _M.back, [_M.biceps], _E.bodyweight, _reps),
    _x('Gerader Lat-Pulldown (Kabel)', _M.back, [_M.rearDelts], _E.cable),
    _x('Gerader Lat-Pulldown am Seil', _M.back, [_M.rearDelts], _E.cable),
    _x('Pulldown mit gestreckten Armen (Kabelzug)', _M.back, [_M.rearDelts], _E.cable),
    _x('Iso-Lateral Low Row', _M.back, [_M.biceps, _M.rearDelts], _E.machine),
    _x('Iso-Laterales Rudern', _M.back, [_M.biceps, _M.rearDelts], _E.machine),
    _x('Iso-laterales Rudern', _M.back, [_M.biceps, _M.rearDelts], _E.machine),
    _x('Iso-Laterales Rudern tief (Maschine)', _M.back, [_M.biceps, _M.rearDelts], _E.machine),
    _x('Iso-Laterales Rudern von oben', _M.back, [_M.biceps], _E.machine),
    _x('Iso-Laterales Rudern von oben (Maschine)', _M.back, [_M.biceps], _E.machine),
    _x('Klimmzug', _M.back, [_M.biceps, _M.forearms], _E.bodyweight, _reps),
    _x('Klimmzug (Gewichtet)', _M.back, [_M.biceps, _M.forearms], _E.bodyweight, _reps),
    _x('Klimmzüge (Unterstützt)', _M.back, [_M.biceps], _E.machine),
    _x('Kurzhantel Rudern', _M.back, [_M.biceps, _M.rearDelts], _E.dumbbell),
    _x('Latziehen umgekehrter Griff (Kabel)', _M.back, [_M.biceps], _E.cable),
    _x('Latzug (Kabel)', _M.back, [_M.biceps], _E.cable),
    _x('Latzug (Kabelzug)', _M.back, [_M.biceps], _E.cable),
    _x('Latzug (Maschine)', _M.back, [_M.biceps], _E.machine),
    _x('Latzug - Enger Griff (Kabel)', _M.back, [_M.biceps], _E.cable),
    _x('Pullover (Machine)', _M.back, [_M.chest], _E.machine),
    _x('Rudern am Kabel sitzend', _M.back, [_M.biceps, _M.rearDelts], _E.cable),
    _x('Rudern sitzend (Maschine)', _M.back, [_M.biceps, _M.rearDelts], _E.machine),
    _x('Seal Row (Langhantel)', _M.back, [_M.rearDelts, _M.biceps], _E.barbell),
    _x('Sitzendes Rudern - Weiter Griff', _M.back, [_M.rearDelts, _M.traps], _E.cable),
    _x('T-Bar Rudern', _M.back, [_M.biceps, _M.rearDelts], _E.barbell),
    _x('Vorgebeugtes Rudern (Kurzhantel)', _M.back, [_M.biceps, _M.rearDelts, _M.lowerBack], _E.dumbbell),
    _x('Vorgebeugtes Rudern (Langhantel)', _M.back, [_M.biceps, _M.rearDelts, _M.lowerBack], _E.barbell),
    _x('Überzüge', _M.back, [_M.chest, _M.triceps], _E.dumbbell),
    // typisch
    _x('Einarmiges Rudern (Kurzhantel)', _M.back, [_M.biceps, _M.rearDelts], _E.dumbbell),
    _x('Einarmiger Latzug (Kabel)', _M.back, [_M.biceps], _E.cable),
    _x('Brustgestütztes Rudern (Maschine)', _M.back, [_M.biceps, _M.rearDelts], _E.machine),
    _x('Pendlay Row (Langhantel)', _M.back, [_M.biceps, _M.rearDelts, _M.lowerBack], _E.barbell),
    _x('Meadows Row', _M.back, [_M.biceps, _M.rearDelts], _E.barbell),
    _x('Rack Pull (Langhantel)', _M.back, [_M.traps, _M.lowerBack, _M.glutes], _E.barbell),

    // ---------------- Unterer Rücken ----------------
    _x('Hyperextension', _M.lowerBack, [_M.glutes, _M.hamstrings], _E.bodyweight, _reps),
    _x('Rückenstrecken (Maschine)', _M.lowerBack, [_M.glutes], _E.machine),
    _x('Superman', _M.lowerBack, [_M.glutes], _E.bodyweight, _reps),
    _x('Good Morning (Langhantel)', _M.lowerBack, [_M.hamstrings, _M.glutes], _E.barbell),

    // ---------------- Schulter ----------------
    _x('Arnold Press (Kurzhantel)', _M.shoulders, [_M.triceps], _E.dumbbell),
    _x('Chest Supported Y Raise (Dumbbell)', _M.shoulders, [_M.traps, _M.rearDelts], _E.dumbbell),
    _x('Einarmiges Seitheben (Kabelzug)', _M.shoulders, [], _E.cable),
    _x('Frontheben (Kurzhantel)', _M.shoulders, [_M.chest], _E.dumbbell),
    _x('Schulterdrücken (Maschine mit Hantelscheiben)', _M.shoulders, [_M.triceps], _E.machine),
    _x('Schulterdrücken (Maschinenplatten)', _M.shoulders, [_M.triceps], _E.machine),
    _x('Schulterdrücken sitzend (Kurzhantel)', _M.shoulders, [_M.triceps], _E.dumbbell),
    _x('Schulterpresse sitzend (Maschine)', _M.shoulders, [_M.triceps], _E.machine),
    _x('Seitheben (Kabel)', _M.shoulders, [], _E.cable),
    _x('Seitheben (Kabelzug)', _M.shoulders, [], _E.cable),
    _x('Seitheben (Kurzhantel)', _M.shoulders, [], _E.dumbbell),
    _x('Seitheben (Maschine)', _M.shoulders, [], _E.machine),
    _x('Single Arm Lateral Raise (Cable)', _M.shoulders, [], _E.cable),
    // typisch
    _x('Schulterdrücken stehend (Langhantel)', _M.shoulders, [_M.triceps, _M.core], _E.barbell),
    _x('Schulterdrücken (Smith Machine)', _M.shoulders, [_M.triceps], _E.smith),
    _x('Aufrechtes Rudern (Kabel)', _M.shoulders, [_M.traps], _E.cable),

    // ---------------- Hintere Schulter ----------------
    _x('Face Pull', _M.rearDelts, [_M.traps], _E.cable),
    _x('Einarmig Fliegende Reverse (Kabel)', _M.rearDelts, [_M.traps], _E.cable),
    _x('Einarmige Reverse Fliegende (Kabelzug)', _M.rearDelts, [_M.traps], _E.cable),
    _x('Kabel Hintere Schulter', _M.rearDelts, [], _E.cable),
    _x('Reverse Fliegende (Kabel)', _M.rearDelts, [_M.traps], _E.cable),
    _x('Reverse Fliegende (Maschine)', _M.rearDelts, [_M.traps], _E.machine),
    _x('Vorgebeugte Reverse Fliegende', _M.rearDelts, [_M.traps], _E.dumbbell),

    // ---------------- Nacken / Trapez ----------------
    _x('Schulterheben (Kurzhantel)', _M.traps, [_M.forearms], _E.dumbbell),
    _x('Schulterheben (Langhantel)', _M.traps, [_M.forearms], _E.barbell),
    _x('Schulterheben (Maschine)', _M.traps, [], _E.machine),

    // ---------------- Bizeps ----------------
    _x('Bizepscurl (EZ-Hantel)', _M.biceps, [_M.forearms], _E.barbell),
    _x('Bizepscurl (Kabel)', _M.biceps, [_M.forearms], _E.cable),
    _x('Bizepscurl (Kurzhantel)', _M.biceps, [_M.forearms], _E.dumbbell),
    _x('Bizepscurl im Obergriff (Kabelzug)', _M.biceps, [_M.forearms], _E.cable),
    _x('Curl hinter dem Rücken (Kabelzug)', _M.biceps, [], _E.cable),
    _x('Hammer Curl (Kabel)', _M.biceps, [_M.forearms], _E.cable),
    _x('Hammer Curl (Kurzhantel)', _M.biceps, [_M.forearms], _E.dumbbell),
    _x('Incline Curl sitzend (Kurzhantel)', _M.biceps, [], _E.dumbbell),
    _x('Konzentrationscurl', _M.biceps, [], _E.dumbbell),
    _x('Preacher Curl (Kurzhantel)', _M.biceps, [], _E.dumbbell),
    _x('Preacher Curl (Maschine)', _M.biceps, [], _E.machine),
    _x('Sam sulek curls', _M.biceps, [_M.forearms], _E.dumbbell),
    // typisch
    _x('Bizepscurl (Langhantel)', _M.biceps, [_M.forearms], _E.barbell),
    _x('Preacher Curl (EZ-Hantel)', _M.biceps, [], _E.barbell),
    _x('Spider Curl (Kurzhantel)', _M.biceps, [], _E.dumbbell),
    _x('Bayesian Curl (Kabel)', _M.biceps, [], _E.cable),

    // ---------------- Trizeps ----------------
    _x('Bankdrücken - Enger Griff (Langhantel)', _M.triceps, [_M.chest, _M.shoulders], _E.barbell),
    _x('Diamant-Liegestütz', _M.triceps, [_M.chest], _E.bodyweight, _reps),
    _x('Dip Maschine im sitzen', _M.triceps, [_M.chest], _E.machine),
    _x('Einarmiges Trizepsdrücken (Kurzhantel)', _M.triceps, [], _E.dumbbell),
    _x('JM Press (Barbell)', _M.triceps, [_M.chest], _E.barbell),
    _x('Single Arm Triceps Pushdown (Cable)', _M.triceps, [], _E.cable),
    _x('Stirndrücken (Kurzhantel)', _M.triceps, [], _E.dumbbell),
    _x('Trizeps Dip', _M.triceps, [_M.chest, _M.shoulders], _E.bodyweight, _reps),
    _x('Trizeps Dips (Gewichtet)', _M.triceps, [_M.chest, _M.shoulders], _E.bodyweight, _reps),
    _x('Trizeps Dips (Unterstützt)', _M.triceps, [_M.chest], _E.machine),
    _x('Trizeps Kabel', _M.triceps, [], _E.cable),
    _x('Trizeps Kickback', _M.triceps, [], _E.dumbbell),
    _x('Trizeps Überkopf', _M.triceps, [], _E.cable),
    _x('Trizeps-Dips', _M.triceps, [_M.chest, _M.shoulders], _E.bodyweight, _reps),
    _x('Trizeps-Dips (Gewichtet)', _M.triceps, [_M.chest, _M.shoulders], _E.bodyweight, _reps),
    _x('Trizeps-Pushdown (Kabelzug)', _M.triceps, [], _E.cable),
    _x('Trizepsdrücken', _M.triceps, [], _E.cable),
    _x('Trizepsdrücken (Kabelzug)', _M.triceps, [], _E.cable),
    _x('Trizepsdrücken mit dem Seil', _M.triceps, [], _E.cable),
    _x('Überkopf-Trizepsstrecken (Kabelzug)', _M.triceps, [], _E.cable),
    // typisch
    _x('French Press (EZ-Hantel)', _M.triceps, [], _E.barbell),
    _x('Skull Crusher (Langhantel)', _M.triceps, [], _E.barbell),
    _x('Überkopf-Trizepsstrecken (Kurzhantel)', _M.triceps, [], _E.dumbbell),
    _x('Trizepsdrücken (Maschine)', _M.triceps, [], _E.machine),

    // ---------------- Unterarme ----------------
    _x('Handgelenkcurl (Kurzhantel)', _M.forearms, [], _E.dumbbell),
    _x('Reverse Handgelenkcurl (Kurzhantel)', _M.forearms, [], _E.dumbbell),
    _x('Reverse Curl (EZ-Hantel)', _M.forearms, [_M.biceps], _E.barbell),
    _x('Farmer\'s Walk', _M.forearms, [_M.traps, _M.core], _E.dumbbell, _time),

    // ---------------- Quadrizeps ----------------
    _x('Beinpresse', _M.quads, [_M.glutes, _M.adductors], _E.machine),
    _x('Beinpresse sitzend', _M.quads, [_M.glutes, _M.adductors], _E.machine),
    _x('Beinstrecken', _M.quads, [], _E.machine),
    _x('Beinstrecken (Maschine)', _M.quads, [], _E.machine),
    _x('Bulgarischer Squat', _M.quads, [_M.glutes, _M.adductors], _E.dumbbell),
    _x('Hackenschmidt Squat (Maschine)', _M.quads, [_M.glutes], _E.machine),
    _x('Squat (Maschine)', _M.quads, [_M.glutes], _E.machine),
    _x('V-Squst', _M.quads, [_M.glutes], _E.machine),
    // typisch
    _x('Kniebeuge (Langhantel)', _M.quads, [_M.glutes, _M.adductors, _M.lowerBack], _E.barbell),
    _x('Frontkniebeuge (Langhantel)', _M.quads, [_M.glutes, _M.core], _E.barbell),
    _x('Kniebeuge (Smith Machine)', _M.quads, [_M.glutes], _E.smith),
    _x('Goblet Squat (Kurzhantel)', _M.quads, [_M.glutes, _M.core], _E.dumbbell),
    _x('Pendulum Squat (Maschine)', _M.quads, [_M.glutes], _E.machine),
    _x('Belt Squat (Maschine)', _M.quads, [_M.glutes], _E.machine),
    _x('Ausfallschritte (Kurzhantel)', _M.quads, [_M.glutes, _M.adductors], _E.dumbbell),
    _x('Ausfallschritte gehend (Kurzhantel)', _M.quads, [_M.glutes, _M.adductors], _E.dumbbell),
    _x('Step-Up (Kurzhantel)', _M.quads, [_M.glutes], _E.dumbbell),
    _x('Sissy Squat', _M.quads, [], _E.bodyweight, _reps),

    // ---------------- Beinbeuger ----------------
    _x('Beinbeugen sitzend', _M.hamstrings, [], _E.machine),
    _x('Beinbeugen sitzend (Maschine)', _M.hamstrings, [], _E.machine),
    _x('Liegendes Beinbeugen (Maschine)', _M.hamstrings, [], _E.machine),
    _x('Kreuzheben mit gestreckten Beinen', _M.hamstrings, [_M.glutes, _M.lowerBack], _E.barbell),
    _x('Rumänisches Kreuzheben (Langhantel)', _M.hamstrings, [_M.glutes, _M.lowerBack], _E.barbell),
    _x('Kreuzheben (Langhantel)', _M.hamstrings, [_M.glutes, _M.lowerBack, _M.traps, _M.forearms], _E.barbell),
    // typisch
    _x('Rumänisches Kreuzheben (Kurzhantel)', _M.hamstrings, [_M.glutes, _M.lowerBack], _E.dumbbell),
    _x('Beinbeugen stehend (Maschine)', _M.hamstrings, [], _E.machine),
    _x('Nordic Hamstring Curl', _M.hamstrings, [], _E.bodyweight, _reps),
    _x('Sumo Kreuzheben (Langhantel)', _M.glutes, [_M.hamstrings, _M.adductors, _M.lowerBack], _E.barbell),
    _x('Trap Bar Kreuzheben', _M.quads, [_M.glutes, _M.hamstrings, _M.traps], _E.barbell),

    // ---------------- Gesaess / Hueftmuskeln ----------------
    _x('Hip Thrust (Maschine)', _M.glutes, [_M.hamstrings], _E.machine),
    _x('Hüftabduktion', _M.abductors, [_M.glutes], _E.machine),
    _x('Hüftadduktion', _M.adductors, [], _E.machine),
    // typisch
    _x('Hip Thrust (Langhantel)', _M.glutes, [_M.hamstrings], _E.barbell),
    _x('Glute Kickback (Kabel)', _M.glutes, [_M.hamstrings], _E.cable),
    _x('Kettlebell Swing', _M.glutes, [_M.hamstrings, _M.lowerBack, _M.core], _E.kettlebell),

    // ---------------- Waden ----------------
    _x('Wadenheben', _M.calves, [], _E.machine),
    _x('Wadenheben sitzend', _M.calves, [], _E.machine),
    _x('Wadenheben stehend (Kurzhantel)', _M.calves, [], _E.dumbbell),
    _x('Wadenheben stehend (Maschine)', _M.calves, [], _E.machine),
    _x('Wadenpressen (Maschine)', _M.calves, [], _E.machine),

    // ---------------- Bauch / Core ----------------
    _x('Bicycle Crunch', _M.core, [], _E.bodyweight, _reps),
    _x('Crunch', _M.core, [], _E.bodyweight, _reps),
    _x('Ellenbogen zum Knie', _M.core, [], _E.bodyweight, _reps),
    _x('Reverse Crunch', _M.core, [], _E.bodyweight, _reps),
    _x('Rumpfbeugen mit dem Kabel', _M.core, [], _E.cable),
    _x('Russian Twist (Körpergewicht)', _M.core, [], _E.bodyweight, _reps),
    _x('Seitlicher Plank', _M.core, [], _E.bodyweight, _time),
    _x('Side Bend (Kurzhantel)', _M.core, [], _E.dumbbell),
    // typisch
    _x('Plank', _M.core, [], _E.bodyweight, _time),
    _x('Hängendes Beinheben', _M.core, [_M.forearms], _E.bodyweight, _reps),
    _x('Beinheben liegend', _M.core, [], _E.bodyweight, _reps),
    _x('Kabel-Crunch', _M.core, [], _E.cable),
    _x('Crunch (Maschine)', _M.core, [], _E.machine),
    _x('Ab Wheel Rollout', _M.core, [_M.lowerBack], _E.other, _reps),
    _x('Pallof Press (Kabel)', _M.core, [], _E.cable),
    _x('Dead Bug', _M.core, [], _E.bodyweight, _reps),

    // ---------------- Cardio / Ganzkoerper ----------------
    _x('Laufband', _M.cardio, [], _E.machine, _time),
    _x('Crosstrainer', _M.cardio, [], _E.machine, _time),
    _x('Fahrradergometer', _M.cardio, [], _E.machine, _time),
    _x('Rudergerät', _M.cardio, [_M.back], _E.machine, _time),
    _x('Treppensteiger', _M.cardio, [_M.glutes, _M.quads], _E.machine, _time),
    _x('Seilspringen', _M.cardio, [_M.calves], _E.other, _time),
    _x('Burpees', _M.fullBody, [_M.chest, _M.quads], _E.bodyweight, _reps),
  ];

  static final Map<String, ExerciseDefinition> byName = {
    for (final d in builtIn) d.name: d,
  };
}
