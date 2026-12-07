// Plattform-Funktionen (Benachrichtigungen, Bildschirm-an, Datei-Download).
// Web nutzt die Browser-APIs (PWA), andere Plattformen einen No-op-Stub.
export 'platform_stub.dart' if (dart.library.js_interop) 'platform_web.dart';
