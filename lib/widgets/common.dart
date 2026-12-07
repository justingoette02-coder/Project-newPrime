import 'package:flutter/material.dart';

import '../models/models.dart';
import '../services/gamification.dart';
import '../theme/app_theme.dart';

String fmtKg(double v) =>
    v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toStringAsFixed(1);

String fmtRest(int seconds) {
  final m = seconds ~/ 60;
  final s = seconds % 60;
  if (m == 0) return '${s}s';
  return '$m:${s.toString().padLeft(2, '0')}';
}

String fmtDate(DateTime d) =>
    '${d.day.toString().padLeft(2, '0')}.${d.month.toString().padLeft(2, '0')}.${d.year}';

/// "8–12 Wdh" bzw. "30–60 s" je nach Uebungsart.
String targetLabel(ExerciseTemplate t, ExerciseKind kind) {
  final unit = kind == ExerciseKind.duration ? 's' : '';
  final range =
      t.repMin == t.repMax ? '${t.repMin}$unit' : '${t.repMin}–${t.repMax}$unit';
  return '${t.targetSets} × $range';
}

/// Kurzform eines abgeschlossenen Satzes ("35 kg × 10", "60 s", "12 Wdh").
String setLabel(CompletedSet s) {
  if ((s.durationSeconds ?? 0) > 0) {
    return s.weight > 0
        ? '${fmtKg(s.weight)} kg · ${s.durationSeconds} s'
        : '${s.durationSeconds} s';
  }
  if (s.weight <= 0) return '${s.reps} Wdh';
  return '${fmtKg(s.weight)} × ${s.reps}';
}

Future<bool> confirmDialog(
  BuildContext context, {
  required String title,
  required String message,
  String confirm = 'OK',
  bool destructive = false,
}) async {
  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      backgroundColor: AppColors.surface,
      title: Text(title,
          style: const TextStyle(fontSize: 16, color: AppColors.textPrimary)),
      content: Text(message,
          style: const TextStyle(fontSize: 14, color: AppColors.textSecondary)),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx, false),
          child: const Text('Abbrechen',
              style: TextStyle(color: AppColors.textSecondary)),
        ),
        TextButton(
          onPressed: () => Navigator.pop(ctx, true),
          child: Text(confirm,
              style: TextStyle(
                  color: destructive ? AppColors.danger : AppColors.aura,
                  fontWeight: FontWeight.w600)),
        ),
      ],
    ),
  );
  return ok == true;
}

Future<String?> textInputDialog(
  BuildContext context, {
  required String title,
  String initial = '',
  String hint = '',
  int maxLines = 1,
}) {
  final c = TextEditingController(text: initial);
  return showDialog<String>(
    context: context,
    builder: (ctx) => AlertDialog(
      backgroundColor: AppColors.surface,
      title: Text(title,
          style: const TextStyle(fontSize: 15, color: AppColors.textPrimary)),
      content: TextField(
        controller: c,
        autofocus: true,
        maxLines: maxLines,
        style: const TextStyle(color: AppColors.textPrimary),
        decoration: InputDecoration(
          hintText: hint,
          hintStyle: const TextStyle(color: AppColors.textTertiary),
          enabledBorder: const UnderlineInputBorder(
              borderSide: BorderSide(color: AppColors.border)),
          focusedBorder: const UnderlineInputBorder(
              borderSide: BorderSide(color: AppColors.aura)),
        ),
        onSubmitted: maxLines == 1 ? (v) => Navigator.pop(ctx, v.trim()) : null,
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx),
          child: const Text('Abbrechen',
              style: TextStyle(color: AppColors.textSecondary)),
        ),
        TextButton(
          onPressed: () => Navigator.pop(ctx, c.text.trim()),
          child: const Text('OK', style: TextStyle(color: AppColors.aura)),
        ),
      ],
    ),
  );
}

