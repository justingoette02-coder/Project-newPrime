import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../models/models.dart';
import '../theme/app_theme.dart';
import 'common.dart';

/// Eine Zeile zum Loggen eines Satzes:
/// [Satz/Typ] [Vorher] [kg] [Wdh|Sek] [✓]
/// Tipp auf die Satznummer: Typ aendern (Aufwaermen/Drop/Versagen) oder
/// loeschen. Nach links wischen loescht ebenfalls. Details (RPE, Tempo,
/// Notiz) ueber das Notiz-Symbol.
class SetRow extends StatefulWidget {
  final int displayNumber;
  final SetEntry set;
  final ExerciseKind kind;
  final void Function({
    double? weight,
    int? reps,
    int? durationSeconds,
    double? rpe,
    String? tempo,
    String? note,
    bool clearWeight,
    bool clearReps,
    bool clearRpe,
  }) onChanged;
  final VoidCallback onToggleDone;
  final ValueChanged<SetType> onTypeChanged;
  final VoidCallback onDelete;

  const SetRow({
    super.key,
    required this.displayNumber,
    required this.set,
    required this.kind,
    required this.onChanged,
    required this.onToggleDone,
    required this.onTypeChanged,
    required this.onDelete,
  });

  @override
  State<SetRow> createState() => _SetRowState();
}

class _SetRowState extends State<SetRow> {
  late final TextEditingController _weight;
  late final TextEditingController _reps;
  late final TextEditingController _rpe;
  late final TextEditingController _tempo;
  late final TextEditingController _note;
  final _weightFocus = FocusNode();
  final _repsFocus = FocusNode();
  bool _expanded = false;

  bool get _isDuration => widget.kind == ExerciseKind.duration;

  @override
  void initState() {
    super.initState();
    final s = widget.set;
    _weight = TextEditingController(text: _weightText(s));
    _reps = TextEditingController(text: _repsText(s));
    _rpe = TextEditingController(text: s.rpe != null ? fmtKg(s.rpe!) : '');
    _tempo = TextEditingController(text: s.tempo ?? '');
    _note = TextEditingController(text: s.note ?? '');
    _expanded = (s.note?.isNotEmpty ?? false) ||
        (s.tempo?.isNotEmpty ?? false) ||
        s.rpe != null;
  }

  String _weightText(SetEntry s) => s.weight != null ? fmtKg(s.weight!) : '';
  String _repsText(SetEntry s) => _isDuration
      ? (s.durationSeconds?.toString() ?? '')
      : (s.reps?.toString() ?? '');

  @override
  void didUpdateWidget(covariant SetRow old) {
    super.didUpdateWidget(old);
    // Werte, die von aussen gesetzt wurden (z.B. beim Abhaken mit den
    // Vorher-Werten gefuellt), in die Felder uebernehmen.
    if (!_weightFocus.hasFocus) {
      final t = _weightText(widget.set);
      if (double.tryParse(_weight.text.replaceAll(',', '.')) !=
          widget.set.weight) {
        _weight.text = t;
      }
    }
    if (!_repsFocus.hasFocus) {
      final t = _repsText(widget.set);
      if (_reps.text != t) _reps.text = t;
    }
  }

  @override
  void dispose() {
    _weight.dispose();
    _reps.dispose();
    _rpe.dispose();
    _tempo.dispose();
    _note.dispose();
    _weightFocus.dispose();
    _repsFocus.dispose();
    super.dispose();
  }

  Color get _typeColor {
    switch (widget.set.type) {
      case SetType.warmup:
        return AppColors.streak;
      case SetType.dropset:
        return AppColors.auraBlue;
      case SetType.failure:
        return AppColors.danger;
      case SetType.normal:
        return AppColors.textSecondary;
    }
  }

  Future<void> _typeMenu(BuildContext context) async {
    final box = context.findRenderObject() as RenderBox;
    final pos = box.localToGlobal(Offset.zero);
    final choice = await showMenu<String>(
      context: context,
      color: AppColors.surfaceAlt,
      position: RelativeRect.fromLTRB(pos.dx, pos.dy + 30, pos.dx + 200, 0),
      items: [
        for (final t in SetType.values)
          PopupMenuItem(
            value: t.name,
            child: Row(children: [
              SizedBox(
                width: 22,
                child: Text(t == SetType.normal ? '1' : t.short,
                    style: const TextStyle(fontWeight: FontWeight.w700)),
              ),
              Text(t.label),
              if (t == widget.set.type) ...[
                const Spacer(),
                const Icon(Icons.check, size: 16, color: AppColors.aura),
              ],
            ]),
          ),
        const PopupMenuDivider(),
        const PopupMenuItem(
          value: 'delete',
          child: Row(children: [
            Icon(Icons.delete_outline, size: 18, color: AppColors.danger),
            SizedBox(width: 8),
            Text('Satz löschen', style: TextStyle(color: AppColors.danger)),
          ]),
        ),
      ],
    );
    if (choice == null) return;
    if (choice == 'delete') {
      widget.onDelete();
    } else {
      widget.onTypeChanged(SetType.values.byName(choice));
    }
  }

