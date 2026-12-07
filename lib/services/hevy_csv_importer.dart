import 'dart:convert';

import '../models/models.dart';

/// Eine aus dem Hevy-CSV geparste Session (Vorstufe zum WorkoutLog).
class ImportedSession {
  final String title;
  final DateTime start;
  final int? durationMinutes;
  final List<CompletedSet> sets;

  const ImportedSession({
    required this.title,
    required this.start,
    required this.durationMinutes,
    required this.sets,
  });
}

/// Parst einen Hevy-CSV-Export in [ImportedSession]s. Rein (kein State, kein
/// Scoring) und damit testbar. Muskel wird ueber [muscleByName] zugeordnet.
///
/// Unterstuetzt das aktuelle Hevy-Format ("3 Dez. 2026, 08:24", Umlaute wie
/// "März"), englische Monatsnamen, Satztypen (warmup/dropset/failure), RPE,
/// Zeit-Saetze (duration_seconds) und Uebungsnotizen.
class HevyCsvImporter {
  static List<ImportedSession>? parse(
    List<int> bytes, {
    Map<String, MuscleGroup> muscleByName = const {},
  }) {
    var content = utf8.decode(bytes, allowMalformed: true);
    if (content.startsWith('﻿')) content = content.substring(1);
    final rows = parseCsv(content);
    if (rows.length < 2) return null;

    final header = rows.first.map((h) => h.trim()).toList();
    int col(String name) => header.indexOf(name);
    final cTitle = col('title');
    final cStart = col('start_time');
    final cEnd = col('end_time');
    final cExercise = col('exercise_title');
    final cSetType = col('set_type');
    final cWeight = col('weight_kg');
    final cReps = col('reps');
    final cDuration = col('duration_seconds');
    final cRpe = col('rpe');
    final cNotes = col('exercise_notes');
    if ([cTitle, cStart, cExercise, cWeight, cReps].any((i) => i < 0)) {
      return null;
    }

    String cell(List<String> r, int i) => (i >= 0 && i < r.length) ? r[i] : '';

    final order = <String>[];
    final meta = <String, (String, DateTime?, DateTime?)>{};
    final setsByKey = <String, List<CompletedSet>>{};

    for (int i = 1; i < rows.length; i++) {
      final r = rows[i];
      if (r.length <= cExercise) continue;
      final reps = double.tryParse(cell(r, cReps).trim())?.round() ?? 0;
      final dur = double.tryParse(cell(r, cDuration).trim())?.round() ?? 0;
      if (reps <= 0 && dur <= 0) continue;
      final key = '${cell(r, cTitle)}|${cell(r, cStart)}';
      if (!meta.containsKey(key)) {
        order.add(key);
        meta[key] = (
          cell(r, cTitle).trim(),
          parseHevyDate(cell(r, cStart)),
          parseHevyDate(cell(r, cEnd)),
        );
      }
      final start = meta[key]!.$2;
      if (start == null) continue;
      final exName = cell(r, cExercise).trim();
      final list = setsByKey.putIfAbsent(key, () => []);
      final note = cell(r, cNotes).trim();
      final alreadyNoted = list.any((s) => s.exerciseName == exName);
      list.add(CompletedSet(
        exerciseName: exName,
        weight: double.tryParse(cell(r, cWeight).trim()) ?? 0.0,
        reps: reps,
        durationSeconds: dur > 0 ? dur : null,
        rpe: double.tryParse(cell(r, cRpe).trim()),
        note: (!alreadyNoted && note.isNotEmpty) ? note : null,
        muscle: muscleByName[exName],
        date: start,
        type: _setType(cell(r, cSetType)),
      ));
    }

    final sessions = <ImportedSession>[];
    for (final key in order) {
      final (title, start, end) = meta[key]!;
      final sets = setsByKey[key];
      if (start == null || sets == null || sets.isEmpty) continue;
      int? durMin;
      if (end != null) {
        final d = end.difference(start).inMinutes;
        if (d >= 1 && d <= 300) durMin = d;
      }
      sessions.add(ImportedSession(
        title: title,
        start: start,
        durationMinutes: durMin,
        sets: sets,
      ));
    }
    if (sessions.isEmpty) return null;
    sessions.sort((a, b) => a.start.compareTo(b.start));
    return sessions;
  }

