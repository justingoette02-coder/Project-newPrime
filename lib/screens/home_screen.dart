import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../services/app_state.dart';
import '../theme/app_theme.dart';
import '../models/models.dart';
import '../widgets/aura_orb.dart';
import '../widgets/aura_eyes.dart';
import 'workout_screen.dart';
import 'history_screen.dart';
import 'program_builder_screen.dart';
import 'session_detail_screen.dart';
import 'settings_screen.dart';
import 'exercise_picker_screen.dart';
import '../widgets/common.dart';
import 'dart:async';

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Consumer<AppState>(
          builder: (context, state, _) {
            final tier = state.auraTier;
            return ListView(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
              children: [
                _topBar(context),
                if (state.hasActiveWorkout) ...[
                  const SizedBox(height: 12),
                  const ActiveWorkoutBanner(),
                ],
                if (state.saveFailed) ...[
                  const SizedBox(height: 12),
                  const Text(
                      'Speichern fehlgeschlagen — bitte in den Einstellungen '
                      'ein Backup exportieren.',
                      style: TextStyle(fontSize: 12, color: AppColors.danger)),
                ],
                const SizedBox(height: 12),
                Center(
                  child: AuraEyes(
                      tier: tier,
                      width: 132,
                      dimmed: state.isStreakAtRisk),
                ),
                const SizedBox(height: 10),
                _auraTitle(tier),
                const SizedBox(height: 16),
                _auraBars(state, tier),
                const SizedBox(height: 18),
                _heroAura(context, state, tier),
                const SizedBox(height: 20),
                _streakCard(state),
                const SizedBox(height: 20),
                _todayCard(context, state),
                const SizedBox(height: 16),
                _programSection(context, state),
                const SizedBox(height: 20),
                _weeklyVolume(state),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _topBar(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        const Text('newPRIME',
            style: TextStyle(
                fontSize: 13,
                letterSpacing: 3,
                color: AppColors.textSecondary,
                fontWeight: FontWeight.w500)),
        Row(
          children: [
            _iconButton(context, Icons.history, 'Verlauf',
                () => const HistoryScreen()),
            _iconButton(context, Icons.fitness_center, 'Übungen',
                () => const ExercisePickerScreen()),
            _iconButton(context, Icons.settings_outlined, 'Einstellungen',
                () => const SettingsScreen()),
          ],
        ),
      ],
    );
  }

  Widget _iconButton(BuildContext context, IconData icon, String tooltip,
      Widget Function() page) {
    return IconButton(
      tooltip: tooltip,
      visualDensity: VisualDensity.compact,
      icon: Icon(icon, size: 20, color: AppColors.textSecondary),
      onPressed: () => Navigator.of(context)
          .push(MaterialPageRoute(builder: (_) => page())),
    );
  }

  Widget _heroAura(BuildContext context, AppState state, tier) {
    return Row(
      children: [
        AuraOrb(
            tier: tier,
            level: state.level,
            size: 68,
            dimmed: state.isStreakAtRisk),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(
                  color: AuraOrb.colorForTier(tier.index),
                  borderRadius: BorderRadius.circular(4),
                ),
                child: Text('RANG ${tier.rank}',
                    style: const TextStyle(
                        fontSize: 11,
                        letterSpacing: 1,
                        fontWeight: FontWeight.w600,
                        color: AppColors.bg)),
              ),
              const SizedBox(height: 6),
              GestureDetector(
                onTap: () => _editName(context, state),
                child: Row(
                  children: [
                    Text(state.displayName,
                        style: const TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w600,
                            color: AppColors.textPrimary)),
                    const SizedBox(width: 6),
                    const Icon(Icons.edit,
                        size: 13, color: AppColors.textTertiary),
                  ],
                ),
              ),
              const SizedBox(height: 2),
              Text('Level ${state.level} · ${tier.name}',
                  style: const TextStyle(
                      fontSize: 12, color: AppColors.textSecondary)),
            ],
          ),
        ),
      ],
    );
  }

  void _editName(BuildContext context, AppState state) {
    final c = TextEditingController(text: state.displayName);
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.surface,
        title: const Text('Name ändern',
            style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w600,
                color: AppColors.textPrimary)),
        content: TextField(
          controller: c,
          autofocus: true,
          style: const TextStyle(color: AppColors.textPrimary),
          decoration: const InputDecoration(
            enabledBorder: UnderlineInputBorder(
                borderSide: BorderSide(color: AppColors.border)),
            focusedBorder: UnderlineInputBorder(
                borderSide: BorderSide(color: AppColors.aura)),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Abbrechen',
                style: TextStyle(color: AppColors.textSecondary)),
          ),
          TextButton(
            onPressed: () {
              state.setDisplayName(c.text.trim());
              Navigator.of(ctx).pop();
            },
            child: const Text('Speichern',
                style: TextStyle(color: AppColors.aura)),
          ),
        ],
      ),
    );
  }

  // Zentrierter Aura-Titel unter den Augen (Effekt "entspricht dem Titel").
  Widget _auraTitle(tier) {
    final color = AuraOrb.colorForTier(tier.index);
    return Center(
      child: Text(
        '${tier.name.toUpperCase()} · RANG ${tier.rank}',
        style: TextStyle(
          fontSize: 13,
          letterSpacing: 2,
          fontWeight: FontWeight.w600,
          color: color,
        ),
      ),
    );
  }

  // Zwei gestapelte Balken bei den Augen: Aura-Fortschritt + XP.
  Widget _auraBars(AppState state, tier) {
    final auraColor = AuraOrb.colorForTier(tier.index);
    final nextAt = tier.nextAt;
    return Column(
      children: [
        _progressBar(
          label: 'AURA',
          trailing:
              nextAt == null ? 'MAX' : '${state.effectiveStreak} / $nextAt',
          value: tier.progress(state.effectiveStreak),
          color: auraColor,
        ),
        const SizedBox(height: 14),
        _progressBar(
          label: 'XP',
          trailing: '${state.xpIntoLevel} / ${state.xpForNextLevel}',
          value: state.levelProgress,
          color: AppColors.aura,
        ),
      ],
    );
  }

  Widget _progressBar({
    required String label,
    required String trailing,
    required double value,
    required Color color,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(label, style: AppTheme.label),
            Text(trailing,
                style: const TextStyle(
                    fontSize: 11, color: AppColors.textSecondary)),
          ],
        ),
        const SizedBox(height: 6),
        ClipRRect(
          borderRadius: BorderRadius.circular(3),
          child: LinearProgressIndicator(
            value: value.clamp(0.0, 1.0).toDouble(),
            minHeight: 6,
            backgroundColor: AppColors.surfaceAlt,
            valueColor: AlwaysStoppedAnimation<Color>(color),
          ),
        ),
      ],
    );
  }

  // Streak ueber die volle Breite (Aura wird oben durch Augen + Balken gezeigt).
  Widget _streakCard(AppState state) {
    return _statCard(
      icon: Icons.local_fire_department,
      label: 'STREAK',
      value: '${state.streak}',
      suffix: ' Tage',
      color: AppColors.streak,
      badge: state.shields > 0
          ? Row(mainAxisSize: MainAxisSize.min, children: [
              const Icon(Icons.shield,
                  size: 11, color: AppColors.textTertiary),
              const SizedBox(width: 2),
              Text('${state.shields}',
                  style: const TextStyle(
                      fontSize: 10, color: AppColors.textTertiary)),
            ])
          : null,
    );
  }

  Widget _statCard({
    required IconData icon,
    required String label,
    required String value,
    String suffix = '',
    required Color color,
    Widget? badge,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            Icon(icon, size: 13, color: AppColors.textTertiary),
            const SizedBox(width: 4),
            Text(label, style: AppTheme.label),
            if (badge != null) ...[
              const Spacer(),
              badge,
            ],
          ]),
          const SizedBox(height: 4),
          RichText(
            text: TextSpan(
              text: value,
              style: TextStyle(
                  fontSize: 22, fontWeight: FontWeight.w600, color: color),
              children: [
                TextSpan(
                    text: suffix,
                    style: const TextStyle(
                        fontSize: 11, color: AppColors.textTertiary)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _todayCard(BuildContext context, AppState state) {
    final session = state.nextSession;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.borderAura),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Tipp auf den Info-Bereich -> Tag-Uebersicht (Uebungen + letzte Stats).
          GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () => Navigator.of(context).push(MaterialPageRoute(
                builder: (_) => SessionDetailScreen.planned(session))),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text('HEUTE',
                        style: TextStyle(
                            fontSize: 11,
                            letterSpacing: 1,
                            color: AppColors.aura,
                            fontWeight: FontWeight.w500)),
                    Row(
                      children: [
                        Text('${session.exercises.length} Uebungen',
                            style: const TextStyle(
                                fontSize: 11, color: AppColors.textTertiary)),
                        const SizedBox(width: 4),
                        const Icon(Icons.chevron_right,
                            size: 16, color: AppColors.textTertiary),
                      ],
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(session.name,
                    style: const TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w600,
                        color: AppColors.textPrimary)),
                const SizedBox(height: 12),
                ...session.exercises.take(3).map((e) => Padding(
                      padding: const EdgeInsets.only(bottom: 6),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Flexible(
                            child: Text(e.name,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                    fontSize: 13,
                                    color: AppColors.textPrimary)),
                          ),
                          Text(targetLabel(e, state.kindOf(e.name)),
                              style: const TextStyle(
                                  fontSize: 12, color: AppColors.textTertiary)),
                        ],
                      ),
                    )),
                if (session.exercises.length > 3)
                  Text('+ ${session.exercises.length - 3} weitere',
                      style: const TextStyle(
                          fontSize: 12, color: AppColors.textTertiary)),
              ],
            ),
          ),
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            child: FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.aura,
                foregroundColor: AppColors.bg,
                padding: const EdgeInsets.symmetric(vertical: 12),
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(9)),
              ),
              onPressed: () => state.hasActiveWorkout
                  ? openWorkout(context)
                  : openWorkout(context, session: session),
              child: Text(
                  state.hasActiveWorkout
                      ? 'Laufendes Training fortsetzen'
                      : 'Session starten',
                  style: const TextStyle(fontWeight: FontWeight.w600)),
            ),
          ),
          if (!state.hasActiveWorkout)
            Center(
              child: TextButton.icon(
                onPressed: () => openWorkout(context, empty: true),
                icon: const Icon(Icons.add, size: 16),
                label: const Text('Freies Training starten'),
                style: TextButton.styleFrom(
                    foregroundColor: AppColors.textSecondary),
              ),
            ),
        ],
      ),
    );
  }

  // Kleines Badge fuer den als Naechstes faelligen Trainingstag.
  Widget _nextBadge() => Container(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
        decoration: BoxDecoration(
          color: AppColors.aura,
          borderRadius: BorderRadius.circular(4),
        ),
        child: const Text('NAECHSTES',
            style: TextStyle(
                fontSize: 9,
                letterSpacing: 0.5,
                fontWeight: FontWeight.w700,
                color: AppColors.bg)),
      );

  // Aktiver Plan + frei waehlbare Trainingstage.
  Widget _programSection(BuildContext context, AppState state) {
    final program = state.activeProgram;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const Text('TRAININGSPLAN', style: AppTheme.label),
            const SizedBox(width: 12),
            Expanded(
              child: GestureDetector(
              onTap: () => _showProgramPicker(context, state),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  Flexible(
                    child: Text(program.name,
                        style: const TextStyle(
                            fontSize: 12,
                            color: AppColors.textSecondary,
                            fontWeight: FontWeight.w500),
                        overflow: TextOverflow.ellipsis),
                  ),
                  const SizedBox(width: 4),
                  const Icon(Icons.unfold_more,
                      size: 16, color: AppColors.textSecondary),
                ],
              ),
            ),
            ),
            IconButton(
              tooltip: 'Plan bearbeiten',
              visualDensity: VisualDensity.compact,
              icon: const Icon(Icons.edit_outlined,
                  size: 18, color: AppColors.textSecondary),
              onPressed: () => Navigator.of(context).push(MaterialPageRoute(
                  builder: (_) => ProgramBuilderScreen(existing: program))),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Container(
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: AppColors.border),
          ),
          child: Column(
            children: [
              ...List.generate(program.sessions.length, (i) {
                final s = program.sessions[i];
                final isNext = i == state.nextSessionIndex;
                return Column(
                  children: [
                    if (i > 0)
                      const Divider(
                          height: 1, color: AppColors.border, thickness: 1),
                    InkWell(
                      onTap: () => Navigator.of(context).push(
                          MaterialPageRoute(
                              builder: (_) =>
                                  SessionDetailScreen.planned(s))),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 14, vertical: 12),
                        child: Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment:
                                    CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Flexible(
                                        child: Text(s.name,
                                            style: const TextStyle(
                                                fontSize: 14,
                                                fontWeight: FontWeight.w600,
                                                color: AppColors.textPrimary),
                                            overflow: TextOverflow.ellipsis),
                                      ),
                                      if (isNext) ...[
                                        const SizedBox(width: 8),
                                        _nextBadge(),
                                      ],
                                    ],
                                  ),
                                  const SizedBox(height: 2),
                                  Text('${s.exercises.length} Uebungen',
                                      style: const TextStyle(
                                          fontSize: 11,
                                          color: AppColors.textTertiary)),
                                ],
                              ),
                            ),
                            const Icon(Icons.chevron_right,
                                size: 22, color: AppColors.textTertiary),
                          ],
                        ),
                      ),
                    ),
                  ],
                );
              }),
            ],
          ),
        ),
      ],
    );
  }

  // BottomSheet: Plan wechseln, eigene Plaene bearbeiten/loeschen, neuen anlegen.
  void _showProgramPicker(BuildContext context, AppState state) {
    showModalBottomSheet(
      context: context,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(18))),
      builder: (ctx) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('TRAININGSPLAN WAEHLEN', style: AppTheme.label),
                const SizedBox(height: 12),
                Flexible(
                  child: ListView(
                    shrinkWrap: true,
                    children: [
                      ...state.allPrograms.map((p) {
                        final active = p.name == state.activeProgram.name;
                        return ListTile(
                          contentPadding: EdgeInsets.zero,
                          leading: Icon(
                            active
                                ? Icons.radio_button_checked
                                : Icons.radio_button_unchecked,
                            color: active
                                ? AppColors.aura
                                : AppColors.textTertiary,
                            size: 20,
                          ),
                          title: Text(p.name,
                              style: const TextStyle(
                                  fontSize: 14,
                                  color: AppColors.textPrimary)),
                          subtitle: Text(
                              '${p.sessions.length} Tage'
                              '${p.isCustom ? " · eigen" : " · Vorschlag"}',
                              style: const TextStyle(
                                  fontSize: 11,
                                  color: AppColors.textTertiary)),
                          trailing: PopupMenuButton<String>(
                            icon: const Icon(Icons.more_vert,
                                size: 18, color: AppColors.textSecondary),
                            onSelected: (a) async {
                              if (a == 'edit' || a == 'copy') {
                                Navigator.of(ctx).pop();
                                Navigator.of(context).push(MaterialPageRoute(
                                    builder: (_) => ProgramBuilderScreen(
                                        existing: a == 'copy'
                                            ? Program(
                                                name: p.name,
                                                sessions: p.sessions)
                                            : p)));
                              } else if (a == 'delete') {
                                final ok = await confirmDialog(ctx,
                                    title: '„${p.name}“ löschen?',
                                    message: 'Der Plan wird entfernt. Deine '
                                        'Trainingshistorie bleibt erhalten.',
                                    confirm: 'Löschen',
                                    destructive: true);
                                if (ok) state.deleteCustomProgram(p.name);
                                if (ok && ctx.mounted) Navigator.of(ctx).pop();
                              }
                            },
                            itemBuilder: (_) => [
                              PopupMenuItem(
                                  value: 'edit',
                                  child: Text(p.isCustom
                                      ? 'Bearbeiten'
                                      : 'Als eigenen Plan anpassen')),
                              if (p.isCustom)
                                const PopupMenuItem(
                                    value: 'copy', child: Text('Duplizieren')),
                              if (p.isCustom)
                                const PopupMenuItem(
                                    value: 'delete',
                                    child: Text('Löschen',
                                        style: TextStyle(
                                            color: AppColors.danger))),
                            ],
                          ),
                          onTap: () {
                            state.selectProgram(p.name);
                            Navigator.of(ctx).pop();
                          },
                        );
                      }),
                      const Divider(color: AppColors.border),
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: const Icon(Icons.add_circle_outline,
                            color: AppColors.aura, size: 20),
                        title: const Text('Neuen Trainingsblock erstellen',
                            style: TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w600,
                                color: AppColors.aura)),
                        onTap: () {
                          Navigator.of(ctx).pop();
                          Navigator.of(context).push(MaterialPageRoute(
                              builder: (_) =>
                                  const ProgramBuilderScreen()));
                        },
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  // Harte Saetze pro Muskel in den letzten 7 Tagen (sekundaer = 0,5).
  // Richtwert Hypertrophie: ca. 10-20 Saetze pro Muskel und Woche.
  Widget _weeklyVolume(AppState state) {
    final vol = state.weeklySets();
    if (vol.isEmpty) return const SizedBox.shrink();
    final entries = vol.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    const scaleMax = 20.0;
    String fmt(double v) =>
        v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toStringAsFixed(1);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SectionLabel('SÄTZE PRO MUSKEL · 7 TAGE',
            trailing: Text(
                '${state.workoutsThisWeek()} Trainings diese Woche · '
                '${(state.weeklyTonnage() / 1000).toStringAsFixed(1)} t',
                style: const TextStyle(
                    fontSize: 11, color: AppColors.textTertiary))),
        ...entries.map((e) {
          final inRange = e.value >= 10;
          return Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Row(
              children: [
                SizedBox(
                  width: 110,
                  child: Text(e.key.label,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                          fontSize: 12, color: AppColors.textSecondary)),
                ),
                Expanded(
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(3),
                    child: LinearProgressIndicator(
                      value: (e.value / scaleMax).clamp(0.0, 1.0),
                      minHeight: 8,
                      backgroundColor: AppColors.surfaceAlt,
                      valueColor: AlwaysStoppedAnimation<Color>(
                          inRange ? AppColors.aura : AppColors.auraDeep),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                SizedBox(
                  width: 34,
                  child: Text(fmt(e.value),
                      textAlign: TextAlign.right,
                      style: const TextStyle(
                          fontSize: 11, color: AppColors.textTertiary)),
                ),
              ],
            ),
          );
        }),
        const Text('Primärer Muskel = 1 Satz, sekundärer = ½. Richtwert '
            'Muskelaufbau: ~10–20 Sätze pro Muskel und Woche.',
            style: TextStyle(fontSize: 10, color: AppColors.textTertiary)),
      ],
    );
  }
}

