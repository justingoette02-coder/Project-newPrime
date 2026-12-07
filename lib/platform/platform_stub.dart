import 'platform_api.dart';

/// Fallback fuer Plattformen ohne eigene Implementierung (Tests, native
/// Builds ohne Notification-Plugin). Alles No-op.
class _StubPlatform implements PlatformApi {
  @override
  bool get notificationsSupported => false;
  @override
  String get notificationPermission => 'unsupported';
  @override
  Future<String> requestNotificationPermission() async => 'unsupported';
  @override
  Future<void> showWorkoutNotification(String title, String body) async {}
  @override
  Future<void> showRestFinishedNotification(String title, String body) async {}
  @override
  Future<void> clearWorkoutNotifications() async {}
  @override
  void setDocumentTitle(String? title) {}
  @override
  Future<void> setKeepScreenOn(bool on) async {}
  @override
  bool get isVisible => true;
  @override
  set onVisible(void Function()? callback) {}
  @override
  Future<bool> downloadTextFile(String filename, String content) async => false;
}

PlatformApi createPlatform() => _StubPlatform();
