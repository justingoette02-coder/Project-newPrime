import '../models/models.dart';

typedef _M = MuscleGroup;

ExerciseTemplate _t(String name, MuscleGroup m, int sets, int min, int max,
        {int? rest}) =>
    ExerciseTemplate(
        name: name,
        muscle: m,
        targetSets: sets,
        repMin: min,
        repMax: max,
        restSeconds: rest);

/// Plan-Vorlagen. Alle Uebungsnamen stammen aus der Uebungsbibliothek, damit
/// Historie, Progression und Muskelzuordnung greifen.
class Templates {
  /// Justins aktueller Plan (abgeleitet aus den letzten Wochen der Hevy-Daten,
  /// Stand Dez 2026). Wird beim ersten Start als EIGENER Plan angelegt und ist
  /// damit voll editierbar.
  static const String currentPlanName = 'Upper / Lower — Aktuell';

  static Program get currentPlan => Program(
        name: currentPlanName,
        isCustom: true,
        sessions: [
          SessionTemplate(name: 'Upper A', exercises: [
            _t('Schrägbankdrücken (Kurzhantel)', _M.chest, 3, 6, 10, rest: 180),
            _t('Fliegende (Maschine)', _M.chest, 2, 8, 12),
            _t('Iso-Laterales Rudern von oben (Maschine)', _M.back, 2, 6, 10),
            _t('Iso-Laterales Rudern tief (Maschine)', _M.back, 2, 6, 10),
            _t('Einarmiges Seitheben (Kabelzug)', _M.shoulders, 2, 10, 15),
            _t('Einarmige Reverse Fliegende (Kabelzug)', _M.rearDelts, 2, 10, 15),
          ]),
          SessionTemplate(name: 'Lower A', exercises: [
            _t('Incline Curl sitzend (Kurzhantel)', _M.biceps, 3, 6, 10),
            _t('Trizepsdrücken (Kabelzug)', _M.triceps, 3, 8, 12),
            _t('Preacher Curl (Maschine)', _M.biceps, 3, 8, 12),
            _t('Trizeps-Pushdown (Kabelzug)', _M.triceps, 3, 8, 12),
            _t('Rumänisches Kreuzheben (Langhantel)', _M.hamstrings, 2, 6, 10, rest: 180),
            _t('Hackenschmidt Squat (Maschine)', _M.quads, 2, 6, 10, rest: 180),
            _t('Beinstrecken (Maschine)', _M.quads, 2, 10, 15),
            _t('Wadenheben sitzend', _M.calves, 2, 12, 20),
          ]),
          SessionTemplate(name: 'Upper B', exercises: [
            _t('Bankdrücken (Kurzhantel)', _M.chest, 3, 6, 10, rest: 180),
            _t('Fliegende (Maschine)', _M.chest, 2, 8, 12),
            _t('Latzug (Kabelzug)', _M.back, 2, 6, 10),
            _t('Iso-Laterales Rudern von oben (Maschine)', _M.back, 2, 6, 10),
            _t('Seitheben (Kabelzug)', _M.shoulders, 2, 10, 15),
            _t('Einarmige Reverse Fliegende (Kabelzug)', _M.rearDelts, 2, 10, 15),
          ]),
          SessionTemplate(name: 'Lower B', exercises: [
            _t('Curl hinter dem Rücken (Kabelzug)', _M.biceps, 3, 8, 12),
            _t('Trizepsdrücken (Kabelzug)', _M.triceps, 2, 8, 12),
            _t('Bizepscurl (Kurzhantel)', _M.biceps, 2, 8, 12),
            _t('Trizeps-Pushdown (Kabelzug)', _M.triceps, 3, 8, 12),
            _t('Kreuzheben mit gestreckten Beinen', _M.hamstrings, 2, 6, 10, rest: 180),
            _t('Beinstrecken (Maschine)', _M.quads, 2, 10, 15),
            _t('Beinbeugen sitzend (Maschine)', _M.hamstrings, 2, 10, 15),
            _t('Wadenheben sitzend', _M.calves, 2, 12, 20),
          ]),
        ],
      );