/// Banner "Training laeuft" mit Live-Zeit und Pause; Tipp fuehrt zurueck.
class ActiveWorkoutBanner extends StatefulWidget {
  const ActiveWorkoutBanner({super.key});

  @override
  State<ActiveWorkoutBanner> createState() => _ActiveWorkoutBannerState();
}

class _ActiveWorkoutBannerState extends State<ActiveWorkoutBanner> {
  Timer? _t;

  @override
  void initState() {
    super.initState();
    _t = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      context.read<AppState>().tick();
      setState(() {});
    });
  }

  @override
  void dispose() {
    _t?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final w = state.activeWorkout;
    if (w == null) return const SizedBox.shrink();
    final elapsed = DateTime.now().difference(w.startedAt);
    return Material(
      color: AppColors.streak.withValues(alpha: 0.12),
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: () => openWorkout(context),
        child: Container(
          padding: const EdgeInsets.fromLTRB(14, 12, 10, 12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: AppColors.streak.withValues(alpha: 0.6)),
          ),
          child: Row(
            children: [
              const Icon(Icons.fitness_center,
                  color: AppColors.streak, size: 22),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('TRAINING LÄUFT',
                        style: TextStyle(
                            fontSize: 10,
                            letterSpacing: 1.5,
                            fontWeight: FontWeight.w700,
                            color: AppColors.streak)),
                    const SizedBox(height: 2),
                    Text(
                        '${w.name} · ${AppState.formatDuration(elapsed)}'
                        '${state.isResting ? ' · Pause ${fmtRest(state.restRemaining)}' : ''}',
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                            color: AppColors.textPrimary)),
                    Text('${w.doneSets}/${w.totalSets} Sätze erledigt',
                        style: const TextStyle(
                            fontSize: 11, color: AppColors.textSecondary)),
                  ],
                ),
              ),
              const Text('Fortsetzen',
                  style: TextStyle(
                      color: AppColors.streak, fontWeight: FontWeight.w600)),
              const Icon(Icons.chevron_right, color: AppColors.streak),
            ],
          ),
        ),
      ),
    );
  }
}
