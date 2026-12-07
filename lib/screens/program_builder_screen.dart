import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/models.dart';
import '../services/app_state.dart';
import '../theme/app_theme.dart';
import '../widgets/common.dart';
import '../widgets/plan_entry_sheet.dart';
import 'exercise_picker_screen.dart';

/// Editor fuer Trainingsbloecke (Plaene): Trainingstage anlegen, umbenennen,
/// sortieren, duplizieren; Uebungen aus der Bibliothek hinzufuegen, tauschen,
/// sortieren, entfernen; Saetze/Wdh/Pause je Uebung einstellen.
/// [existing] == null -> neuer Plan. Vorgeschlagene Plaene werden als eigene
/// Kopie bearbeitet.
class ProgramBuilderScreen extends StatefulWidget {
  final Program? existing;
  const ProgramBuilderScreen({super.key, this.existing});

  @override
  State<ProgramBuilderScreen> createState() => _ProgramBuilderScreenState();
}

class _DraftDay {
  String name;
  final List<ExerciseTemplate> exercises;
  _DraftDay(this.name, this.exercises);
}

class _ProgramBuilderScreenState extends State<ProgramBuilderScreen> {
  late final TextEditingController _programName;
  late final List<_DraftDay> _days;
  String? _error;
  bool _dirty = false;

  bool get _editingCustom => widget.existing?.isCustom ?? false;

  @override
  void initState() {
    super.initState();
    final ex = widget.existing;
    final state = context.read<AppState>();
    _programName = TextEditingController(
        text: ex == null
            ? ''
            : ex.isCustom
                ? ex.name
                : state.uniqueProgramName(ex.name));
    _days = ex == null
        ? [_DraftDay('Tag A', [])]
        : ex.sessions
            .map((s) => _DraftDay(s.name, List.of(s.exercises)))
            .toList();
    _programName.addListener(() => _dirty = true);
  }

  @override
  void dispose() {
    _programName.dispose();
    super.dispose();
  }

  void _edit(VoidCallback fn) => setState(() {
        fn();
        _dirty = true;
        _error = null;
      });

  String _nextDayName() {
    final used = _days.map((d) => d.name).toSet();
    for (var c = 'A'.codeUnitAt(0); c <= 'Z'.codeUnitAt(0); c++) {
      final n = 'Tag ${String.fromCharCode(c)}';
      if (!used.contains(n)) return n;
    }
    return 'Tag ${_days.length + 1}';
  }

  Future<void> _renameDay(int i) async {
    final r = await textInputDialog(context,
        title: 'Trainingstag umbenennen', initial: _days[i].name);
    if (r != null && r.isNotEmpty) _edit(() => _days[i].name = r);
  }

  Future<void> _addExercises(int dayIndex) async {
    final state = context.read<AppState>();
    final names = await pickExercises(context,
        alreadyAdded: _days[dayIndex].exercises.map((e) => e.name).toSet());
    if (names == null || names.isEmpty) return;
    _edit(() => _days[dayIndex]
        .exercises
        .addAll(names.map(state.templateFor)));
  }

  Future<void> _editEntry(int d, int e) async {
    final r = await showPlanEntrySheet(context, _days[d].exercises[e]);
    if (r != null) _edit(() => _days[d].exercises[e] = r);
  }

  Future<void> _swapEntry(int d, int e) async {
    final state = context.read<AppState>();
    final old = _days[d].exercises[e];
    final r = await pickExercises(context,
        multi: false, title: '„${old.name}“ tauschen gegen …');
    if (r == null || r.isEmpty) return;
    final def = state.definitionFor(r.first);
    _edit(() => _days[d].exercises[e] = old.copyWith(
        name: r.first, muscle: def?.primary ?? old.muscle, note: ''));
  }

