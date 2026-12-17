// Lets VeriMac's page open without a connection after the first visit. Network first, so updates arrive as
// soon as the phone is online; the cache is only a fallback. Only this site's own files are ever cached, and
// results never reach the cache: they sit after "#", which isn't part of any request.
const CACHE = 'verimac-v1';
const FILES = ['./', 'index.html', 'css/style.css', 'js/app.js', 'js/core.js', 'js/catalog.js',
  'manifest.webmanifest', 'icons/icon-180.png', 'icons/icon-192.png', 'icons/icon-512.png', 'icons/favicon-64.png'];

self.addEventListener('install', (event) => {
  event.waitUntil(caches.open(CACHE).then((cache) => cache.addAll(FILES)).then(() => self.skipWaiting()));
});

self.addEventListener('activate', (event) => {
  event.waitUntil(caches.keys()
    .then((keys) => Promise.all(keys.filter((key) => key !== CACHE).map((key) => caches.delete(key))))
    .then(() => self.clients.claim()));
});

self.addEventListener('fetch', (event) => {
  const { request } = event;
  if (request.method !== 'GET' || new URL(request.url).origin !== self.location.origin) return;
  event.respondWith(fetch(request).then((response) => {
    if (response.ok) {
      const copy = response.clone();
      caches.open(CACHE).then((cache) => cache.put(request, copy));
    }
    return response;
  }).catch(async () => (await caches.match(request, { ignoreSearch: true }))
    ?? (request.mode === 'navigate' ? caches.match('./') : Response.error())));
});
