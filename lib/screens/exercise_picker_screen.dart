import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/models.dart';
import '../services/app_state.dart';
import '../theme/app_theme.dart';
import '../widgets/common.dart';
import '../widgets/exercise_editor_sheet.dart';
import 'exercise_detail_screen.dart';

enum PickerMode { multi, single, manage }

/// Uebungen auswaehlen (Plan-Editor, laufendes Training, Tauschen) oder die
/// Bibliothek verwalten. Liefert bei multi/single die gewaehlten Namen.
Future<List<String>?> pickExercises(
  BuildContext context, {
  bool multi = true,
  String? title,
  Set<String> alreadyAdded = const {},
}) {
  return Navigator.of(context).push<List<String>>(MaterialPageRoute(
    builder: (_) => ExercisePickerScreen(
      mode: multi ? PickerMode.multi : PickerMode.single,
      title: title,
      alreadyAdded: alreadyAdded,
    ),
  ));
}

class ExercisePickerScreen extends StatefulWidget {
  final PickerMode mode;
  final String? title;
  final Set<String> alreadyAdded;

  const ExercisePickerScreen({
    super.key,
    this.mode = PickerMode.manage,
    this.title,
    this.alreadyAdded = const {},
  });

  @override
  State<ExercisePickerScreen> createState() => _ExercisePickerScreenState();
}

class _ExercisePickerScreenState extends State<ExercisePickerScreen> {
  final _search = TextEditingController();
  String _query = '';
  MuscleGroup? _muscle;
  bool _showHidden = false;
  final List<String> _selected = [];

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  bool _matches(ExerciseDefinition d) {
    if (_muscle != null &&
        d.primary != _muscle &&
        !d.secondary.contains(_muscle)) {
      return false;
    }
    if (_query.isEmpty) return true;
    final hay =
        '${d.name} ${d.primary.label} ${d.equipment.label}'.toLowerCase();
    return _query
        .toLowerCase()
        .split(RegExp(r'\s+'))
        .where((t) => t.isNotEmpty)
        .every(hay.contains);
  }

  void _tap(ExerciseDefinition d) {
    switch (widget.mode) {
      case PickerMode.single:
        Navigator.of(context).pop([d.name]);
      case PickerMode.multi:
        setState(() => _selected.contains(d.name)
            ? _selected.remove(d.name)
            : _selected.add(d.name));
      case PickerMode.manage:
        Navigator.of(context).push(MaterialPageRoute(
            builder: (_) => ExerciseDetailScreen(name: d.name)));
    }
  }