  void _removeEntry(int d, int e) {
    final removed = _days[d].exercises[e];
    _edit(() => _days[d].exercises.removeAt(e));
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(
        content: Text('„${removed.name}“ entfernt'),
        action: SnackBarAction(
          label: 'Rückgängig',
          onPressed: () => _edit(() => _days[d]
              .exercises
              .insert(e.clamp(0, _days[d].exercises.length), removed)),
        ),
      ));
  }

  Future<void> _dayMenu(int i, String action) async {
    switch (action) {
      case 'rename':
        await _renameDay(i);
      case 'duplicate':
        _edit(() => _days.insert(i + 1,
            _DraftDay('${_days[i].name} (Kopie)', List.of(_days[i].exercises))));
      case 'up':
        if (i > 0) _edit(() => _days.insert(i - 1, _days.removeAt(i)));
      case 'down':
        if (i < _days.length - 1) {
          _edit(() => _days.insert(i + 1, _days.removeAt(i)));
        }
      case 'delete':
        final ok = _days[i].exercises.isEmpty ||
            await confirmDialog(context,
                title: '„${_days[i].name}“ löschen?',
                message: 'Der Trainingstag und seine '
                    '${_days[i].exercises.length} Übungen werden entfernt.',
                confirm: 'Löschen',
                destructive: true);
        if (ok) _edit(() => _days.removeAt(i));
    }
  }

  void _save() {
    final state = context.read<AppState>();
    final name = _programName.text.trim();
    if (name.isEmpty) {
      setState(() => _error = 'Bitte einen Namen für den Plan vergeben.');
      return;
    }
    final names = _days.map((d) => d.name.trim()).toList();
    if (names.toSet().length != names.length) {
      setState(() => _error = 'Jeder Trainingstag braucht einen eigenen Namen.');
      return;
    }
    final validDays = _days.where((d) => d.exercises.isNotEmpty).toList();
    if (validDays.isEmpty) {
      setState(() =>
          _error = 'Mindestens ein Trainingstag mit einer Übung ist nötig.');
      return;
    }
    final original = _editingCustom ? widget.existing!.name : null;
    final clash = state.allPrograms.any((p) => p.name == name) &&
        name != original;
    if (clash) {
      setState(() => _error = 'Ein Plan mit diesem Namen existiert bereits.');
      return;
    }
    final skipped = _days.length - validDays.length;
    state.addOrUpdateCustomProgram(
      Program(
        name: name,
        isCustom: true,
        sessions: validDays
            .map((d) =>
                SessionTemplate(name: d.name.trim(), exercises: d.exercises))
            .toList(),
      ),
      replacing: original,
    );
    _dirty = false;
    if (skipped > 0) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text('$skipped leere(r) Trainingstag(e) nicht gespeichert.')));
    }
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final title = widget.existing == null
        ? 'Neuer Trainingsblock'
        : _editingCustom
            ? 'Plan bearbeiten'
            : 'Vorlage anpassen';
    return PopScope(
      canPop: !_dirty,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        final leave = await confirmDialog(context,
            title: 'Änderungen verwerfen?',
            message: 'Deine Änderungen am Plan sind noch nicht gespeichert.',
            confirm: 'Verwerfen',
            destructive: true);
        if (leave && context.mounted) {
          _dirty = false;
          Navigator.of(context).pop();
        }
      },
      child: Scaffold(
        appBar: AppBar(
          title: Text(title,
              style:
                  const TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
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
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 40),
          children: [
            TextField(
              controller: _programName,
              style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w600,
                  color: AppColors.textPrimary),
              decoration: const InputDecoration(
                labelText: 'Name des Plans',
                hintText: 'z.B. Upper / Lower Block 3',
                labelStyle: TextStyle(color: AppColors.textSecondary),
                hintStyle: TextStyle(color: AppColors.textTertiary),
                enabledBorder: UnderlineInputBorder(
                    borderSide: BorderSide(color: AppColors.border)),
                focusedBorder: UnderlineInputBorder(
                    borderSide: BorderSide(color: AppColors.aura)),
              ),
            ),
            if (widget.existing != null && !_editingCustom) ...[
              const SizedBox(height: 6),
              const Text(
                  'Vorlagen sind schreibgeschützt — gespeichert wird eine '
                  'eigene, frei editierbare Kopie.',
                  style:
                      TextStyle(fontSize: 11, color: AppColors.textTertiary)),
            ],
            if (_error != null) ...[
              const SizedBox(height: 10),
              Text(_error!,
                  style:
                      const TextStyle(fontSize: 13, color: AppColors.danger)),
            ],
            const SizedBox(height: 8),
            const Text(
                'Die Reihenfolge der Tage ist die Rotation auf der Startseite. '
                'Übungen per Griff ≡ verschieben, nach links wischen zum '
                'Entfernen, antippen für Sätze/Wdh/Pause.',
                style: TextStyle(fontSize: 11, color: AppColors.textTertiary)),
            const SizedBox(height: 14),
            for (int i = 0; i < _days.length; i++) _dayCard(i),
            OutlinedButton.icon(
              onPressed: () => _edit(() => _days.add(_DraftDay(_nextDayName(), []))),
              icon: const Icon(Icons.add),
              label: const Text('Trainingstag hinzufügen'),
              style: OutlinedButton.styleFrom(
                foregroundColor: AppColors.aura,
                side: const BorderSide(color: AppColors.borderAura),
                padding: const EdgeInsets.symmetric(vertical: 12),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _dayCard(int i) {
    final state = context.read<AppState>();
    final day = _days[i];
    final totalSets = day.exercises.fold(0, (n, e) => n + e.targetSets);
    return Container(
      key: ObjectKey(day),
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.fromLTRB(14, 8, 6, 10),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: InkWell(
                  onTap: () => _renameDay(i),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(children: [
                          Flexible(
                            child: Text(day.name,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.w600,
                                    color: AppColors.textPrimary)),
                          ),
                          const SizedBox(width: 6),
                          const Icon(Icons.edit,
                              size: 13, color: AppColors.textTertiary),
                        ]),
                        Text(
                            '${day.exercises.length} Übungen · $totalSets Arbeitssätze',
                            style: const TextStyle(
                                fontSize: 11, color: AppColors.textTertiary)),
                      ],
                    ),
                  ),
                ),
              ),
              PopupMenuButton<String>(
                icon: const Icon(Icons.more_vert,
                    size: 20, color: AppColors.textSecondary),
                onSelected: (a) => _dayMenu(i, a),
                itemBuilder: (_) => [
                  const PopupMenuItem(value: 'rename', child: Text('Umbenennen')),
                  const PopupMenuItem(
                      value: 'duplicate', child: Text('Duplizieren')),
                  if (i > 0)
                    const PopupMenuItem(value: 'up', child: Text('Nach oben')),
                  if (i < _days.length - 1)
                    const PopupMenuItem(
                        value: 'down', child: Text('Nach unten')),
                  const PopupMenuItem(
                      value: 'delete',
                      child: Text('Löschen',
                          style: TextStyle(color: AppColors.danger))),
                ],
              ),
            ],
          ),
          ReorderableListView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            buildDefaultDragHandles: false,
            itemCount: day.exercises.length,
            onReorder: (o, n) => _edit(() {
              if (n > o) n--;
              day.exercises.insert(n, day.exercises.removeAt(o));
            }),
            itemBuilder: (context, ei) {
              final ex = day.exercises[ei];
              final kind = state.kindOf(ex.name);
              final rest = state.restFor(ex);
              return Dismissible(
                key: ObjectKey(ex),
                direction: DismissDirection.endToStart,
                background: Container(
                  alignment: Alignment.centerRight,
                  padding: const EdgeInsets.only(right: 16),
                  color: AppColors.danger.withValues(alpha: 0.25),
                  child: const Icon(Icons.delete_outline,
                      color: AppColors.danger),
                ),
                onDismissed: (_) => _removeEntry(i, ei),
                child: Material(
                  color: AppColors.surface,
                  child: InkWell(
                    onTap: () => _editEntry(i, ei),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 6),
                      child: Row(
                        children: [
                          ReorderableDragStartListener(
                            index: ei,
                            child: const Padding(
                              padding: EdgeInsets.only(right: 8),
                              child: Icon(Icons.drag_handle,
                                  size: 20, color: AppColors.textTertiary),
                            ),
                          ),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(ex.name,
                                    style: const TextStyle(
                                        fontSize: 14,
                                        color: AppColors.textPrimary)),
                                const SizedBox(height: 2),
                                Text(
                                    '${targetLabel(ex, kind)} · Pause ${fmtRest(rest)} · ${ex.muscle.label}',
                                    style: const TextStyle(
                                        fontSize: 11,
                                        color: AppColors.textTertiary)),
                                if (ex.note != null && ex.note!.isNotEmpty)
                                  Text(ex.note!,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                          fontSize: 11,
                                          fontStyle: FontStyle.italic,
                                          color: AppColors.textTertiary)),
                              ],
                            ),
                          ),
                          PopupMenuButton<String>(
                            icon: const Icon(Icons.more_horiz,
                                size: 18, color: AppColors.textTertiary),
                            onSelected: (a) {
                              if (a == 'edit') _editEntry(i, ei);
                              if (a == 'swap') _swapEntry(i, ei);
                              if (a == 'remove') _removeEntry(i, ei);
                            },
                            itemBuilder: (_) => const [
                              PopupMenuItem(
                                  value: 'edit',
                                  child: Text('Sätze / Wdh / Pause')),
                              PopupMenuItem(
                                  value: 'swap', child: Text('Übung tauschen')),
                              PopupMenuItem(
                                  value: 'remove',
                                  child: Text('Entfernen',
                                      style:
                                          TextStyle(color: AppColors.danger))),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
          TextButton.icon(
            onPressed: () => _addExercises(i),
            icon: const Icon(Icons.add, size: 18),
            label: const Text('Übungen hinzufügen'),
            style: TextButton.styleFrom(foregroundColor: AppColors.aura),
          ),
        ],
      ),
    );
  }
}
