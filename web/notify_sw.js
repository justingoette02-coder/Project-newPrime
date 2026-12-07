// Minimaler Service Worker NUR fuer Benachrichtigungen (eigener, enger Scope,
// damit er den Flutter-Service-Worker / das Offline-Caching nicht ersetzt).
// Tippen auf die Benachrichtigung holt die App in den Vordergrund.
self.addEventListener('install', () => self.skipWaiting());
self.addEventListener('activate', (event) => event.waitUntil(self.clients.claim()));

self.addEventListener('notificationclick', (event) => {
  event.notification.close();
  const appUrl = self.registration.scope.replace(/notify\/?$/, '');
  event.waitUntil((async () => {
    const windows = await self.clients.matchAll({ type: 'window', includeUncontrolled: true });
    for (const client of windows) {
      if (client.url.startsWith(appUrl) && 'focus' in client) {
        return client.focus();
      }
    }
    return self.clients.openWindow(appUrl);
  })());
});