  static SetType _setType(String raw) {
    switch (raw.trim().toLowerCase()) {
      case 'warmup':
        return SetType.warmup;
      case 'dropset':
        return SetType.dropset;
      case 'failure':
        return SetType.failure;
      default:
        return SetType.normal;
    }
  }

  /// RFC-4180-CSV: Felder in Anfuehrungszeichen, "" als Escape, Zeilenumbrueche
  /// innerhalb von Anfuehrungszeichen (z.B. in Notizen).
  static List<List<String>> parseCsv(String content) {
    final rows = <List<String>>[];
    var row = <String>[];
    final field = StringBuffer();
    var inQuotes = false;
    for (int i = 0; i < content.length; i++) {
      final c = content[i];
      if (inQuotes) {
        if (c == '"') {
          if (i + 1 < content.length && content[i + 1] == '"') {
            field.write('"');
            i++;
          } else {
            inQuotes = false;
          }
        } else {
          field.write(c);
        }
        continue;
      }
      if (c == '"') {
        inQuotes = true;
      } else if (c == ',') {
        row.add(field.toString());
        field.clear();
      } else if (c == '\n' || c == '\r') {
        if (c == '\r' && i + 1 < content.length && content[i + 1] == '\n') i++;
        row.add(field.toString());
        field.clear();
        if (row.any((f) => f.trim().isNotEmpty)) rows.add(row);
        row = <String>[];
      } else {
        field.write(c);
      }
    }
    row.add(field.toString());
    if (row.any((f) => f.trim().isNotEmpty)) rows.add(row);
    return rows;
  }

  static const _months = {
    'jan': 1, 'feb': 2, 'mär': 3, 'mar': 3, 'mrz': 3, 'apr': 4, 'mai': 5,
    'may': 5, 'jun': 6, 'jul': 7, 'aug': 8, 'sep': 9, 'okt': 10, 'oct': 10,
    'nov': 11, 'dez': 12, 'dec': 12,
  };

  /// "3 Dez. 2026, 08:24", "21 Aug 2024, 15:00", "16 März 2023, 19:44",
  /// "Dec 3, 2026, 8:24 AM" oder ISO-8601.
  static DateTime? parseHevyDate(String s) {
    final t = s.trim();
    if (t.isEmpty) return null;
    final de = RegExp(r'^(\d{1,2})\.?\s+([^\s\d,.]+)\.?\s+(\d{4}),?\s+(\d{1,2}):(\d{2})')
        .firstMatch(t);
    if (de != null) {
      final month = _months[de.group(2)!.toLowerCase().substring(0, 3)];
      if (month != null) {
        return DateTime(int.parse(de.group(3)!), month, int.parse(de.group(1)!),
            int.parse(de.group(4)!), int.parse(de.group(5)!));
      }
    }
    final en = RegExp(
            r'^([A-Za-z]+)\.?\s+(\d{1,2}),?\s+(\d{4}),?\s+(\d{1,2}):(\d{2})\s*([AaPp][Mm])?')
        .firstMatch(t);
    if (en != null) {
      final m = en.group(1)!.toLowerCase();
      final month = m.length >= 3 ? _months[m.substring(0, 3)] : null;
      if (month != null) {
        var hour = int.parse(en.group(4)!);
        final ampm = en.group(6)?.toLowerCase();
        if (ampm == 'pm' && hour < 12) hour += 12;
        if (ampm == 'am' && hour == 12) hour = 0;
        return DateTime(int.parse(en.group(3)!), month, int.parse(en.group(2)!),
            hour, int.parse(en.group(5)!));
      }
    }
    return DateTime.tryParse(t);
  }
}
