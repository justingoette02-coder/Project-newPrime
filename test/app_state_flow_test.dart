import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:newprime/data/exercise_catalog.dart';
import 'package:newprime/data/hevy_seed.dart';
import 'package:newprime/data/templates.dart';
import 'package:newprime/models/models.dart';
import 'package:newprime/services/app_state.dart';

Future<AppState> freshState([Map<String, Object> prefs = const {}]) async {
  SharedPreferences.setMockInitialValues(prefs);
  final s = AppState();
  await s.load();
  return s;
}

// Laufendes Training wird verzoegert gespeichert (Debounce).
Future<void> flushPersist() =>
    Future<void>.delayed(const Duration(milliseconds: 500));

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Seed & Bibliothek', () {
    test('Seed: alle Hevy-Uebungen in der Bibliothek, Namen getrimmt', () {
      final sessions = HevySeed.buildSessions();
      expect(sessions.length, 312);
      final names = {
        for (final s in sessions) ...s.sets.map((x) => x.exerciseName)
      };
      expect(names.length, 133);
      for (final n in names) {
        expect(n, n.trim());
        expect(ExerciseCatalog.byName.containsKey(n), isTrue,
            reason: '$n fehlt im Katalog');
      }
    });

    test('Erststart: Historie, aktueller Plan als eigener Plan, aktiv',
        () async {
      final s = await freshState();
      expect(s.logs.length, 312);
      expect(s.history, isNotEmpty);
      expect(s.xp, greaterThan(0));
      expect(s.activeProgram.name, Templates.currentPlanName);
      expect(s.activeProgram.isCustom, isTrue);
      // Alle Plan-Uebungen existieren in der Bibliothek.
      for (final p in s.allPrograms) {
        for (final d in p.sessions) {
          for (final e in d.exercises) {
            expect(s.definitionFor(e.name), isNotNull,
                reason: '${p.name}: ${e.name}');
          }
        }
      }
    });

    test('Eigene Uebung: Pflichtfelder, Umbenennen, Entfernen', () async {
      final s = await freshState();
      expect(
          s.addCustomExercise(const ExerciseDefinition(
              name: ' ', primary: MuscleGroup.chest)),
          isNotNull);
      expect(
          s.addCustomExercise(const ExerciseDefinition(
              name: 'Butterfly', primary: MuscleGroup.chest)),
          isNotNull,
          reason: 'Duplikat');
      expect(
          s.addCustomExercise(const ExerciseDefinition(
              name: 'Kabel Pullover',
              primary: MuscleGroup.back,
              secondary: [MuscleGroup.triceps])),
          isNull);
      expect(s.library.any((d) => d.name == 'Kabel Pullover'), isTrue);
      expect(s.definitionFor('Kabel Pullover')!.isCustom, isTrue);

      s.updateExercise(
          'Kabel Pullover',
          const ExerciseDefinition(
              name: 'Pullover (Kabel)', primary: MuscleGroup.back));
      expect(s.definitionFor('Kabel Pullover'), isNull);
      expect(s.definitionFor('Pullover (Kabel)'), isNotNull);

      s.removeExercise('Pullover (Kabel)');
      expect(s.library.any((d) => d.name == 'Pullover (Kabel)'), isFalse);

      // Eingebaute Uebung entfernen = ausblenden, Historie bleibt.
      final before = s.sessionCountFor('Butterfly');
      s.removeExercise('Butterfly');
      expect(s.library.any((d) => d.name == 'Butterfly'), isFalse);
      expect(s.hiddenLibrary.any((d) => d.name == 'Butterfly'), isTrue);
      expect(s.sessionCountFor('Butterfly'), before);
      s.restoreExercise('Butterfly');
      expect(s.library.any((d) => d.name == 'Butterfly'), isTrue);
    });

    test('Zusammenfuehren doppelter Uebungen uebertraegt die Historie',
        () async {
      final s = await freshState();
      final a = s.sessionCountFor('Latzug (Kabel)');
      final b = s.sessionCountFor('Latzug (Kabelzug)');
      expect(a, greaterThan(0));
      expect(b, greaterThan(0));
      final err = s.updateExercise('Latzug (Kabelzug)',
          s.definitionFor('Latzug (Kabelzug)')!.copyWith(name: 'Latzug (Kabel)'),
          merge: true);
      expect(err, isNull);
      expect(s.sessionCountFor('Latzug (Kabelzug)'), 0);
      expect(s.sessionCountFor('Latzug (Kabel)'),
          greaterThanOrEqualTo(a > b ? a : b));
      // Plan nutzt jetzt den zusammengefuehrten Namen.
      final names = [
        for (final d in s.activeProgram.sessions) ...d.exercises.map((e) => e.name)
      ];
      expect(names.contains('Latzug (Kabelzug)'), isFalse);
      expect(names.contains('Latzug (Kabel)'), isTrue);
    });
  });

  group('Laufendes Training', () {
    test('Start fuellt Werte + Vorher-Referenz, Aenderungen waehrend des '
        'Trainings, Abschluss schreibt Historie', () async {
      final s = await freshState();
      final day = s.activeProgram.sessions.first; // Upper A
      final logsBefore = s.logs.length;
      s.startSession(day);
      final w = s.activeWorkout!;
      expect(w.programName, Templates.currentPlanName);
      expect(w.exercises.length, day.exercises.length);
      final first = w.exercises.first;
      final working = first.sets.where((x) => !x.isWarmup).toList();
      expect(working.length, day.exercises.first.targetSets);
      expect(working.first.prevWeight, isNotNull);
      expect(working.first.weight, working.first.prevWeight);

      // Satz hinzufuegen / entfernen
      final n = first.sets.length;
      s.addSet(0);
      expect(first.sets.length, n + 1);
      s.addSet(0, type: SetType.warmup);
      expect(first.sets.first.isWarmup, isTrue);
      s.removeSet(0, first.sets.length - 1);
      expect(first.sets.length, n + 1);

      // Uebung hinzufuegen, tauschen, verschieben, entfernen
      s.addExercisesToActive(['Face Pull', 'Plank']);
      expect(w.exercises.last.name, 'Plank');
      s.replaceActiveExercise(w.exercises.length - 1, 'Hängendes Beinheben');
      expect(w.exercises.last.name, 'Hängendes Beinheben');
      s.moveActiveExercise(w.exercises.length - 1, 0);
      expect(w.exercises.first.name, 'Hängendes Beinheben');
      s.removeExerciseFromActive(0);
      expect(w.exercises.any((e) => e.name == 'Hängendes Beinheben'), isFalse);

      // Pausen: Uebung + einzelner Satz
      final ei = w.exercises.indexWhere((e) => e.name == first.name);
      s.setExerciseRest(ei, 150);
      expect(s.restFor(w.exercises[ei].template), 150);
      s.setSetRest(ei, 1, 45);
      final sets = w.exercises[ei].sets;
      expect(s.restAfterSet(w.exercises[ei], sets[1]), 45);
      final firstWork = sets.indexWhere((x) => !x.isWarmup);
      final otherWarm = sets.indexWhere((x) => x.isWarmup && x.restSeconds == null);
      expect(s.restAfterSet(w.exercises[ei], sets[firstWork]), 150);
      expect(s.restAfterSet(w.exercises[ei], sets[otherWarm]),
          AppState.warmupRestSeconds,
          reason: 'Nach Aufwaermsaetzen max. 60 s');

      // Abhaken startet die Pause mit dem Satz-Wert
      final lastWorkIdx =
          w.exercises[ei].sets.lastIndexWhere((x) => !x.isWarmup);
      s.updateSet(ei, lastWorkIdx, weight: 500, reps: 12);
      s.toggleSetDone(ei, 1);
      expect(s.isResting, isTrue);
      expect(s.restTotal, 45);
      s.adjustRest(15);
      expect(s.restTotal, 60);
      s.skipRest();
      expect(s.isResting, isFalse);
      s.toggleSetDone(ei, lastWorkIdx);

      final result = s.finishWorkout();
      expect(s.activeWorkout, isNull);
      expect(s.logs.length, logsBefore + 1);
      expect(s.logs.last.sets.length, 2);
      expect(result.prExercises, contains(first.name),
          reason: '500 kg x 12 ist ein PR');
      // Struktur weicht ab (Face Pull dazu) -> Plan-Update angeboten.
      expect(result.changedProgram, Templates.currentPlanName);
      s.applyWorkoutToPlan(result.changedProgram!, result.changedSession!,
          result.performedExercises);
      final updated = s.activeProgram.sessions
          .firstWhere((d) => d.name == result.changedSession);
      expect(updated.exercises.length, result.performedExercises.length);
      // Wdh-Bereich bleibt aus dem Plan erhalten.
      expect(updated.exercises.first.repMin, day.exercises.first.repMin);
    });

    test('Laufendes Training ueberlebt einen Neustart', () async {
      final s = await freshState();
      s.startEmptyWorkout();
      s.addExercisesToActive(['Butterfly']);
      s.updateSet(0, 0, weight: 42, reps: 9);
      s.toggleSetDone(0, 0);
      await flushPersist();

      final prefs = await SharedPreferences.getInstance();
      final saved = {
        for (final k in prefs.getKeys()) k: prefs.get(k) as Object,
      };
      final restarted = await freshState(saved);
      final w = restarted.activeWorkout;
      expect(w, isNotNull);
      expect(w!.name, 'Freies Training');
      expect(w.exercises.single.name, 'Butterfly');
      expect(w.exercises.single.sets.first.weight, 42);
      expect(w.exercises.single.sets.first.done, isTrue);
      expect(restarted.isResting, isTrue, reason: 'Pause laeuft weiter');

      restarted.discardWorkout();
      await flushPersist();
      final prefs2 = await SharedPreferences.getInstance();
      final again = await freshState({
        for (final k in prefs2.getKeys()) k: prefs2.get(k) as Object,
      });
      expect(again.activeWorkout, isNull);
    });
  });

  group('Migration & Import', () {
    test('Seed-Update behaelt in der App geloggte Trainings', () async {
      final appLog = WorkoutLog(
        sessionName: 'Upper A',
        date: DateTime(2026, 12, 6, 18, 0),
        xpEarned: 0,
        sets: [
          CompletedSet(
              exerciseName: 'Butterfly',
              weight: 80,
              reps: 10,
              date: DateTime(2026, 12, 6, 18, 0)),
        ],
      );
      final old = {
        'seedVersion': 1,
        'displayName': 'Justin',
        'selectedProgramName': 'Upper / Lower — Aktuell',
        'logs': [appLog.toJson()],
      };
      final s = await freshState({'newprime_state_v1': jsonEncode(old)});
      expect(s.logs.length, 313);
      expect(s.logs.last.date, DateTime(2026, 12, 6, 18, 0));
      expect(s.activeProgram.name, Templates.currentPlanName);
      expect(s.activeProgram.isCustom, isTrue);
    });

    test('CSV-Import verdoppelt nichts', () async {
      final s = await freshState();
      const csv =
          'title,start_time,end_time,exercise_title,set_type,weight_kg,reps\n'
          'Upper A,"3 Dez. 2026, 08:24","3 Dez. 2026, 09:18",Butterfly,normal,90,10\n'
          'Neu,"5 Dez. 2026, 10:00","5 Dez. 2026, 11:00",Butterfly,normal,90,10\n';
      final r = s.importHevyCsvBytes(utf8.encode(csv))!;
      expect(r.sessions, 2);
      expect(r.added, 1);
      expect(s.logs.length, 313);
    });

    test('Backup: Export -> Wiederherstellen', () async {
      final s = await freshState();
      s.addCustomExercise(const ExerciseDefinition(
          name: 'Meine Übung', primary: MuscleGroup.glutes));
      final json = s.exportBackupJson();
      final t = await freshState();
      t.clearAllHistory();
      expect(t.logs, isEmpty);
      final r = t.restoreBackupJson(json);
      expect(r, isNotNull);
      expect(t.logs.length, s.logs.length);
      expect(t.xp, s.xp);
      expect(t.definitionFor('Meine Übung')?.primary, MuscleGroup.glutes);
      expect(t.restoreBackupJson('kein json'), isNull);
    });
  });
}
