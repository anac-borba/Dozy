const CACHE = 'dozy-6';
const torn = Array.from({ length: 14 }, (_, i) => `assets/Torn${i}.webp`);
const files = [
  './', 'style.css', 'theme.js', 'monitor.js', 'app.js', 'manifest.webmanifest',
  'assets/PackFoil.webp', 'assets/PillWhite.webp', ...torn,
  'assets/atkinson-400.woff2', 'assets/atkinson-600.woff2', 'assets/atkinson-700.woff2',
  'assets/crinkle.mp3', 'assets/pop.mp3', 'assets/land.mp3',
  'assets/icon-180.png', 'assets/icon-192.png',
];

self.addEventListener('install', (event) => {
  event.waitUntil(caches.open(CACHE).then((cache) => cache.addAll(files)).then(() => self.skipWaiting()));
});

self.addEventListener('activate', (event) => {
  event.waitUntil(
    caches.keys()
      .then((keys) => Promise.all(keys.filter((key) => key.startsWith('dozy-') && key !== CACHE).map((key) => caches.delete(key))))
      .then(() => self.clients.claim()),
  );
});

self.addEventListener('fetch', (event) => {
  const { request } = event;
  if (request.method !== 'GET' || new URL(request.url).origin !== location.origin) return;
  if (request.url.includes('/assets/')) {
    event.respondWith(caches.match(request).then((hit) => hit || fetch(request)));
    return;
  }
  event.respondWith(
    fetch(request)
      .then((response) => {
        if (response.ok) {
          const copy = response.clone();
          event.waitUntil(caches.open(CACHE).then((cache) => cache.put(request.mode === 'navigate' ? './' : request, copy)));
        }
        return response;
      })
      .catch(() => caches.match(request.mode === 'navigate' ? './' : request)),
  );
});
