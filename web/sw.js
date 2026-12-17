// Lets VeriMac's page open without a connection after the first visit. Network first, so updates arrive as
// soon as the phone is online; the cache is only a fallback. Only this site's own files are ever cached.
// A page request's address includes the part after "#", which holds the scanned result, so files are stored
// under their plain address. Raise the number in CACHE to erase what earlier versions kept.
const CACHE = 'verimac-v2';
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
  const { origin, pathname } = new URL(request.url);
  if (request.method !== 'GET' || origin !== self.location.origin) return;
  event.respondWith(fetch(request).then((response) => {
    if (response.ok) {
      const copy = response.clone();
      caches.open(CACHE).then((cache) => cache.put(origin + pathname, copy));
    }
    return response;
  }).catch(async () => (await caches.match(request, { ignoreSearch: true }))
    ?? (request.mode === 'navigate' ? caches.match('./') : Response.error())));
});
