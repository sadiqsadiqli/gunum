// Günüm — Service Worker
// Tətbiq faylları keşlənir ki, internet olmadan da açılsın. Hər buraxılışda VERSION dəyişdirilməlidir.

const VERSION = 'gunum-v1.0.0';
const ASSETS = [
  './',
  './index.html',
  './manifest.webmanifest',
  './css/app.css',
  './js/app.js',
  './js/store.js',
  './js/db.js',
  './js/dates.js',
  './js/sync.js',
  './js/notify.js',
  './js/config.js',
  './icons/icon.svg',
  './icons/icon-192.png',
  './icons/icon-512.png',
  './icons/badge-72.png',
  './icons/apple-touch-icon.png',
];

self.addEventListener('install', (e) => {
  e.waitUntil(caches.open(VERSION).then((c) => c.addAll(ASSETS)));
  // İlk quraşdırmada dərhal aktivləşir; yeniləmədə istifadəçi "Yenilə" basanda.
  if (!self.registration.active) self.skipWaiting();
});

self.addEventListener('activate', (e) => {
  e.waitUntil((async () => {
    for (const key of await caches.keys()) if (key !== VERSION) await caches.delete(key);
    await self.clients.claim();
  })());
});

self.addEventListener('message', (e) => {
  if (e.data === 'skipWaiting') self.skipWaiting();
});

// Eyni mənbəli GET sorğuları: keşdən dərhal ver, arxa planda yenilə (stale-while-revalidate).
// Supabase sorğularına toxunulmur — onlar həmişə şəbəkəyə gedir.
self.addEventListener('fetch', (e) => {
  const req = e.request;
  if (req.method !== 'GET') return;
  const url = new URL(req.url);
  if (url.origin !== self.location.origin) return;

  const isNav = req.mode === 'navigate';
  const cacheKey = isNav ? './index.html' : req;

  e.respondWith((async () => {
    const cache = await caches.open(VERSION);
    const cached = await cache.match(cacheKey, { ignoreSearch: isNav });
    const network = fetch(req).then((res) => {
      if (res.ok && res.type === 'basic') cache.put(cacheKey, res.clone());
      return res;
    }).catch(() => null);
    if (cached) { e.waitUntil(network); return cached; }
    const res = await network;
    return res || new Response('Oflayn', { status: 503, headers: { 'Content-Type': 'text/plain; charset=utf-8' } });
  })());
});

// Serverdən gələn push bildirişi
self.addEventListener('push', (e) => {
  let data = {};
  try { data = e.data ? e.data.json() : {}; } catch { data = { title: 'Günüm', body: e.data?.text() }; }
  e.waitUntil(self.registration.showNotification(data.title || 'Günüm', {
    body: data.body || '',
    tag: data.tag,
    icon: 'icons/icon-192.png',
    badge: 'icons/badge-72.png',
    data: { url: data.url || './#/today' },
  }));
});

self.addEventListener('notificationclick', (e) => {
  e.notification.close();
  const target = new URL(e.notification.data?.url || './#/today', self.registration.scope).href;
  e.waitUntil((async () => {
    const wins = await self.clients.matchAll({ type: 'window', includeUncontrolled: true });
    for (const w of wins) {
      if (w.url.startsWith(self.registration.scope)) {
        await w.focus();
        if ('navigate' in w) w.navigate(target).catch(() => {});
        return;
      }
    }
    await self.clients.openWindow(target);
  })());
});
