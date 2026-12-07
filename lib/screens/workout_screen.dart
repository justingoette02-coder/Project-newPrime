import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/models.dart';
import '../services/app_state.dart';
import '../theme/app_theme.dart';
import '../widgets/aura_orb.dart';
import '../widgets/common.dart';
import '../widgets/set_row.dart';
import 'exercise_detail_screen.dart';
import 'exercise_picker_screen.dart';

/// Laufendes Training. Alles ist waehrenddessen anpassbar: Uebungen und
/// Saetze hinzufuegen/entfernen/tauschen/sortieren, Pause je Uebung und je
/// Satz. Zurueck-Navigation beendet das Training NICHT (laeuft weiter, siehe
/// Banner auf der Startseite).
class WorkoutScreen extends StatefulWidget {
  const WorkoutScreen({super.key});

  @override
  State<WorkoutScreen> createState() => _WorkoutScreenState();
}

class _WorkoutScreenState extends State<WorkoutScreen> {
  Timer? _ticker;
  bool _finishing = false;

  @override
  void initState() {
    super.initState();
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      context.read<AppState>().tick();
      setState(() {}); // Laufzeit + Pausen-Countdown
    });
  }

  @override
  void dispose() {
    _ticker?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final w = state.activeWorkout;

    if (w == null) {
      return Scaffold(
        appBar: AppBar(),
        body: const Center(
            child: Text('Kein laufendes Training',
                style: TextStyle(color: AppColors.textSecondary))),
      );
    }

    final elapsed = DateTime.now().difference(w.startedAt);
    return Scaffold(
      appBar: AppBar(
        titleSpacing: 0,
        title: InkWell(
          onTap: () async {
            final n = await textInputDialog(context,
                title: 'Training umbenennen', initial: w.name);
            if (n != null) state.renameActiveWorkout(n);
          },
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(w.name,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                      fontSize: 16, fontWeight: FontWeight.w600)),
              Row(children: [
                const _LiveDot(),
                const SizedBox(width: 6),
                Text(
                    'LÄUFT  ${AppState.formatDuration(elapsed)}  ·  '
                    '${w.doneSets}/${w.totalSets} Sätze',
                    style: const TextStyle(
                        fontSize: 11,
                        letterSpacing: 0.5,
                        color: AppColors.streak,
                        fontWeight: FontWeight.w600)),
              ]),
            ],
          ),
        ),
        actions: [
          PopupMenuButton<String>(
            icon: const Icon(Icons.more_vert),
            onSelected: (a) async {
              if (a == 'note') {
                final n = await textInputDialog(context,
                    title: 'Notiz zum Training',
                    initial: w.note ?? '',
                    maxLines: 3);
                if (n != null) state.setWorkoutNote(n);
              } else if (a == 'discard') {
                await _discard(context, state);
              }
            },
            itemBuilder: (_) => const [
              PopupMenuItem(value: 'note', child: Text('Notiz zum Training')),
              PopupMenuItem(
                  value: 'discard',
                  child: Text('Training verwerfen',
                      style: TextStyle(color: AppColors.danger))),
            ],
          ),
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: FilledButton(
              style: FilledButton.styleFrom(
                  backgroundColor: AppColors.aura,
                  foregroundColor: AppColors.bg,
                  visualDensity: VisualDensity.compact),
              onPressed: _finishing ? null : () => _finish(context, state),
              child: const Text('Beenden',
                  style: TextStyle(fontWeight: FontWeight.w600)),
            ),
          ),
        ],
      ),
      body: Column(
        children: [
          if (state.settings.notifications &&
              state.platform.notificationsSupported &&
              state.platform.notificationPermission == 'default')
            _notificationBanner(state),
          Expanded(
            child: ListView.builder(
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 24),
              itemCount: w.exercises.length + 1,
              itemBuilder: (context, ei) {
                if (ei == w.exercises.length) return _footer(context, state);
                return _exerciseCard(context, state, ei, w.exercises[ei]);
              },
            ),
          ),
          if (state.isResting) _restBar(context, state),
        ],
      ),
    );
  }

  Widget _notificationBanner(AppState state) {
    return Container(
      margin: const EdgeInsets.fromLTRB(12, 4, 12, 0),
      padding: const EdgeInsets.fromLTRB(12, 6, 6, 6),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AppColors.borderAura),
      ),
      child: Row(
        children: [
          const Icon(Icons.notifications_active_outlined,
              size: 18, color: AppColors.aura),
          const SizedBox(width: 8),
          const Expanded(
            child: Text(
                'Benachrichtigung erlauben — dann siehst du das laufende '
                'Training und das Pausenende auch außerhalb der App.',
                style: TextStyle(fontSize: 12, color: AppColors.textSecondary)),
          ),
          TextButton(
            onPressed: () => state.requestNotificationPermission(),
            child: const Text('Erlauben',
                style: TextStyle(color: AppColors.aura)),
          ),
        ],
      ),
    );
  }

  Widget _exerciseCard(
      BuildContext context, AppState state, int ei, ExerciseInstance ex) {
    final def = state.definitionFor(ex.name);
    final kind = def?.kind ?? ExerciseKind.weightReps;
    final suggestion = state.suggestionFor(ex.template);
    final rest = state.restFor(ex.template);
    final count = state.activeWorkout!.exercises.length;
    int working = 0;

    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.fromLTRB(12, 8, 8, 8),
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
                  onTap: () => Navigator.of(context).push(MaterialPageRoute(
                      builder: (_) => ExerciseDetailScreen(name: ex.name))),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: Text(ex.name,
                        style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w600,
                            color: AppColors.aura)),
                  ),
                ),
              ),
              PopupMenuButton<String>(
                icon: const Icon(Icons.more_vert,
                    size: 20, color: AppColors.textSecondary),
                onSelected: (a) => _exerciseMenu(context, state, ei, ex, a),
                itemBuilder: (_) => [
                  const PopupMenuItem(
                      value: 'rest', child: Text('Pausentimer einstellen')),
                  const PopupMenuItem(value: 'note', child: Text('Notiz')),
                  const PopupMenuItem(value: 'swap', child: Text('Übung tauschen')),
                  if (ei > 0)
                    const PopupMenuItem(value: 'up', child: Text('Nach oben')),
                  if (ei < count - 1)
                    const PopupMenuItem(value: 'down', child: Text('Nach unten')),
                  const PopupMenuItem(
                      value: 'remove',
                      child: Text('Übung entfernen',
                          style: TextStyle(color: AppColors.danger))),
                ],
              ),
            ],
          ),
          Wrap(
            spacing: 8,
            runSpacing: 4,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text('Ziel ${targetLabel(ex.template, kind)}',
                  style: const TextStyle(
                      fontSize: 12, color: AppColors.textTertiary)),
              _chip(
                icon: Icons.timer_outlined,
                label: 'Pause ${fmtRest(rest)}',
                onTap: () => _editExerciseRest(context, state, ei, ex),
              ),
            ],
          ),
          if (ex.template.note?.isNotEmpty ?? false) ...[
            const SizedBox(height: 4),
            Text('Plan: ${ex.template.note!}',
                style: const TextStyle(
                    fontSize: 11,
                    fontStyle: FontStyle.italic,
                    color: AppColors.textTertiary)),
          ],
          if (ex.note?.isNotEmpty ?? false) ...[
            const SizedBox(height: 4),
            Text(ex.note!,
                style: const TextStyle(
                    fontSize: 12,
                    fontStyle: FontStyle.italic,
                    color: AppColors.textSecondary)),
          ],
          if (suggestion != null) ...[
            const SizedBox(height: 6),
            Row(
              children: [
                const Icon(Icons.trending_up, size: 14, color: AppColors.streak),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(suggestion.hint,
                      style: const TextStyle(
                          fontSize: 12, color: AppColors.textSecondary)),
                ),
              ],
            ),
          ],
          const SizedBox(height: 8),
          _tableHeader(kind),
          ...List.generate(ex.sets.length, (si) {
            final set = ex.sets[si];
            if (!set.isWarmup) working++;
            final isLast = si == ex.sets.length - 1;
            return Column(
              key: ObjectKey(set),
              children: [
                SetRow(
                  displayNumber: working,
                  set: set,
                  kind: kind,
                  onChanged: ({
                    double? weight,
                    int? reps,
                    int? durationSeconds,
                    double? rpe,
                    String? tempo,
                    String? note,
                    bool clearWeight = false,
                    bool clearReps = false,
                    bool clearRpe = false,
                  }) =>
                      state.updateSet(ei, si,
                          weight: weight,
                          reps: reps,
                          durationSeconds: durationSeconds,
                          rpe: rpe,
                          tempo: tempo,
                          note: note,
                          clearWeight: clearWeight,
                          clearReps: clearReps,
                          clearRpe: clearRpe),
                  onToggleDone: () => state.toggleSetDone(ei, si),
                  onTypeChanged: (t) => state.updateSet(ei, si, type: t),
                  onDelete: () => state.removeSet(ei, si),
                ),
                if (!isLast) _setRestChip(context, state, ei, si, ex, set),
              ],
            );
          }),
          Row(
            children: [
              TextButton.icon(
                onPressed: () => state.addSet(ei),
                icon: const Icon(Icons.add, size: 16),
                label: const Text('Satz'),
                style: TextButton.styleFrom(foregroundColor: AppColors.aura),
              ),
              TextButton.icon(
                onPressed: () => state.addSet(ei, type: SetType.warmup),
                icon: const Icon(Icons.whatshot, size: 16),
                label: const Text('Aufwärmsatz'),
                style: TextButton.styleFrom(foregroundColor: AppColors.streak),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _tableHeader(ExerciseKind kind) {
    const style = TextStyle(
        fontSize: 10, letterSpacing: 1, color: AppColors.textTertiary);
    return Padding(
      padding: const EdgeInsets.only(left: 6, right: 6, bottom: 4),
      child: Row(
        children: [
          const SizedBox(width: 34, child: Text('SATZ', style: style)),
          const SizedBox(
              width: 62,
              child: Text('VORHER', textAlign: TextAlign.center, style: style)),
          Expanded(
              child: Text(kind == ExerciseKind.repsOnly ? '+KG' : 'KG',
                  textAlign: TextAlign.center, style: style)),
          Expanded(
              child: Text(kind == ExerciseKind.duration ? 'SEK' : 'WDH',
                  textAlign: TextAlign.center, style: style)),
          const SizedBox(width: 64),
        ],
      ),
    );
  }

  // Kleiner Pausen-Chip zwischen zwei Saetzen: eigene Pause fuer diesen Satz.
  Widget _setRestChip(BuildContext context, AppState state, int ei, int si,
      ExerciseInstance ex, SetEntry set) {
    final custom = set.restSeconds != null;
    final seconds = state.restAfterSet(ex, set);
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Center(
        child: InkWell(
          borderRadius: BorderRadius.circular(10),
          onTap: () async {
            final c = await showRestPicker(context,
                title: 'PAUSE NACH DIESEM SATZ',
                subtitle: ex.name,
                current: seconds,
                allowReset: true);
            if (c != null) state.setSetRest(ei, si, c.seconds);
          },
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(width: 24, height: 1, color: AppColors.border),
                const SizedBox(width: 6),
                Icon(Icons.timer_outlined,
                    size: 11,
                    color: custom ? AppColors.streak : AppColors.textTertiary),
                const SizedBox(width: 3),
                Text(fmtRest(seconds),
                    style: TextStyle(
                        fontSize: 10,
                        color:
                            custom ? AppColors.streak : AppColors.textTertiary,
                        fontWeight:
                            custom ? FontWeight.w600 : FontWeight.normal)),
                const SizedBox(width: 6),
                Container(width: 24, height: 1, color: AppColors.border),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _chip(
      {required IconData icon,
      required String label,
      required VoidCallback onTap}) {
    return InkWell(
      borderRadius: BorderRadius.circular(6),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        decoration: BoxDecoration(
          color: AppColors.surfaceAlt,
          borderRadius: BorderRadius.circular(6),
        ),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(icon, size: 13, color: AppColors.streak),
          const SizedBox(width: 4),
          Text(label,
              style: const TextStyle(
                  fontSize: 12,
                  color: AppColors.textPrimary,
                  fontWeight: FontWeight.w500)),
        ]),
      ),
    );
  }

  Future<void> _editExerciseRest(BuildContext context, AppState state, int ei,
      ExerciseInstance ex) async {
    final c = await showRestPicker(context,
        title: 'PAUSENTIMER FÜR DIE ÜBUNG',
        subtitle: '${ex.name} — gilt für alle Sätze',
        current: state.restFor(ex.template),
        offerSaveDefault: true);
    if (c?.seconds != null) {
      state.setExerciseRest(ei, c!.seconds!, saveAsDefault: c.saveAsDefault);
    }
  }

  Future<void> _exerciseMenu(BuildContext context, AppState state, int ei,
      ExerciseInstance ex, String action) async {
    switch (action) {
      case 'rest':
        await _editExerciseRest(context, state, ei, ex);
      case 'note':
        final n = await textInputDialog(context,
            title: 'Notiz: ${ex.name}', initial: ex.note ?? '', maxLines: 3);
        if (n != null) state.setExerciseNote(ei, n);
      case 'swap':
        final r = await pickExercises(context,
            multi: false, title: '„${ex.name}“ tauschen gegen …');
        if (r != null && r.isNotEmpty) state.replaceActiveExercise(ei, r.first);
      case 'up':
        state.moveActiveExercise(ei, ei - 1);
      case 'down':
        state.moveActiveExercise(ei, ei + 1);
      case 'remove':
        final hasDone = ex.sets.any((s) => s.done);
        final ok = !hasDone ||
            await confirmDialog(context,
                title: 'Übung entfernen?',
                message: '„${ex.name}“ hat bereits abgehakte Sätze. '
                    'Diese werden nicht gespeichert.',
                confirm: 'Entfernen',
                destructive: true);
        if (ok) state.removeExerciseFromActive(ei);
    }
  }

  Widget _footer(BuildContext context, AppState state) {
    return Padding(
      padding: const EdgeInsets.only(top: 4, bottom: 24),
      child: Column(
        children: [
          OutlinedButton.icon(
            onPressed: () async {
              final names = await pickExercises(context,
                  alreadyAdded: state.activeWorkout!.exercises
                      .map((e) => e.name)
                      .toSet());
              if (names != null && names.isNotEmpty) {
                state.addExercisesToActive(names);
              }
            },
            icon: const Icon(Icons.add),
            label: const Text('Übungen hinzufügen'),
            style: OutlinedButton.styleFrom(
              foregroundColor: AppColors.aura,
              side: const BorderSide(color: AppColors.borderAura),
              padding: const EdgeInsets.symmetric(vertical: 14),
              minimumSize: const Size(double.infinity, 0),
            ),
          ),
          const SizedBox(height: 8),
          TextButton(
            onPressed: () => _discard(context, state),
            child: const Text('Training verwerfen',
                style: TextStyle(color: AppColors.danger)),
          ),
        ],
      ),
    );
  }

  Widget _restBar(BuildContext context, AppState state) {
    final remaining = state.restRemaining;
    final total = state.restTotal <= 0 ? remaining : state.restTotal;
    final progress = total == 0 ? 0.0 : remaining / total;
    return Material(
      color: AppColors.surface,
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            LinearProgressIndicator(
              value: progress.clamp(0.0, 1.0),
              minHeight: 3,
              backgroundColor: AppColors.surfaceAlt,
              valueColor: const AlwaysStoppedAnimation(AppColors.streak),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 6, 8, 6),
              child: Row(
                children: [
                  Expanded(
                    child: InkWell(
                      onTap: () async {
                        final c = await showRestPicker(context,
                            title: 'LAUFENDE PAUSE',
                            subtitle: state.restLabel,
                            current: remaining);
                        if (c?.seconds != null) {
                          state.startRest(
                              c!.seconds!, state.restLabel ?? 'Pause');
                        }
                      },
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('PAUSE  ${fmtRest(remaining)}',
                              style: const TextStyle(
                                  fontSize: 20,
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.textPrimary,
                                  fontFeatures: [
                                    FontFeature.tabularFigures()
                                  ])),
                          if (state.restLabel != null)
                            Text(state.restLabel!,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                    fontSize: 11,
                                    color: AppColors.textTertiary)),
                        ],
                      ),
                    ),
                  ),
                  TextButton(
                    onPressed: () => state.adjustRest(-15),
                    child: const Text('−15',
                        style: TextStyle(color: AppColors.textSecondary)),
                  ),
                  TextButton(
                    onPressed: () => state.adjustRest(15),
                    child: const Text('+15',
                        style: TextStyle(color: AppColors.textSecondary)),
                  ),
                  FilledButton.tonal(
                    onPressed: state.skipRest,
                    child: const Text('Skip'),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _discard(BuildContext context, AppState state) async {
    final ok = await confirmDialog(context,
        title: 'Training verwerfen?',
        message: 'Alle Eingaben dieses Trainings gehen verloren.',
        confirm: 'Verwerfen',
        destructive: true);
    if (!ok || !context.mounted) return;
    state.discardWorkout();
    Navigator.of(context).pop();
  }

  Future<void> _finish(BuildContext context, AppState state) async {
    final w = state.activeWorkout!;
    if (w.doneSets == 0) {
      final discard = await confirmDialog(context,
          title: 'Keine Sätze abgehakt',
          message: 'Hake erledigte Sätze mit ✓ ab, damit sie gespeichert '
              'werden. Willst du das Training stattdessen verwerfen?',
          confirm: 'Verwerfen',
          destructive: true);
      if (discard && context.mounted) {
        state.discardWorkout();
        Navigator.of(context).pop();
      }
      return;
    }
    final open = state.unfinishedSetCount;
    if (open > 0) {
      final ok = await confirmDialog(context,
          title: 'Training beenden?',
          message: '$open ${open == 1 ? 'Satz ist' : 'Sätze sind'} nicht '
              'abgehakt und ${open == 1 ? 'wird' : 'werden'} nicht gespeichert.',
          confirm: 'Beenden');
      if (!ok) return;
    }
    if (!context.mounted) return;
    setState(() => _finishing = true);
    final navigator = Navigator.of(context);
    final tierIndex = state.auraTier.index;
    final result = state.finishWorkout();
    await showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) =>
          _ResultDialog(result: result, tierIndex: tierIndex, state: state),
    );
    navigator.pop();
  }
}

/// Pulsierender Punkt: Training laeuft.
class _LiveDot extends StatefulWidget {
  const _LiveDot();

  @override
  State<_LiveDot> createState() => _LiveDotState();
}

class _LiveDotState extends State<_LiveDot>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 1200))
    ..repeat(reverse: true);

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return FadeTransition(
      opacity: Tween(begin: 0.3, end: 1.0).animate(_c),
      child: Container(
        width: 8,
        height: 8,
        decoration: const BoxDecoration(
            color: AppColors.streak, shape: BoxShape.circle),
      ),
    );
  }
}

