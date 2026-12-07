import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/models.dart';
import '../services/app_state.dart';
import '../theme/app_theme.dart';
import 'common.dart';

/// Ziel einer Uebung im Trainingstag einstellen: Saetze, Wdh-Bereich (bzw.
/// Sekunden), Pause und Notiz. Liefert das geaenderte Template oder null.
Future<ExerciseTemplate?> showPlanEntrySheet(
    BuildContext context, ExerciseTemplate entry) {
  return showModalBottomSheet<ExerciseTemplate>(
    context: context,
    isScrollControlled: true,
    backgroundColor: AppColors.surface,
    shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(18))),
    builder: (_) => _PlanEntrySheet(entry: entry),
  );
}

class _PlanEntrySheet extends StatefulWidget {
  final ExerciseTemplate entry;
  const _PlanEntrySheet({required this.entry});

  @override
  State<_PlanEntrySheet> createState() => _PlanEntrySheetState();
}

class _PlanEntrySheetState extends State<_PlanEntrySheet> {
  late int _sets = widget.entry.targetSets;
  late int _min = widget.entry.repMin;
  late int _max = widget.entry.repMax;
  late int? _rest = widget.entry.restSeconds;
  late final TextEditingController _note =
      TextEditingController(text: widget.entry.note ?? '');

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = context.read<AppState>();
    final isDuration = state.kindOf(widget.entry.name) == ExerciseKind.duration;
    final unit = isDuration ? 'Sek' : 'Wdh';
    final step = isDuration ? 5 : 1;
    final maxVal = isDuration ? 600 : 50;
    final defaultRest = state.defaultRestForName(widget.entry.name);

    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 18, 20, 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(widget.entry.name,
                  style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                      color: AppColors.textPrimary)),
              const SizedBox(height: 14),
              _stepper('Arbeitssätze', _sets, 1, 10, 1,
                  (v) => setState(() => _sets = v)),
              _stepper('Min $unit', _min, step, maxVal, step, (v) {
                setState(() {
                  _min = v;
                  if (_max < _min) _max = _min;
                });
              }),
              _stepper('Max $unit', _max, step, maxVal, step, (v) {
                setState(() {
                  _max = v;
                  if (_min > _max) _min = _max;
                });
              }),
              const Divider(color: AppColors.border, height: 24),
              InkWell(
                onTap: () async {
                  final c = await showRestPicker(context,
                      title: 'PAUSE ZWISCHEN DEN SÄTZEN',
                      subtitle: widget.entry.name,
                      current: _rest ?? defaultRest,
                      allowReset: true);
                  if (c != null) setState(() => _rest = c.seconds);
                },
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Row(
                    children: [
                      const Icon(Icons.timer_outlined,
                          size: 18, color: AppColors.streak),
                      const SizedBox(width: 10),
                      const Expanded(
                        child: Text('Pause',
                            style: TextStyle(
                                fontSize: 14, color: AppColors.textSecondary)),
                      ),
                      Text(
                          _rest == null
                              ? 'Standard (${fmtRest(defaultRest)})'
                              : fmtRest(_rest!),
                          style: const TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                              color: AppColors.textPrimary)),
                      const SizedBox(width: 4),
                      const Icon(Icons.chevron_right,
                          color: AppColors.textTertiary),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: _note,
                maxLines: 2,
                minLines: 1,
                style: const TextStyle(
                    fontSize: 13, color: AppColors.textPrimary),
                decoration: const InputDecoration(
                  labelText: 'Notiz (z.B. Sitzhöhe, Griff, Technik)',
                  labelStyle: TextStyle(color: AppColors.textTertiary),
                  enabledBorder: UnderlineInputBorder(
                      borderSide: BorderSide(color: AppColors.border)),
                  focusedBorder: UnderlineInputBorder(
                      borderSide: BorderSide(color: AppColors.aura)),
                ),
              ),
              const SizedBox(height: 18),
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.aura,
                    foregroundColor: AppColors.bg,
                    padding: const EdgeInsets.symmetric(vertical: 12),
                  ),
                  onPressed: () => Navigator.of(context).pop(ExerciseTemplate(
                    name: widget.entry.name,
                    muscle: widget.entry.muscle,
                    targetSets: _sets,
                    repMin: _min,
                    repMax: _max,
                    restSeconds: _rest,
                    note: _note.text.trim().isEmpty ? null : _note.text.trim(),
                  )),
                  child: const Text('Übernehmen',
                      style: TextStyle(fontWeight: FontWeight.w600)),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _stepper(String label, int value, int min, int max, int step,
      ValueChanged<int> onChanged) {
    return Row(
      children: [
        Expanded(
          child: Text(label,
              style: const TextStyle(
                  fontSize: 14, color: AppColors.textSecondary)),
        ),
        IconButton(
          visualDensity: VisualDensity.compact,
          icon: const Icon(Icons.remove_circle_outline,
              color: AppColors.textSecondary),
          onPressed: value - step >= min ? () => onChanged(value - step) : null,
        ),
        SizedBox(
          width: 40,
          child: Text('$value',
              textAlign: TextAlign.center,
              style: const TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w600,
                  color: AppColors.textPrimary)),
        ),
        IconButton(
          visualDensity: VisualDensity.compact,
          icon: const Icon(Icons.add_circle_outline,
              color: AppColors.textSecondary),
          onPressed: value + step <= max ? () => onChanged(value + step) : null,
        ),
      ],
    );
  }
}