  Future<void> _createNew() async {
    final name = await showExerciseEditor(context, initialName: _query.trim());
    if (name == null || !mounted) return;
    switch (widget.mode) {
      case PickerMode.single:
        Navigator.of(context).pop([name]);
      case PickerMode.multi:
        setState(() {
          _selected.add(name);
          _search.clear();
          _query = '';
        });
      case PickerMode.manage:
        break;
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final all = _showHidden ? state.hiddenLibrary : state.library;
    final filtered = all.where(_matches).toList();
    final showRecent = !_showHidden &&
        _query.isEmpty &&
        _muscle == null &&
        widget.mode != PickerMode.manage;
    final recent = showRecent
        ? state
            .recentExerciseNames()
            .map(state.definitionFor)
            .whereType<ExerciseDefinition>()
            .toList()
        : <ExerciseDefinition>[];

    final title = widget.title ??
        switch (widget.mode) {
          PickerMode.manage => 'Übungsbibliothek',
          PickerMode.single => 'Übung wählen',
          PickerMode.multi => 'Übungen hinzufügen',
        };

    return Scaffold(
      appBar: AppBar(
        title: Text(title,
            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
        actions: [
          if (widget.mode == PickerMode.manage)
            IconButton(
              tooltip: _showHidden ? 'Bibliothek' : 'Ausgeblendete Übungen',
              icon: Icon(_showHidden ? Icons.visibility : Icons.visibility_off,
                  size: 20),
              onPressed: () => setState(() => _showHidden = !_showHidden),
            ),
          TextButton.icon(
            onPressed: _createNew,
            icon: const Icon(Icons.add, size: 18, color: AppColors.aura),
            label: const Text('Neu', style: TextStyle(color: AppColors.aura)),
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
            child: TextField(
              controller: _search,
              onChanged: (v) => setState(() => _query = v),
              style: const TextStyle(color: AppColors.textPrimary),
              decoration: InputDecoration(
                isDense: true,
                prefixIcon: const Icon(Icons.search,
                    size: 20, color: AppColors.textTertiary),
                suffixIcon: _query.isEmpty
                    ? null
                    : IconButton(
                        icon: const Icon(Icons.close, size: 18),
                        onPressed: () => setState(() {
                          _search.clear();
                          _query = '';
                        }),
                      ),
                hintText: 'Übung suchen …',
                hintStyle: const TextStyle(color: AppColors.textTertiary),
                filled: true,
                fillColor: AppColors.surface,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide.none,
                ),
              ),
            ),
          ),
          SizedBox(
            height: 40,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              children: [
                Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: ChoiceChip(
                    label: const Text('Alle'),
                    selected: _muscle == null,
                    onSelected: (_) => setState(() => _muscle = null),
                  ),
                ),
                for (final m in MuscleGroup.values)
                  Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: ChoiceChip(
                      label: Text(m.label),
                      selected: _muscle == m,
                      onSelected: (_) =>
                          setState(() => _muscle = _muscle == m ? null : m),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 4),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.only(bottom: 100),
              children: [
                if (_showHidden)
                  const Padding(
                    padding: EdgeInsets.fromLTRB(16, 8, 16, 4),
                    child: Text(
                        'Ausgeblendete Übungen — tippe auf „Einblenden“, um sie '
                        'wieder in der Auswahl zu haben.',
                        style: TextStyle(
                            fontSize: 12, color: AppColors.textTertiary)),
                  ),
                if (recent.isNotEmpty) ...[
                  const Padding(
                    padding: EdgeInsets.fromLTRB(16, 10, 16, 2),
                    child: SectionLabel('ZULETZT TRAINIERT'),
                  ),
                  for (final d in recent) _tile(state, d),
                  const Padding(
                    padding: EdgeInsets.fromLTRB(16, 14, 16, 2),
                    child: SectionLabel('ALLE ÜBUNGEN'),
                  ),
                ],
                for (final d in filtered) _tile(state, d),
                if (filtered.isEmpty)
                  Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      children: [
                        Text(
                            _query.isEmpty
                                ? 'Keine Übungen in dieser Gruppe.'
                                : 'Keine Übung für „$_query“ gefunden.',
                            style: const TextStyle(
                                color: AppColors.textSecondary)),
                        if (!_showHidden) ...[
                          const SizedBox(height: 12),
                          OutlinedButton.icon(
                            onPressed: _createNew,
                            icon: const Icon(Icons.add),
                            label: Text(_query.isEmpty
                                ? 'Eigene Übung erstellen'
                                : '„${_query.trim()}“ erstellen'),
                          ),
                        ],
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
      bottomNavigationBar: widget.mode == PickerMode.multi
          ? SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                child: FilledButton(
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.aura,
                    foregroundColor: AppColors.bg,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                  ),
                  onPressed: _selected.isEmpty
                      ? null
                      : () => Navigator.of(context).pop(List.of(_selected)),
                  child: Text(
                      _selected.isEmpty
                          ? 'Übungen auswählen'
                          : '${_selected.length} '
                              '${_selected.length == 1 ? 'Übung' : 'Übungen'} hinzufügen',
                      style: const TextStyle(fontWeight: FontWeight.w600)),
                ),
              ),
            )
          : null,
    );
  }

  Widget _tile(AppState state, ExerciseDefinition d) {
    final selIndex = _selected.indexOf(d.name);
    final isSelected = selIndex >= 0;
    final inPlan = widget.alreadyAdded.contains(d.name);
    final count = state.sessionCountFor(d.name);
    final sub = [
      d.primary.label,
      if (d.secondary.isNotEmpty) '+ ${d.secondary.map((m) => m.label).join(', ')}',
    ].join(' ');
    final meta = [
      d.equipment.label,
      if (d.isCustom) 'eigene',
      if (count > 0) '$count×',
      if (inPlan) 'schon drin',
    ].join(' · ');

    Widget? trailing;
    if (widget.mode == PickerMode.multi) {
      trailing = isSelected
          ? CircleAvatar(
              radius: 13,
              backgroundColor: AppColors.aura,
              child: Text('${selIndex + 1}',
                  style: const TextStyle(
                      fontSize: 12,
                      color: AppColors.bg,
                      fontWeight: FontWeight.w700)),
            )
          : const Icon(Icons.add_circle_outline,
              color: AppColors.textTertiary);
    } else if (widget.mode == PickerMode.manage) {
      trailing = _showHidden
          ? TextButton(
              onPressed: () => state.restoreExercise(d.name),
              child: const Text('Einblenden',
                  style: TextStyle(color: AppColors.aura)),
            )
          : PopupMenuButton<String>(
              icon: const Icon(Icons.more_vert,
                  size: 20, color: AppColors.textTertiary),
              onSelected: (v) => _menu(state, d, v),
              itemBuilder: (_) => [
                const PopupMenuItem(value: 'edit', child: Text('Bearbeiten')),
                PopupMenuItem(
                    value: 'remove',
                    child: Text(d.isCustom && count == 0
                        ? 'Löschen'
                        : 'Aus Bibliothek entfernen')),
              ],
            );
    }

    return ListTile(
      onTap: () => _tap(d),
      selected: isSelected,
      selectedTileColor: AppColors.surface,
      title: Text(d.name,
          style: const TextStyle(fontSize: 14, color: AppColors.textPrimary)),
      subtitle: Text('$sub\n$meta',
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontSize: 11, color: AppColors.textTertiary)),
      isThreeLine: true,
      dense: true,
      trailing: trailing,
    );
  }

  Future<void> _menu(AppState state, ExerciseDefinition d, String v) async {
    if (v == 'edit') {
      await showExerciseEditor(context, existing: d);
      return;
    }
    final count = state.sessionCountFor(d.name);
    final ok = await confirmDialog(
      context,
      title: '„${d.name}“ entfernen?',
      message: count > 0
          ? 'Die Übung verschwindet aus der Auswahl. Deine Historie '
              '($count Trainings) bleibt erhalten; über das Auge-Symbol kannst '
              'du sie wieder einblenden.'
          : 'Die Übung verschwindet aus der Auswahl.',
      confirm: 'Entfernen',
      destructive: true,
    );
    if (ok) state.removeExercise(d.name);
  }
}