class _ResultDialog extends StatefulWidget {
  final WorkoutResult result;
  final int tierIndex;
  final AppState state;
  const _ResultDialog(
      {required this.result, required this.tierIndex, required this.state});

  @override
  State<_ResultDialog> createState() => _ResultDialogState();
}

class _ResultDialogState extends State<_ResultDialog> {
  bool _planUpdated = false;

  @override
  Widget build(BuildContext context) {
    final result = widget.result;
    final hasPR = result.prExercises.isNotEmpty;
    final color = AuraOrb.colorForTier(widget.tierIndex);
    return Dialog(
      backgroundColor: AppColors.surface,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(hasPR ? 'BOSS-MOMENT' : 'SESSION ABGESCHLOSSEN',
                style: TextStyle(
                    fontSize: 12,
                    letterSpacing: 2.5,
                    fontWeight: FontWeight.w600,
                    color: hasPR ? color : AppColors.textSecondary)),
            const SizedBox(height: 16),
            Icon(hasPR ? Icons.bolt : Icons.check_circle, size: 48, color: color),
            const SizedBox(height: 16),
            Text('+${result.xpEarned} XP',
                style: const TextStyle(
                    fontSize: 28,
                    fontWeight: FontWeight.w600,
                    color: AppColors.textPrimary)),
            const SizedBox(height: 8),
            if (result.leveledUp)
              Text('Level Up — Level ${result.newLevel}!',
                  style: TextStyle(
                      fontSize: 14, fontWeight: FontWeight.w600, color: color)),
            Text(
                [
                  '${result.setCount} Sätze',
                  '${result.volume.round()} kg',
                  if (result.durationMinutes != null)
                    '${result.durationMinutes} min',
                  'Streak ${result.streak} Tage',
                ].join('  ·  '),
                textAlign: TextAlign.center,
                style: const TextStyle(
                    fontSize: 13, color: AppColors.textSecondary)),
            if (hasPR) ...[
              const SizedBox(height: 12),
              Text('Neuer PR: ${result.prExercises.join(", ")}',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 13, color: color)),
            ],
            if (result.changedProgram != null) ...[
              const SizedBox(height: 18),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: AppColors.surfaceAlt,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Column(
                  children: [
                    Text(
                        _planUpdated
                            ? '„${result.changedSession}“ im Plan aktualisiert.'
                            : 'Du hast „${result.changedSession}“ anders '
                                'trainiert als geplant. Übungen, Reihenfolge '
                                'und Satzanzahl in den Plan übernehmen?',
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                            fontSize: 12, color: AppColors.textSecondary)),
                    if (!_planUpdated)
                      TextButton(
                        onPressed: () {
                          widget.state.applyWorkoutToPlan(
                              result.changedProgram!,
                              result.changedSession!,
                              result.performedExercises);
                          setState(() => _planUpdated = true);
                        },
                        child: const Text('Plan aktualisieren',
                            style: TextStyle(color: AppColors.aura)),
                      ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 20),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: color,
                  foregroundColor: AppColors.bg,
                ),
                onPressed: () => Navigator.of(context).pop(),
                child: const Text('Weiter',
                    style: TextStyle(fontWeight: FontWeight.w600)),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Startet ein Training (oder fuehrt zum laufenden). Laeuft bereits eines,
/// wird gefragt: fortsetzen oder verwerfen und neu starten.
Future<void> openWorkout(BuildContext context,
    {SessionTemplate? session, bool empty = false}) async {
  final state = context.read<AppState>();
  final navigator = Navigator.of(context);
  final running = state.activeWorkout;
  if (running != null && (session != null || empty)) {
    final choice = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.surface,
        title: const Text('Es läuft bereits ein Training',
            style: TextStyle(fontSize: 16, color: AppColors.textPrimary)),
        content: Text(
            '„${running.name}“ läuft seit '
            '${AppState.formatDuration(DateTime.now().difference(running.startedAt))}. '
            'Fortsetzen oder verwerfen und neu starten?',
            style: const TextStyle(color: AppColors.textSecondary)),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, 'discard'),
            child: const Text('Verwerfen & neu',
                style: TextStyle(color: AppColors.danger)),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
                backgroundColor: AppColors.aura, foregroundColor: AppColors.bg),
            onPressed: () => Navigator.pop(ctx, 'resume'),
            child: const Text('Fortsetzen'),
          ),
        ],
      ),
    );
    if (choice == null) return;
    if (choice == 'discard') {
      state.discardWorkout();
    } else {
      session = null;
      empty = false;
    }
  }
  if (session != null) {
    state.startSession(session);
  } else if (empty) {
    state.startEmptyWorkout();
  }
  if (state.activeWorkout == null) return;
  await navigator
      .push(MaterialPageRoute(builder: (_) => const WorkoutScreen()));
}
