/// Schnittstelle fuer plattformabhaengige Dienste. Alle Methoden sind
/// "best effort": schlagen sie fehl, laeuft die App normal weiter.
abstract class PlatformApi {
  /// Ob Benachrichtigungen auf dieser Plattform grundsaetzlich gehen.
  bool get notificationsSupported;

  /// 'granted', 'denied', 'default' oder 'unsupported'.
  String get notificationPermission;

  /// Fragt die Berechtigung an (muss aus einer Nutzer-Geste heraus kommen).
  Future<String> requestNotificationPermission();

  /// Dauerhafte, stille Benachrichtigung "Training laeuft" anlegen/ersetzen.
  Future<void> showWorkoutNotification(String title, String body);

  /// Hinweis mit Ton/Vibration: Pause ist vorbei.
  Future<void> showRestFinishedNotification(String title, String body);

  /// Alle Trainings-Benachrichtigungen entfernen.
  Future<void> clearWorkoutNotifications();

  /// Titel des Browser-Tabs (null = Standardtitel).
  void setDocumentTitle(String? title);

  /// Bildschirm waehrend des Trainings anlassen.
  Future<void> setKeepScreenOn(bool on);

  /// Ob die App gerade sichtbar ist (Vordergrund).
  bool get isVisible;

  /// Wird aufgerufen, wenn die App wieder sichtbar wird.
  set onVisible(void Function()? callback);

  /// Textdatei herunterladen/speichern. true bei Erfolg.
  Future<bool> downloadTextFile(String filename, String content);
}
