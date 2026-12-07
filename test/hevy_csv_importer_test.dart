import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:newprime/models/models.dart';
import 'package:newprime/services/hevy_csv_importer.dart';

// Sichert den extrahierten CSV-Parser (vorher untested in AppState).
void main() {
  test('parse: Sessions, Saetze, Muskel, Warmup, Dauer', () {
    const csv =
        'title,start_time,end_time,exercise_title,set_type,weight_kg,reps\n'
        'Upper A,"21 Aug 2024, 15:00","21 Aug 2024, 16:00",Bankdruecken,normal,100,5\n'
        'Upper A,"21 Aug 2024, 15:00","21 Aug 2024, 16:00",Seitheben,warmup,10,12\n';
    final sessions = HevyCsvImporter.parse(
      utf8.encode(csv),
      muscleByName: const {'Bankdruecken': MuscleGroup.chest},
    );
    expect(sessions, isNotNull);
    expect(sessions!.length, 1);
    final s = sessions.first;
    expect(s.title, 'Upper A');
    expect(s.start, DateTime(2024, 8, 21, 15, 0));
    expect(s.durationMinutes, 60);
    expect(s.sets.length, 2);
    expect(s.sets[0].exerciseName, 'Bankdruecken');
    expect(s.sets[0].muscle, MuscleGroup.chest);
    expect(s.sets[0].isWarmup, false);
    expect(s.sets[1].isWarmup, true);
    expect(s.sets[1].muscle, isNull); // Seitheben nicht in der Map
  });

  test('ungueltiges CSV -> null', () {
    expect(HevyCsvImporter.parse(utf8.encode('nur eine zeile')), isNull);
  });

  test('aktuelles Hevy-Format: "Dez.", "März", Satztypen, Zeit, Notizen', () {
    const csv =
        '"title","start_time","end_time","description","exercise_title","superset_id","exercise_notes","set_index","set_type","weight_kg","reps","distance_km","duration_seconds","rpe"\n'
        '"Upper A","3 Dez. 2026, 08:24","3 Dez. 2026, 09:18","","Schrägbankdrücken (Kurzhantel)",,"obere Brust, ""langsam""",0,"warmup",17.5,14,,,\n'
        '"Upper A","3 Dez. 2026, 08:24","3 Dez. 2026, 09:18","","Schrägbankdrücken (Kurzhantel)",,"",1,"normal",35,10,,,8.5\n'
        '"Upper A","3 Dez. 2026, 08:24","3 Dez. 2026, 09:18","","Schrägbankdrücken (Kurzhantel)",,"",2,"dropset",25,8,,,\n'
        '"Core","16 März 2023, 19:44","16 März 2023, 20:10","","Seitlicher Plank",,"",0,"normal",,,,61,\n'
        '"Core","16 März 2023, 19:44","16 März 2023, 20:10","","Chin Up",,"",0,"failure",,0,,,\n'
        '"Beine","1 Sept. 2025, 18:00","1 Sept. 2025, 19:00","","Beinpresse ",,"",0,"failure",100,12,,,\n';
    final sessions = HevyCsvImporter.parse(utf8.encode(csv))!;
    expect(sessions.length, 3);
    // chronologisch sortiert
    expect(sessions[0].start, DateTime(2023, 3, 16, 19, 44));
    expect(sessions[1].start, DateTime(2025, 9, 1, 18, 0));
    expect(sessions[2].start, DateTime(2026, 12, 3, 8, 24));
    expect(sessions[2].durationMinutes, 54);

    final core = sessions[0];
    expect(core.sets.length, 1, reason: 'Satz ohne Wdh und Zeit wird verworfen');
    expect(core.sets.single.durationSeconds, 61);

    final beine = sessions[1].sets.single;
    expect(beine.exerciseName, 'Beinpresse', reason: 'Name wird getrimmt');
    expect(beine.type, SetType.failure);

    final upper = sessions[2].sets;
    expect(upper[0].type, SetType.warmup);
    expect(upper[0].note, 'obere Brust, "langsam"');
    expect(upper[1].rpe, 8.5);
    expect(upper[1].note, isNull, reason: 'Notiz nur einmal pro Uebung');
    expect(upper[2].type, SetType.dropset);
  });

  test('Datumsformate', () {
    expect(HevyCsvImporter.parseHevyDate('3 Dez. 2026, 08:24'),
        DateTime(2026, 12, 3, 8, 24));
    expect(HevyCsvImporter.parseHevyDate('21 Aug 2024, 15:00'),
        DateTime(2024, 8, 21, 15, 0));
    expect(HevyCsvImporter.parseHevyDate('Dec 3, 2026, 8:24 PM'),
        DateTime(2026, 12, 3, 20, 24));
    expect(HevyCsvImporter.parseHevyDate('2026-12-03T08:24:00'),
        DateTime(2026, 12, 3, 8, 24));
    expect(HevyCsvImporter.parseHevyDate('kaputt'), isNull);
  });
}
