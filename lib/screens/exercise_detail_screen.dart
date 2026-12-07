import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/models.dart';
import '../services/app_state.dart';
import '../theme/app_theme.dart';
import '../widgets/common.dart';
import '../widgets/exercise_editor_sheet.dart';

/// Uebungs-Profil: Muskeln, Rekorde, Verlauf des geschaetzten 1RM und alle
/// bisherigen Einheiten.
class ExerciseDetailScreen extends StatelessWidget {
  final String name;
  const ExerciseDetailScreen({super.key, required this.name});

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final def = state.definitionFor(name);
    final sessions = state.sessionsForExercise(name);
    final working = [
      for (final s in sessions) ...s.$2.where((x) => !x.isWarmup)
    ];
    final isDuration = def?.kind == ExerciseKind.duration;

    CompletedSet? best(double Function(CompletedSet) f) => working.isEmpty
        ? null
        : working.reduce((a, b) => f(b) > f(a) ? b : a);
    final bestE1rm = best((s) => s.estimated1RM);
    final heaviest = best((s) => s.weight);
    final bestVolume = best((s) => s.volume);
    final longest = best((s) => (s.durationSeconds ?? 0).toDouble());

    // e1RM-Verlauf (beste Einheit je Tag), aelteste zuerst.
    final points = <(DateTime, double)>[
      for (final s in sessions.reversed)
        if (s.$2.any((x) => !x.isWarmup && x.reps > 0))
          (
            s.$1,
            s.$2
                .where((x) => !x.isWarmup)
                .map((x) => x.estimated1RM)
                .reduce(math.max)
          ),
    ];

    return Scaffold(
      appBar: AppBar(
        title: Text(name,
            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
        actions: [
          if (def != null)
            IconButton(
              tooltip: 'Bearbeiten',
              icon: const Icon(Icons.edit_outlined, size: 20),
              onPressed: () async {
                final newName = await showExerciseEditor(context, existing: def);
                if (newName != null && newName != name && context.mounted) {
                  Navigator.of(context).pushReplacement(MaterialPageRoute(
                      builder: (_) => ExerciseDetailScreen(name: newName)));
                }
              },
            ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
        children: [
          if (def != null)
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                MuscleTag(def.primary),
                for (final m in def.secondary) MuscleTag(m, primary: false),
                Text('  ${def.equipment.label} · ${def.kind.label}',
                    style: const TextStyle(
                        fontSize: 11, color: AppColors.textTertiary)),
              ],
            ),
          const SizedBox(height: 10),
          InkWell(
            borderRadius: BorderRadius.circular(8),
            onTap: () async {
              final c = await showRestPicker(context,
                  title: 'STANDARD-PAUSE',
                  subtitle: name,
                  current: state.defaultRestForName(name));
              if (c?.seconds != null) {
                state.setRestOverride(name, c!.seconds!);
              }
            },
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Row(
                children: [
                  const Icon(Icons.timer_outlined,
                      size: 16, color: AppColors.streak),
                  const SizedBox(width: 6),
                  Text('Standard-Pause ${fmtRest(state.defaultRestForName(name))}',
                      style: const TextStyle(
                          fontSize: 13, color: AppColors.textSecondary)),
                  const SizedBox(width: 6),
                  const Icon(Icons.edit,
                      size: 12, color: AppColors.textTertiary),
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),
          if (sessions.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 24),
              child: Text('Noch nicht trainiert.',
                  style: TextStyle(color: AppColors.textSecondary)),
            )
          else ...[
            Row(
              children: [
                if (isDuration)
                  _stat('LÄNGSTER SATZ',
                      '${longest?.durationSeconds ?? 0} s', null)
                else ...[
                  _stat('BESTES e1RM',
                      bestE1rm == null ? '–' : '${fmtKg(bestE1rm.estimated1RM)} kg',
                      bestE1rm == null ? null : setLabel(bestE1rm)),
                  const SizedBox(width: 8),
                  _stat('MAX GEWICHT',
                      heaviest == null ? '–' : '${fmtKg(heaviest.weight)} kg',
                      heaviest == null ? null : setLabel(heaviest)),
                ],
                const SizedBox(width: 8),
                _stat('EINHEITEN', '${sessions.length}',
                    isDuration || bestVolume == null
                        ? null
                        : 'Bester Satz ${fmtKg(bestVolume.volume)} kg'),
              ],
            ),
            if (points.length >= 2) ...[
              const SizedBox(height: 18),
              const SectionLabel('VERLAUF · GESCHÄTZTES 1RM'),
              Container(
                height: 150,
                padding: const EdgeInsets.fromLTRB(8, 12, 8, 8),
                decoration: BoxDecoration(
                  color: AppColors.surface,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: AppColors.border),
                ),
                child: CustomPaint(
                  painter: _LineChartPainter(points),
                  child: const SizedBox.expand(),
                ),
              ),
            ],
            const SizedBox(height: 18),
            const SectionLabel('ALLE EINHEITEN'),
            for (final s in sessions) _sessionCard(s.$1, s.$2),
          ],
        ],
      ),
    );
  }

