import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/models.dart';
import '../services/app_state.dart';
import '../theme/app_theme.dart';
import 'common.dart';

/// Eigene Uebung erstellen oder eine bestehende bearbeiten.
/// Pflicht: Name + primaere Muskelgruppe. Sekundaere Muskeln optional.
/// Liefert den (gespeicherten) Namen der Uebung oder null bei Abbruch.
Future<String?> showExerciseEditor(
  BuildContext context, {
  ExerciseDefinition? existing,
  String initialName = '',
}) {
  return Navigator.of(context).push<String>(MaterialPageRoute(
    fullscreenDialog: true,
    builder: (_) =>
        _ExerciseEditorScreen(existing: existing, initialName: initialName),
  ));
}

class _ExerciseEditorScreen extends StatefulWidget {
  final ExerciseDefinition? existing;
  final String initialName;
  const _ExerciseEditorScreen({this.existing, this.initialName = ''});

  @override
  State<_ExerciseEditorScreen> createState() => _ExerciseEditorScreenState();
}

class _ExerciseEditorScreenState extends State<_ExerciseEditorScreen> {
  late final TextEditingController _name;
  MuscleGroup? _primary;
  final Set<MuscleGroup> _secondary = {};
  Equipment _equipment = Equipment.other;
  ExerciseKind _kind = ExerciseKind.weightReps;
  String? _error;

  bool get _editing => widget.existing != null;

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    _name = TextEditingController(text: e?.name ?? widget.initialName);
    if (e != null) {
      _primary = e.primary;
      _secondary.addAll(e.secondary);
      _equipment = e.equipment;
      _kind = e.kind;
    }
  }

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final state = context.read<AppState>();
    final name = _name.text.trim();
    if (name.isEmpty) {
      setState(() => _error = 'Bitte einen Namen eingeben.');
      return;
    }
    if (_primary == null) {
      setState(() => _error = 'Bitte die primäre Muskelgruppe wählen.');
      return;
    }
    final def = ExerciseDefinition(
      name: name,
      primary: _primary!,
      secondary: _secondary.where((m) => m != _primary).toList(),
      equipment: _equipment,
      kind: _kind,
      isCustom: true,
    );
    String? err;
    if (_editing) {
      final old = widget.existing!.name;
      var merge = false;
      if (name != old && state.exerciseExists(name)) {
        merge = await confirmDialog(
          context,
          title: 'Übungen zusammenführen?',
          message: '„$name“ existiert bereits. Die Historie von „$old“ wird '
              'mit „$name“ zusammengeführt (z.B. bei doppelt angelegten '
              'Übungen). Das lässt sich nicht rückgängig machen.',
          confirm: 'Zusammenführen',
        );
        if (!merge) return;
      }
      err = state.updateExercise(old, def, merge: merge);
    } else {
      err = state.addCustomExercise(def);
    }
    if (!mounted) return;
    if (err != null) {
      setState(() => _error = err);
      return;
    }
    Navigator.of(context).pop(name);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(_editing ? 'Übung bearbeiten' : 'Neue Übung',
            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
        actions: [
          TextButton(
            onPressed: _save,
            child: const Text('Speichern',
                style: TextStyle(
                    color: AppColors.aura, fontWeight: FontWeight.w600)),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        children: [
          TextField(
            controller: _name,
            autofocus: !_editing,
            textCapitalization: TextCapitalization.sentences,
            style: const TextStyle(fontSize: 17, color: AppColors.textPrimary),
            decoration: const InputDecoration(
              labelText: 'Name *',
              hintText: 'z.B. Schrägbankdrücken (Kurzhantel)',
              labelStyle: TextStyle(color: AppColors.textSecondary),
              hintStyle: TextStyle(color: AppColors.textTertiary),
              enabledBorder: UnderlineInputBorder(
                  borderSide: BorderSide(color: AppColors.border)),
              focusedBorder: UnderlineInputBorder(
                  borderSide: BorderSide(color: AppColors.aura)),
            ),
          ),
          if (_editing) ...[
            const SizedBox(height: 6),
            const Text(
                'Umbenennen ändert den Namen auch in Historie und Plänen.',
                style: TextStyle(fontSize: 11, color: AppColors.textTertiary)),
          ],
          if (_error != null) ...[
            const SizedBox(height: 10),
            Text(_error!,
                style: const TextStyle(fontSize: 13, color: AppColors.danger)),
          ],
          const SizedBox(height: 22),
          const SectionLabel('PRIMÄRE MUSKELGRUPPE *'),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final m in MuscleGroup.values)
                ChoiceChip(
                  label: Text(m.label),
                  selected: _primary == m,
                  onSelected: (_) => setState(() {
                    _primary = m;
                    _secondary.remove(m);
                    _error = null;
                  }),
                ),
            ],
          ),
          const SizedBox(height: 22),
          const SectionLabel('SEKUNDÄRE MUSKELGRUPPEN (OPTIONAL)'),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final m in MuscleGroup.values)
                if (m != _primary)
                  FilterChip(
                    label: Text(m.label),
                    selected: _secondary.contains(m),
                    onSelected: (v) => setState(
                        () => v ? _secondary.add(m) : _secondary.remove(m)),
                  ),
            ],
          ),
          const SizedBox(height: 22),
          const SectionLabel('EQUIPMENT'),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final e in Equipment.values)
                ChoiceChip(
                  label: Text(e.label),
                  selected: _equipment == e,
                  onSelected: (_) => setState(() => _equipment = e),
                ),
            ],
          ),
          const SizedBox(height: 22),
          const SectionLabel('TRACKING'),
          SegmentedButton<ExerciseKind>(
            segments: [
              for (final k in ExerciseKind.values)
                ButtonSegment(value: k, label: Text(k.label)),
            ],
            selected: {_kind},
            onSelectionChanged: (v) => setState(() => _kind = v.first),
          ),
          const SizedBox(height: 8),
          Text(
            switch (_kind) {
              ExerciseKind.weightReps =>
                'Gewicht und Wiederholungen pro Satz (Standard).',
              ExerciseKind.repsOnly =>
                'Körpergewicht: Wiederholungen, optional Zusatzgewicht.',
              ExerciseKind.duration => 'Zeit pro Satz in Sekunden (z.B. Plank).',
            },
            style: const TextStyle(fontSize: 12, color: AppColors.textTertiary),
          ),
        ],
      ),
    );
  }
}