  String get _prevLabel {
    final s = widget.set;
    if (s.prevWeight == null && s.prevReps == null) return '–';
    if (_isDuration) return '${s.prevReps ?? 0}';
    final w = s.prevWeight ?? 0;
    if (w <= 0) return '${s.prevReps ?? '-'}';
    return '${fmtKg(w)}×${s.prevReps ?? '-'}';
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.set;
    final done = s.done;
    final accent = s.isWarmup ? AppColors.streak : AppColors.aura;
    final weightHint = switch (widget.kind) {
      ExerciseKind.repsOnly => '+kg',
      _ => 'kg',
    };

    return Dismissible(
      key: ObjectKey(s),
      direction: DismissDirection.endToStart,
      background: Container(
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.only(right: 16),
        decoration: BoxDecoration(
          color: AppColors.danger.withValues(alpha: 0.25),
          borderRadius: BorderRadius.circular(10),
        ),
        child: const Icon(Icons.delete_outline, color: AppColors.danger),
      ),
      onDismissed: (_) => widget.onDelete(),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        margin: const EdgeInsets.only(bottom: 6),
        decoration: BoxDecoration(
          color: done ? accent.withValues(alpha: 0.12) : AppColors.surfaceAlt,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
              color: done ? accent.withValues(alpha: 0.6) : AppColors.border),
        ),
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
              child: Row(
                children: [
                  Builder(
                    builder: (ctx) => InkWell(
                      borderRadius: BorderRadius.circular(6),
                      onTap: () => _typeMenu(ctx),
                      child: SizedBox(
                        width: 34,
                        height: 40,
                        child: Center(
                          child: Text(
                            s.type == SetType.normal
                                ? '${widget.displayNumber}'
                                : s.type.short,
                            style: TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w700,
                                color: _typeColor),
                          ),
                        ),
                      ),
                    ),
                  ),
                  SizedBox(
                    width: 62,
                    child: Text(_prevLabel,
                        textAlign: TextAlign.center,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                            fontSize: 12, color: AppColors.textTertiary)),
                  ),
                  _field(_weight, _weightFocus, weightHint, (v) {
                    final parsed = double.tryParse(v.replaceAll(',', '.'));
                    widget.onChanged(
                        weight: parsed, clearWeight: v.trim().isEmpty);
                  }, placeholder: s.prevWeight != null && s.prevWeight! > 0
                      ? fmtKg(s.prevWeight!)
                      : null),
                  _field(_reps, _repsFocus, _isDuration ? 'Sek' : 'Wdh', (v) {
                    final parsed = int.tryParse(v);
                    if (_isDuration) {
                      widget.onChanged(durationSeconds: parsed ?? 0);
                    } else {
                      widget.onChanged(
                          reps: parsed, clearReps: v.trim().isEmpty);
                    }
                  }, integer: true, placeholder: s.prevReps?.toString()),
                  InkWell(
                    onTap: () => setState(() => _expanded = !_expanded),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                      child: Icon(Icons.notes,
                          size: 17,
                          color: _expanded
                              ? AppColors.aura
                              : AppColors.textTertiary),
                    ),
                  ),
                  IconButton(
                    visualDensity: VisualDensity.compact,
                    tooltip: done ? 'Satz offen' : 'Satz erledigt',
                    icon: Icon(
                      done ? Icons.check_circle : Icons.check_circle_outline,
                      color: done ? accent : AppColors.textTertiary,
                      size: 28,
                    ),
                    onPressed: () {
                      FocusScope.of(context).unfocus();
                      widget.onToggleDone();
                    },
                  ),
                ],
              ),
            ),
            if (_expanded)
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    SizedBox(
                      width: 56,
                      child: _detail(_rpe, 'RPE', (v) {
                        final p = double.tryParse(v.replaceAll(',', '.'));
                        widget.onChanged(
                            rpe: p?.clamp(1, 10).toDouble(),
                            clearRpe: v.trim().isEmpty);
                      }, numeric: true),
                    ),
                    const SizedBox(width: 10),
                    SizedBox(
                      width: 70,
                      child: _detail(
                          _tempo, 'Tempo', (v) => widget.onChanged(tempo: v)),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _detail(
                          _note, 'Notiz', (v) => widget.onChanged(note: v)),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _field(TextEditingController c, FocusNode focus, String hint,
      ValueChanged<String> onChanged,
      {bool integer = false, String? placeholder}) {
    return Expanded(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 3),
        child: TextField(
          controller: c,
          focusNode: focus,
          onChanged: onChanged,
          keyboardType: TextInputType.numberWithOptions(decimal: !integer),
          inputFormatters: [
            FilteringTextInputFormatter.allow(
                integer ? RegExp(r'[0-9]') : RegExp(r'[0-9.,]')),
          ],
          textAlign: TextAlign.center,
          style: const TextStyle(
              fontSize: 16,
              color: AppColors.textPrimary,
              fontWeight: FontWeight.w600),
          decoration: InputDecoration(
            isDense: true,
            hintText: placeholder ?? hint,
            hintStyle: const TextStyle(
                fontSize: 14, color: AppColors.textTertiary),
            contentPadding: const EdgeInsets.symmetric(vertical: 9),
            filled: true,
            fillColor: AppColors.bg.withValues(alpha: 0.4),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(7),
              borderSide: BorderSide.none,
            ),
          ),
        ),
      ),
    );
  }

  Widget _detail(TextEditingController c, String hint,
      ValueChanged<String> onChanged,
      {bool numeric = false}) {
    return TextField(
      controller: c,
      onChanged: onChanged,
      keyboardType: numeric
          ? const TextInputType.numberWithOptions(decimal: true)
          : TextInputType.text,
      style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
      decoration: InputDecoration(
        isDense: true,
        labelText: hint,
        labelStyle: const TextStyle(fontSize: 11, color: AppColors.textTertiary),
        contentPadding: const EdgeInsets.symmetric(vertical: 6),
        enabledBorder: const UnderlineInputBorder(
            borderSide: BorderSide(color: AppColors.border)),
        focusedBorder: const UnderlineInputBorder(
            borderSide: BorderSide(color: AppColors.aura)),
      ),
    );
  }
}
