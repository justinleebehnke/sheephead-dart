// Keeps a copy of the app on the device, so it opens with no connection.
// tool/make_offline.dart fills in the {{…}} and puts this in the build.
//
// With a connection the newest version is always used, as if this were not
// here. The copy is used when the network fails, or takes too long to answer.
const kept = 'sheephead-app-{{build}}';
const files = {{files}};

// Which of the two drawing engines this browser uses (flutter_bootstrap.js).
const engine = new URL(self.location).searchParams.get('engine');
const isMine = (file) =>
  !file.startsWith('canvaskit/') ||
  file.startsWith('canvaskit/chromium/') === (engine === 'chromium');

// How long to wait for a page before opening the copy.
const patience = 4000;

// Pages opened from the copy load all their files from it, so that one visit
// never mixes two versions.
const openedFromCopy = new Set();

self.addEventListener('install', (event) => {
  event.waitUntil((async () => {
    const cache = await caches.open(kept);
    // All or nothing: if any file fails, the previous copy stays in use.
    await cache.addAll(
      files.filter(isMine).map((file) => new Request(file, { cache: 'no-cache' })),
    );
    await self.skipWaiting();
  })());
});

self.addEventListener('activate', (event) => {
  event.waitUntil((async () => {
    for (const name of await caches.keys()) {
      if (name.startsWith('sheephead-app-') && name !== kept) await caches.delete(name);
    }
    await self.clients.claim();
  })());
});

self.addEventListener('fetch', (event) => {
  const { request } = event;
  if (request.method !== 'GET') return;
  if (new URL(request.url).origin !== self.location.origin) return;
  event.respondWith(request.mode === 'navigate' ? page(event) : file(event));
});

async function page(event) {
  const cache = await caches.open(kept);
  const copy = await cache.match('./');
  if (!copy) return fetch(event.request);
  const late = new Promise((done) => setTimeout(done, patience));
  const answer = await Promise.race([fetch(event.request).catch(() => null), late]);
  if (answer && answer.status < 500) return answer;
  openedFromCopy.add(event.resultingClientId);
  return copy;
}

async function file(event) {
  const cache = await caches.open(kept);
  const copy = () => cache.match(event.request, { ignoreSearch: true });
  if (openedFromCopy.has(event.clientId)) {
    return (await copy()) ?? fetch(event.request);
  }
  try {
    return await fetch(event.request);
  } catch (error) {
    const found = await copy();
    if (found) return found;
    throw error;
  }
}
