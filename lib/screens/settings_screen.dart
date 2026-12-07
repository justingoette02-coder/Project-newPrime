import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../services/app_state.dart';
import '../theme/app_theme.dart';
import '../widgets/common.dart';
import 'exercise_picker_screen.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final s = state.settings;
    final perm = state.platform.notificationPermission;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Einstellungen & Daten',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(8, 0, 8, 32),
        children: [
          _header('TRAINING'),
          SwitchListTile(
            value: s.autoStartRest,
            onChanged: (v) =>
                state.updateSettings(s.copyWith(autoStartRest: v)),
            title: const Text('Pausentimer automatisch starten'),
            subtitle: const Text('Beim Abhaken eines Satzes'),
          ),
          SwitchListTile(
            value: s.keepScreenOn,
            onChanged: (v) => state.updateSettings(s.copyWith(keepScreenOn: v)),
            title: const Text('Bildschirm anlassen'),
            subtitle: const Text('Während ein Training läuft'),
          ),
          ListTile(
            title: const Text('Gewichts-Schritt für Progression'),
            subtitle: const Text('Vorschlag „Steigere auf …“'),
            trailing: DropdownButton<double>(
              value: s.weightStep,
              underline: const SizedBox.shrink(),
              items: const [1.0, 1.25, 2.0, 2.5, 5.0]
                  .map((v) =>
                      DropdownMenuItem(value: v, child: Text('${fmtKg(v)} kg')))
                  .toList(),
              onChanged: (v) {
                if (v != null) state.updateSettings(s.copyWith(weightStep: v));
              },
            ),
          ),
          _header('BENACHRICHTIGUNGEN'),
          SwitchListTile(
            value: s.notifications,
            onChanged: (v) async {
              state.updateSettings(s.copyWith(notifications: v));
              if (v && perm == 'default') {
                await state.requestNotificationPermission();
              }
            },
            title: const Text('Laufendes Training anzeigen'),
            subtitle: const Text(
                'Benachrichtigung „Training läuft“ + Hinweis, wenn die Pause '
                'vorbei ist und die App im Hintergrund ist'),
          ),
          ListTile(
            leading: Icon(
              perm == 'granted'
                  ? Icons.check_circle
                  : Icons.notifications_off_outlined,
              color: perm == 'granted' ? AppColors.streak : AppColors.textTertiary,
            ),
            title: Text(switch (perm) {
              'granted' => 'Berechtigung erteilt',
              'denied' => 'Berechtigung blockiert',
              'unsupported' => 'Auf diesem Gerät nicht verfügbar',
              _ => 'Berechtigung noch nicht erteilt',
            }),
            subtitle: Text(switch (perm) {
              'denied' =>
                'In den Browser-/System-Einstellungen für diese Seite wieder '
                    'erlauben.',
              'unsupported' =>
                'Tipp (iPhone): App über „Zum Home-Bildschirm“ installieren '
                    '(iOS 16.4+), dann hier erneut öffnen.',
              _ => '',
            }),
            trailing: perm == 'default'
                ? TextButton(
                    onPressed: () => state.requestNotificationPermission(),
                    child: const Text('Erlauben'),
                  )
                : null,
          ),
          _header('ÜBUNGEN'),
          ListTile(
            leading: const Icon(Icons.fitness_center, color: AppColors.aura),
            title: const Text('Übungsbibliothek'),
            subtitle: Text('${state.library.length} Übungen · '
                '${state.customExercises.length} eigene'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => Navigator.of(context).push(MaterialPageRoute(
                builder: (_) => const ExercisePickerScreen())),
          ),
          _header('DATEN'),
          ListTile(
            leading: const Icon(Icons.download, color: AppColors.aura),
            title: const Text('Backup exportieren'),
            subtitle: const Text(
                'Alles als JSON-Datei sichern (Pläne, Übungen, Historie). '
                'Regelmäßig machen — Browser-Speicher kann gelöscht werden.'),
            onTap: () async {
              final ok = await state.downloadBackup();
              if (!context.mounted) return;
              _snack(context,
                  ok ? 'Backup heruntergeladen.' : 'Export hier nicht möglich.');
            },
          ),
          ListTile(
            leading: const Icon(Icons.restore, color: AppColors.textSecondary),
            title: const Text('Backup wiederherstellen'),
            subtitle: const Text('Ersetzt alle aktuellen Daten'),
            onTap: () async {
              final ok = await confirmDialog(context,
                  title: 'Backup wiederherstellen?',
                  message: 'Alle aktuellen Daten werden durch das Backup '
                      'ersetzt.',
                  confirm: 'Datei wählen');
              if (!ok) return;
              final r = await state.restoreBackup();
              if (!context.mounted) return;
              _snack(
                  context,
                  r == null
                      ? 'Keine gültige Backup-Datei.'
                      : 'Wiederhergestellt: ${r.totalSessions} Trainings.');
            },
          ),
          ListTile(
            leading:
                const Icon(Icons.upload_file, color: AppColors.textSecondary),
            title: const Text('Hevy-CSV importieren'),
            subtitle: const Text(
                'Ergänzt die Historie. Bereits vorhandene Trainings (gleiche '
                'Startzeit) werden aktualisiert, nicht verdoppelt.'),
            onTap: () async {
              final r = await state.importHevyCsv();
              if (!context.mounted) return;
              if (r == null) {
                _snack(context, 'Import abgebrochen oder Datei ungültig.');
              } else {
                _snack(context,
                    '${r.sessions} Trainings gelesen, ${r.added} neu · gesamt ${r.totalSessions}');
              }
            },
          ),
          ListTile(
            leading: const Icon(Icons.history_edu,
                color: AppColors.textSecondary),
            title: const Text('Eingebettete Hevy-Historie einspielen'),
            subtitle: const Text('Stand 03.12.2026 — ergänzt nur, löscht nichts'),
            onTap: () {
              final r = state.applyEmbeddedSeed();
              _snack(context,
                  '${r.added} Trainings ergänzt · gesamt ${r.totalSessions}');
            },
          ),
          if (state.saveFailed)
            const ListTile(
              leading: Icon(Icons.warning_amber, color: AppColors.danger),
              title: Text('Speichern fehlgeschlagen',
                  style: TextStyle(color: AppColors.danger)),
              subtitle: Text(
                  'Der Gerätespeicher ist evtl. voll. Bitte ein Backup '
                  'exportieren.'),
            ),
          _header('GEFAHRENZONE'),
          ListTile(
            leading:
                const Icon(Icons.delete_forever, color: AppColors.danger),
            title: const Text('Gesamte Historie löschen',
                style: TextStyle(color: AppColors.danger)),
            onTap: () async {
              final ok = await confirmDialog(context,
                  title: 'Gesamte Historie löschen?',
                  message: 'Alle ${state.logs.length} Trainings werden '
                      'gelöscht. XP, Level und Streak starten bei 0. '
                      'Pläne und Übungen bleiben.',
                  confirm: 'Alles löschen',
                  destructive: true);
              if (ok) state.clearAllHistory();
            },
          ),
        ],
      ),
    );
  }

  Widget _header(String t) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 22, 16, 4),
        child: Text(t, style: AppTheme.label),
      );

  void _snack(BuildContext context, String msg) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
}