  static final Program upperLower4x = Program(
    name: 'Upper / Lower — 4x',
    sessions: [
      SessionTemplate(name: 'Upper A', exercises: [
        _t('Schrägbankdrücken (Langhantel)', _M.chest, 3, 6, 8),
        _t('Latzug (Kabel)', _M.back, 3, 8, 12),
        _t('Schulterdrücken sitzend (Kurzhantel)', _M.shoulders, 3, 8, 12),
        _t('Rudern am Kabel sitzend', _M.back, 3, 10, 12),
        _t('Trizeps-Pushdown (Kabelzug)', _M.triceps, 3, 10, 15),
        _t('Bizepscurl (Kurzhantel)', _M.biceps, 3, 10, 15),
      ]),
      SessionTemplate(name: 'Lower A', exercises: [
        _t('Kniebeuge (Langhantel)', _M.quads, 3, 5, 8),
        _t('Rumänisches Kreuzheben (Langhantel)', _M.hamstrings, 3, 8, 10),
        _t('Beinpresse', _M.quads, 3, 10, 12),
        _t('Liegendes Beinbeugen (Maschine)', _M.hamstrings, 3, 10, 15),
        _t('Wadenheben stehend (Maschine)', _M.calves, 4, 12, 20),
        _t('Plank', _M.core, 3, 30, 60),
      ]),
      SessionTemplate(name: 'Upper B', exercises: [
        _t('Bankdrücken (Langhantel)', _M.chest, 3, 5, 8),
        _t('Vorgebeugtes Rudern (Langhantel)', _M.back, 3, 6, 10),
        _t('Schrägbankdrücken (Kurzhantel)', _M.chest, 3, 8, 12),
        _t('Seitheben (Kurzhantel)', _M.shoulders, 3, 12, 15),
        _t('Face Pull', _M.rearDelts, 3, 12, 15),
        _t('Hammer Curl (Kurzhantel)', _M.biceps, 3, 10, 12),
      ]),
      SessionTemplate(name: 'Lower B', exercises: [
        _t('Kreuzheben (Langhantel)', _M.hamstrings, 3, 3, 6),
        _t('Frontkniebeuge (Langhantel)', _M.quads, 3, 6, 10),
        _t('Ausfallschritte (Kurzhantel)', _M.quads, 3, 10, 12),
        _t('Beinbeugen sitzend (Maschine)', _M.hamstrings, 3, 10, 15),
        _t('Wadenheben sitzend', _M.calves, 4, 12, 20),
        _t('Hängendes Beinheben', _M.core, 3, 10, 15),
      ]),
    ],
  );

  /// Vorschlag: Push / Pull / Legs — 3 Tage, klassisch.
  static final Program pushPullLegs = Program(
    name: 'Push / Pull / Legs',
    sessions: [
      SessionTemplate(name: 'Push', exercises: [
        _t('Bankdrücken (Langhantel)', _M.chest, 3, 5, 8),
        _t('Schulterdrücken sitzend (Kurzhantel)', _M.shoulders, 3, 8, 12),
        _t('Schrägbankdrücken (Kurzhantel)', _M.chest, 3, 8, 12),
        _t('Seitheben (Kabel)', _M.shoulders, 3, 12, 15),
        _t('Trizeps-Pushdown (Kabelzug)', _M.triceps, 3, 10, 15),
      ]),
      SessionTemplate(name: 'Pull', exercises: [
        _t('Klimmzug', _M.back, 3, 6, 10),
        _t('Vorgebeugtes Rudern (Langhantel)', _M.back, 3, 6, 10),
        _t('Latzug (Kabel)', _M.back, 3, 10, 12),
        _t('Face Pull', _M.rearDelts, 3, 12, 15),
        _t('Bizepscurl (Kabel)', _M.biceps, 3, 10, 15),
      ]),
      SessionTemplate(name: 'Legs', exercises: [
        _t('Kniebeuge (Langhantel)', _M.quads, 3, 5, 8),
        _t('Rumänisches Kreuzheben (Langhantel)', _M.hamstrings, 3, 8, 10),
        _t('Beinpresse', _M.quads, 3, 10, 12),
        _t('Liegendes Beinbeugen (Maschine)', _M.hamstrings, 3, 10, 15),
        _t('Wadenheben stehend (Maschine)', _M.calves, 4, 12, 20),
      ]),
    ],
  );

  /// Vorschlag: Ganzkoerper 3x — effizient fuer wenig Zeit.
  static final Program fullBody3x = Program(
    name: 'Ganzkörper — 3x',
    sessions: [
      SessionTemplate(name: 'Ganzkörper A', exercises: [
        _t('Kniebeuge (Langhantel)', _M.quads, 3, 5, 8),
        _t('Bankdrücken (Langhantel)', _M.chest, 3, 5, 8),
        _t('Vorgebeugtes Rudern (Langhantel)', _M.back, 3, 8, 10),
        _t('Seitheben (Kurzhantel)', _M.shoulders, 3, 12, 15),
      ]),
      SessionTemplate(name: 'Ganzkörper B', exercises: [
        _t('Kreuzheben (Langhantel)', _M.hamstrings, 3, 3, 6),
        _t('Schulterdrücken stehend (Langhantel)', _M.shoulders, 3, 6, 10),
        _t('Latzug (Kabel)', _M.back, 3, 8, 12),
        _t('Beinpresse', _M.quads, 3, 10, 12),
      ]),
      SessionTemplate(name: 'Ganzkörper C', exercises: [
        _t('Frontkniebeuge (Langhantel)', _M.quads, 3, 6, 10),
        _t('Schrägbankdrücken (Kurzhantel)', _M.chest, 3, 8, 12),
        _t('Klimmzug', _M.back, 3, 6, 10),
        _t('Bizepscurl (Kurzhantel)', _M.biceps, 3, 10, 12),
      ]),
    ],
  );

  /// Alle vorgeschlagenen (built-in, nicht editierbaren) Programme. Bearbeiten
  /// legt automatisch eine eigene Kopie an.
  static final List<Program> suggested = [
    upperLower4x,
    pushPullLegs,
    fullBody3x,
  ];
}