/// Ergebnis der Pausen-Auswahl.
class RestChoice {
  final int? seconds; // null = auf Standard zuruecksetzen
  final bool saveAsDefault;
  const RestChoice(this.seconds, {this.saveAsDefault = false});
}

/// BottomSheet zur Auswahl einer Pausenzeit (Presets + Feinjustierung).
Future<RestChoice?> showRestPicker(
  BuildContext context, {
  required String title,
  required int current,
  String? subtitle,
  bool allowReset = false,
  bool offerSaveDefault = false,
}) {
  return showModalBottomSheet<RestChoice>(
    context: context,
    backgroundColor: AppColors.surface,
    shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(18))),
    builder: (ctx) {
      var value = current;
      var saveDefault = false;
      return StatefulBuilder(builder: (ctx, setS) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 18, 20, 12),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: AppTheme.label),
                if (subtitle != null) ...[
                  const SizedBox(height: 4),
                  Text(subtitle,
                      style: const TextStyle(
                          fontSize: 13, color: AppColors.textSecondary)),
                ],
                const SizedBox(height: 14),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    IconButton.filledTonal(
                      onPressed:
                          value > 15 ? () => setS(() => value -= 15) : null,
                      icon: const Icon(Icons.remove),
                    ),
                    SizedBox(
                      width: 110,
                      child: Text(fmtRest(value),
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                              fontSize: 32,
                              fontWeight: FontWeight.w600,
                              color: AppColors.textPrimary)),
                    ),
                    IconButton.filledTonal(
                      onPressed:
                          value < 900 ? () => setS(() => value += 15) : null,
                      icon: const Icon(Icons.add),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final p in RestDefaults.presets)
                      ChoiceChip(
                        label: Text(fmtRest(p)),
                        selected: value == p,
                        onSelected: (_) => setS(() => value = p),
                      ),
                  ],
                ),
                if (offerSaveDefault) ...[
                  const SizedBox(height: 8),
                  CheckboxListTile(
                    contentPadding: EdgeInsets.zero,
                    dense: true,
                    value: saveDefault,
                    onChanged: (v) => setS(() => saveDefault = v ?? false),
                    title: const Text('Als Standard für diese Übung merken',
                        style: TextStyle(
                            fontSize: 13, color: AppColors.textSecondary)),
                  ),
                ],
                const SizedBox(height: 8),
                Row(
                  children: [
                    if (allowReset)
                      TextButton(
                        onPressed: () =>
                            Navigator.pop(ctx, const RestChoice(null)),
                        child: const Text('Standard',
                            style: TextStyle(color: AppColors.textSecondary)),
                      ),
                    const Spacer(),
                    FilledButton(
                      style: FilledButton.styleFrom(
                          backgroundColor: AppColors.aura,
                          foregroundColor: AppColors.bg),
                      onPressed: () => Navigator.pop(
                          ctx, RestChoice(value, saveAsDefault: saveDefault)),
                      child: const Text('Übernehmen'),
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      });
    },
  );
}

/// Kleines farbiges Muskel-Label.
class MuscleTag extends StatelessWidget {
  final MuscleGroup muscle;
  final bool primary;
  const MuscleTag(this.muscle, {super.key, this.primary = true});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: primary ? AppColors.surfaceAlt : Colors.transparent,
        borderRadius: BorderRadius.circular(4),
        border: Border.all(
            color: primary ? AppColors.borderAura : AppColors.border),
      ),
      child: Text(muscle.label,
          style: TextStyle(
              fontSize: 10,
              color: primary ? AppColors.aura : AppColors.textTertiary)),
    );
  }
}

/// Abschnitts-Ueberschrift.
class SectionLabel extends StatelessWidget {
  final String text;
  final Widget? trailing;
  const SectionLabel(this.text, {super.key, this.trailing});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        children: [
          Text(text, style: AppTheme.label),
          const Spacer(),
          if (trailing != null) trailing!,
        ],
      ),
    );
  }
}