  Widget _stat(String label, String value, String? sub) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: AppColors.border),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label, style: AppTheme.label.copyWith(fontSize: 9)),
            const SizedBox(height: 4),
            Text(value,
                style: const TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w600,
                    color: AppColors.textPrimary)),
            if (sub != null)
              Text(sub,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                      fontSize: 10, color: AppColors.textTertiary)),
          ],
        ),
      ),
    );
  }

  Widget _sessionCard(DateTime date, List<CompletedSet> sets) {
    final notes = sets
        .map((s) => s.note)
        .whereType<String>()
        .where((n) => n.isNotEmpty)
        .toSet();
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(fmtDate(date),
              style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: AppColors.textSecondary)),
          const SizedBox(height: 4),
          Wrap(
            spacing: 10,
            runSpacing: 2,
            children: [
              for (final s in sets)
                Text(
                    '${s.type.short.isEmpty ? '' : '${s.type.short} '}${setLabel(s)}'
                    '${s.rpe != null ? ' @${fmtKg(s.rpe!)}' : ''}',
                    style: TextStyle(
                        fontSize: 13,
                        color: s.isWarmup
                            ? AppColors.textTertiary
                            : AppColors.textPrimary)),
            ],
          ),
          if (notes.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(notes.join(' · '),
                style: const TextStyle(
                    fontSize: 11,
                    fontStyle: FontStyle.italic,
                    color: AppColors.textTertiary)),
          ],
        ],
      ),
    );
  }
}

class _LineChartPainter extends CustomPainter {
  final List<(DateTime, double)> points;
  _LineChartPainter(this.points);

  @override
  void paint(Canvas canvas, Size size) {
    final values = points.map((p) => p.$2).toList();
    final minV = values.reduce(math.min);
    final maxV = values.reduce(math.max);
    final span = (maxV - minV).abs() < 1 ? 1.0 : maxV - minV;
    const labelW = 34.0;
    final w = size.width - labelW;
    final h = size.height - 14;

    final grid = Paint()
      ..color = AppColors.border
      ..strokeWidth = 1;
    final tp = TextPainter(textDirection: TextDirection.ltr);
    for (final f in [0.0, 0.5, 1.0]) {
      final y = h - f * h;
      canvas.drawLine(Offset(labelW, y), Offset(size.width, y), grid);
      tp.text = TextSpan(
          text: fmtKg(minV + f * span),
          style: const TextStyle(fontSize: 9, color: AppColors.textTertiary));
      tp.layout();
      tp.paint(canvas, Offset(0, y - tp.height / 2));
    }

    Offset at(int i) => Offset(
          labelW + (points.length == 1 ? w / 2 : i * w / (points.length - 1)),
          h - (values[i] - minV) / span * h,
        );

    final path = Path()..moveTo(at(0).dx, at(0).dy);
    for (int i = 1; i < points.length; i++) {
      path.lineTo(at(i).dx, at(i).dy);
    }
    canvas.drawPath(
        path,
        Paint()
          ..color = AppColors.aura
          ..strokeWidth = 2
          ..style = PaintingStyle.stroke);
    final dot = Paint()..color = AppColors.auraSoft;
    for (int i = 0; i < points.length; i++) {
      canvas.drawCircle(at(i), points.length > 40 ? 1.5 : 2.5, dot);
    }
    for (final i in {0, points.length - 1}) {
      tp.text = TextSpan(
          text: fmtDate(points[i].$1).substring(0, 6) +
              points[i].$1.year.toString().substring(2),
          style: const TextStyle(fontSize: 9, color: AppColors.textTertiary));
      tp.layout();
      final x = (at(i).dx - (i == 0 ? 0 : tp.width)).clamp(labelW, size.width);
      tp.paint(canvas, Offset(x, size.height - tp.height));
    }
  }

  @override
  bool shouldRepaint(covariant _LineChartPainter old) => old.points != points;
}
