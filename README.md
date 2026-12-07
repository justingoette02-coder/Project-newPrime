# Project newPrime — MVP (Phase 4)

Erste lauffähige Basis-Version. Läuft komplett lokal (kein Internet/Backend nötig), damit du den Kern sofort testen kannst. Supabase-Sync wird im nächsten Schritt angedockt.

## Was drin ist

- **Home-Dashboard**: Aura-Augen, Level/XP, Streak, nächster Trainingstag, Banner „Training läuft“ (mit Live-Zeit und Restpause), Sätze pro Muskel der letzten 7 Tage.
- **Übungsbibliothek** (~190 Übungen): alle Übungen aus der Hevy-Historie (gleiche Namen → Historie & Progression greifen) plus typische Standardübungen. Suche, Muskel-Filter, zuletzt trainiert. Eigene Übungen anlegen (Name + primäre Muskelgruppe Pflicht, sekundäre optional, Equipment, Tracking-Art Gewicht×Wdh / Wdh / Zeit). Übungen bearbeiten, umbenennen (wirkt auf Historie und Pläne), doppelte zusammenführen, ausblenden/wiederherstellen.
- **Trainingsblöcke (Pläne)**: eigene Pläne anlegen, Tage hinzufügen/umbenennen/duplizieren/sortieren, Übungen aus der Bibliothek hinzufügen (Mehrfachauswahl), tauschen, per Griff sortieren, wegwischen; pro Übung Sätze, Wdh-Bereich, Pause, Notiz. Vorlagen werden als eigene Kopie angepasst. Der aktuelle Upper/Lower-Plan ist als eigener Plan angelegt.
- **Laufendes Training**: Sätze und Übungen jederzeit hinzufügen/entfernen/tauschen/sortieren; Satztypen (Aufwärmen, Drop, Versagen); „Vorher“-Werte der letzten Einheit; Double-Progression-Hinweis; RPE/Tempo/Notiz pro Satz.
- **Pausentimer**: pro Übung und pro einzelnem Satz einstellbar, auch während er läuft (−15/+15/Skip). Läuft über Zeitstempel → stimmt auch nach Hintergrund/Reload. Nach Aufwärmsätzen standardmäßig max. 60 s.
- **Training läuft** ist klar erkennbar: Live-Zeit im Kopf, pulsierender Punkt, Banner auf der Startseite, Tab-Titel `● 12:34 · Upper A`, Benachrichtigung „Training läuft“ (+ Hinweis bei Pausenende, wenn die App im Hintergrund ist). Bildschirm bleibt an (Wake Lock).
- **Absturzsicher**: das laufende Training wird laufend gespeichert und überlebt Reload/Schließen.
- **Plan-Update nach dem Training**: Wurde anders trainiert als geplant, bietet die App an, Übungen/Reihenfolge/Satzanzahl in den Plan zu übernehmen.
- **Übungs-Profil**: bestes e1RM, Max-Gewicht, Verlauf als Kurve, alle Einheiten.
- **Daten**: Backup als JSON exportieren/wiederherstellen, Hevy-CSV importieren (ergänzt, ohne Duplikate), eingebettete Hevy-Historie bis 03.12.2026.
- **Gamification**: Streak-basierte Aura-Stufen, XP/Level, PR-Erkennung → „Boss-Moment“.

### Hinweise zu Benachrichtigungen (Web/PWA)
- Funktioniert in Chrome/Android und auf dem iPhone **nur als installierte App** („Zum Home-Bildschirm“, iOS 16.4+). Beim ersten Training auf „Erlauben“ tippen.
- Browser drosseln Apps im Hintergrund: Die Benachrichtigung zeigt Startzeit und Pausenende als Uhrzeit (keine sekündlich tickende Uhr). Der Pausen-Hinweis kommt im Hintergrund ggf. etwas verzögert.
- Native Android/iOS-Builds haben noch keine Benachrichtigungen (dafür wäre `flutter_local_notifications` nötig).

---

## So testest du es (Schritt für Schritt, ohne Vorkenntnisse)

### 1. Flutter installieren (einmalig, ~20–30 Min)
Folge der offiziellen Anleitung: https://docs.flutter.dev/get-started/install
Wähle dein Betriebssystem. Installiere am besten auch **VS Code** + die Erweiterung „Flutter".

Prüfen, ob alles passt — im Terminal:
```
flutter doctor
```

### 2. Basis-Projekt erzeugen
Flutter braucht ein paar Plattform-Dateien (Android/iOS/Web), die nicht mitgeliefert sind. Erzeuge daher zuerst ein leeres Projekt:
```
flutter create newprime_app
```

### 3. Meinen Code einsetzen
Ersetze im neu erzeugten Ordner `newprime_app`:
- den Ordner **`lib/`** komplett durch den `lib/`-Ordner aus diesem Paket,
- die Datei **`pubspec.yaml`** durch die aus diesem Paket.

(Die Datei `supabase_schema.sql` und `BAUPLAN.md` brauchst du zum Testen nicht — die sind für später.)

### 4. Pakete laden
Im Ordner `newprime_app`:
```
flutter pub get
```

### 5. Starten
Am einfachsten im Browser (kein Handy nötig):
```
flutter run -d chrome
```
Oder auf einem angeschlossenen Handy / Emulator:
```
flutter run
```

> Hinweis: Die volle Anime-Wucht (hohe Framerate, Haptik beim Abhaken) erlebst du auf einem echten Handy. Chrome ist nur zum schnellen Durchklicken des Ablaufs.

---

## Was du ausprobieren kannst

1. **Dashboard ansehen** — Level 5, Streak 12 (Aura-Stufe „Glut"), Wochenvolumen aus Demo-Daten.
2. **„Session starten"** tippen → du landest im Workout „Upper A".
3. Bei **Schrägbankdrücken** siehst du oben einen **Progression-Vorschlag** (aus den Demo-Daten berechnet).
4. **Gewicht/Wdh/RPE eintragen**, den Kreis rechts antippen → Satz erledigt, **Pause-Timer** startet (Haptik am Handy).
5. „W"/Zahl links antippen → schaltet einen **Aufwärmsatz** um (zählt nicht ins Volumen).
6. Oben rechts **„Fertig"** → Belohnungs-Dialog mit **+XP, Streak, evtl. Level-Up und PR/Boss-Moment**.
   - Tipp: Trag bei einer Übung ein deutlich höheres Gewicht ein als in den Demo-Daten (z.B. Schrägbankdrücken 90 kg × 8) → du löst einen **PR / Boss-Moment** aus.

---

## Projektstruktur

```
lib/
  main.dart                 App-Einstieg, Theme + Provider
  theme/app_theme.dart      Dark-Mastermind Farben & Theme
  models/models.dart        Datenmodelle (Program/Session/Exercise/Set)
  data/templates.dart       Upper/Lower 4x Standard-Template
  services/
    gamification.dart       Aura-Stufen, XP/Level, Progression, PR
    app_state.dart          Zentraler Zustand + Logik (lokal)
  screens/
    home_screen.dart        Dashboard
    workout_screen.dart     Aktives Workout-Tracking
  widgets/
    aura_orb.dart           Aura-Platzhalter (später Rive)
    set_row.dart            Eingabezeile pro Satz
```

## Nächste Schritte (Phase 4, Iteration 2)
- Supabase anbinden (Login + Cloud-Sync, Schema liegt bei).
- Lokale Persistenz, damit Daten App-Neustarts überleben.
- Eigener Split-Builder (Templates manuell erstellen).
- Echte Rive-Augen einbinden (sobald Stil fixiert).
