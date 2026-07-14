import 'package:flutter_test/flutter_test.dart';
import 'package:newprime/services/gamification.dart';

// Sichert die tagbasierte Streak + Gnadentag-Logik. Kern nach dem Fix:
// lange Pausen brechen den Lauf; Schilde entstehen NUR aus aktiver Konsistenz,
// nie aus der Pause selbst (sonst wuerde sich eine lange Pause selbst
// ueberbruecken -> Bug: 269-Tage-Streak trotz 127-Tage-Pause).
void main() {
  DateTime d(int day) => DateTime(2024, 1, day);

  group('StreakPolicy.replay', () {
    test('leer -> 0 Tage, 0 Schilde', () {
      final c = StreakPolicy.replay([]);
      expect(c.streakDays, 0);
      expect(c.streakStart, isNull);
      expect(c.shields, 0);
    });

    test('ein Tag -> 1', () {
      final c = StreakPolicy.replay([d(1)]);
      expect(c.streakDays, 1);
      expect(c.streakStart, d(1));
    });

    test('aufeinanderfolgende Tage zaehlen als Tage', () {
      final c = StreakPolicy.replay([d(1), d(2), d(3)]);
      expect(c.streakDays, 3);
      expect(c.streakStart, d(1));
    });

    test('Luecke <= 3 Tage zaehlt weiter', () {
      final c = StreakPolicy.replay([d(1), d(4)]); // Luecke 3
      expect(c.streakDays, 4);
      expect(c.streakStart, d(1));
    });

    test('Luecke > 3 ohne Schild -> Reset', () {
      final c = StreakPolicy.replay([d(1), d(6)]); // Luecke 5, kein Schild
      expect(c.streakDays, 1);
      expect(c.streakStart, d(6));
    });

    test('7 aktive Tage verdienen ein Schild', () {
      final c = StreakPolicy.replay(
          [d(1), d(2), d(3), d(4), d(5), d(6), d(7), d(8)]);
      expect(c.streakDays, 8);
      expect(c.streakStart, d(1));
      expect(c.shields, 1);
    });

    test('kurze Pause (<=7) wird vom verdienten Schild ueberbrueckt', () {
      final c = StreakPolicy.replay(
          [d(1), d(2), d(3), d(4), d(5), d(6), d(7), d(8), d(13)]); // Luecke 5
      expect(c.streakDays, 13);
      expect(c.streakStart, d(1));
    });

    test('lange Pause (>7) bricht IMMER, trotz Schild (Kern des Fixes)', () {
      final c = StreakPolicy.replay(
          [d(1), d(2), d(3), d(4), d(5), d(6), d(7), d(8), d(40)]); // Luecke 32
      expect(c.streakDays, 1);
      expect(c.streakStart, d(40));
    });

    test('Reihenfolge/Duplikate egal', () {
      final c = StreakPolicy.replay([d(3), d(1), d(2), d(2)]);
      expect(c.streakDays, 3);
      expect(c.streakStart, d(1));
    });
  });

  group('AuraDecay.effectiveStreak', () {
    test('innerhalb der Toleranz: keine Senkung', () {
      expect(
          AuraDecay.effectiveStreak(
              10, DateTime(2024, 1, 10), DateTime(2024, 1, 12)),
          10);
    });

    test('lange Pause: sinkt Tag fuer Tag', () {
      expect(
          AuraDecay.effectiveStreak(
              10, DateTime(2024, 1, 1), DateTime(2024, 1, 9)),
          5);
    });

    test('nie unter 0', () {
      expect(
          AuraDecay.effectiveStreak(
              2, DateTime(2024, 1, 1), DateTime(2024, 2, 1)),
          0);
    });
  });
}
