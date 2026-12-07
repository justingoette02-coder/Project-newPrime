import 'dart:async';
import 'dart:js_interop';
import 'dart:js_interop_unsafe';

import 'package:web/web.dart' as web;

import 'platform_api.dart';

/// Web/PWA-Implementierung: Benachrichtigungen ueber einen eigenen kleinen
/// Service Worker (web/notify_sw.js), Screen Wake Lock, Datei-Download.
class _WebPlatform implements PlatformApi {
  static const _workoutTag = 'newprime-workout';
  static const _restTag = 'newprime-rest';

  web.ServiceWorkerRegistration? _registration;
  Future<web.ServiceWorkerRegistration?>? _registering;
  web.WakeLockSentinel? _wakeLock;
  bool _wantWakeLock = false;
  void Function()? _onVisible;
  String? _defaultTitle;

  _WebPlatform() {
    try {
      _defaultTitle = web.document.title;
      web.document.addEventListener(
          'visibilitychange',
          ((web.Event _) {
            if (!isVisible) return;
            // Wake Lock wird vom Browser beim Verstecken freigegeben.
            if (_wantWakeLock) setKeepScreenOn(true);
            _onVisible?.call();
          }).toJS);
    } catch (_) {}
  }

  bool get _hasNotificationApi {
    try {
      return web.window.has('Notification');
    } catch (_) {
      return false;
    }
  }

  @override
  bool get notificationsSupported => _hasNotificationApi;

  @override
  String get notificationPermission {
    if (!_hasNotificationApi) return 'unsupported';
    try {
      return web.Notification.permission;
    } catch (_) {
      return 'unsupported';
    }
  }

  @override
  Future<String> requestNotificationPermission() async {
    if (!_hasNotificationApi) return 'unsupported';
    try {
      final result = (await web.Notification.requestPermission().toDart).toDart;
      if (result == 'granted') await _ensureRegistration();
      return result;
    } catch (_) {
      return notificationPermission;
    }
  }

  Future<web.ServiceWorkerRegistration?> _ensureRegistration() {
    if (_registration != null) return Future.value(_registration);
    return _registering ??= () async {
      try {
        if (!web.window.navigator.has('serviceWorker')) return null;
        final reg = await web.window.navigator.serviceWorker
            .register('notify_sw.js'.toJS,
                web.RegistrationOptions(scope: './notify/'))
            .toDart;
        _registration = reg;
        return reg;
      } catch (_) {
        return null;
      } finally {
        _registering = null;
      }
    }();
  }

  Future<void> _show(String title, web.NotificationOptions options) async {
    if (notificationPermission != 'granted') return;
    final reg = await _ensureRegistration();
    try {
      if (reg != null) {
        await reg.showNotification(title, options).toDart;
      } else {
        // Desktop-Browser ohne Service Worker: einfache Notification.
        web.Notification(title, options);
      }
    } catch (_) {}
  }

  @override
  Future<void> showWorkoutNotification(String title, String body) => _show(
        title,
        web.NotificationOptions(
          body: body,
          tag: _workoutTag,
          icon: 'icons/Icon-192.png',
          badge: 'icons/Icon-192.png',
          silent: true,
          renotify: false,
          requireInteraction: true,
        ),
      );

  @override
  Future<void> showRestFinishedNotification(String title, String body) =>
      _show(
        title,
        web.NotificationOptions(
          body: body,
          tag: _restTag,
          icon: 'icons/Icon-192.png',
          badge: 'icons/Icon-192.png',
          silent: false,
          renotify: true,
          vibrate: [300, 120, 300].map((e) => e.toJS).toList().toJS,
        ),
      );

  @override
  Future<void> clearWorkoutNotifications() async {
    final reg = _registration ?? await _ensureRegistration();
    if (reg == null) return;
    for (final tag in [_workoutTag, _restTag]) {
      try {
        final list = (await reg
                .getNotifications(web.GetNotificationOptions(tag: tag))
                .toDart)
            .toDart;
        for (final n in list) {
          n.close();
        }
      } catch (_) {}
    }
  }

  @override
  void setDocumentTitle(String? title) {
    try {
      web.document.title = title ?? _defaultTitle ?? 'newPrime';
    } catch (_) {}
  }

  @override
  Future<void> setKeepScreenOn(bool on) async {
    _wantWakeLock = on;
    try {
      if (!on) {
        final lock = _wakeLock;
        _wakeLock = null;
        if (lock != null) await lock.release().toDart;
        return;
      }
      if (!web.window.navigator.has('wakeLock') || !isVisible) return;
      if (_wakeLock != null && !_wakeLock!.released) return;
      _wakeLock = await web.window.navigator.wakeLock.request('screen').toDart;
    } catch (_) {}
  }

  @override
  bool get isVisible {
    try {
      return web.document.visibilityState == 'visible';
    } catch (_) {
      return true;
    }
  }

  @override
  set onVisible(void Function()? callback) => _onVisible = callback;

  @override
  Future<bool> downloadTextFile(String filename, String content) async {
    try {
      final blob = web.Blob(
        [content.toJS].toJS,
        web.BlobPropertyBag(type: 'application/json'),
      );
      final url = web.URL.createObjectURL(blob);
      final a = web.HTMLAnchorElement()
        ..href = url
        ..download = filename
        ..style.display = 'none';
      web.document.body?.append(a);
      a.click();
      a.remove();
      Timer(const Duration(seconds: 5), () => web.URL.revokeObjectURL(url));
      return true;
    } catch (_) {
      return false;
    }
  }
}

PlatformApi createPlatform() => _WebPlatform();
