// SW kamikaze — Big Bang ADR-002 (2026-05-18)
// El SW viejo cacheaba bundles con URLs a backends muertos (8012/8090) → pantalla blanca.
// Este SW se autodesregistra y borra todos los caches al activarse, forzando al navegador
// a hacer fetch limpio en la próxima recarga.
self.addEventListener('install', (event) => {
  self.skipWaiting();
});

self.addEventListener('activate', (event) => {
  event.waitUntil((async () => {
    const keys = await caches.keys();
    await Promise.all(keys.map(k => caches.delete(k)));
    await self.registration.unregister();
    const clients = await self.clients.matchAll();
    clients.forEach(c => c.navigate(c.url));
  })());
});

self.addEventListener('fetch', (event) => {
  // No interceptar nada — siempre red directa
  return;
});
