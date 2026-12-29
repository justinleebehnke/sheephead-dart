{{flutter_js}}
{{flutter_build_config}}

// Chrome can use a smaller drawing engine that leans on its own text support;
// every other browser gets the full one. Chosen here, not left to Flutter, so
// that offline.js keeps the same one.
const engine =
  'v8BreakIterator' in Intl && 'ImageDecoder' in window ? 'chromium' : 'full';
const config = { canvasKitVariant: engine };

_flutter.loader.load({
  config,
  onEntrypointLoaded: async (initializer) => {
    const app = await initializer.initializeEngine(config);
    await app.runApp();
    // Keep a copy for next time, once the app is up. Only a build made by
    // tool/build_web.sh has offline.js.
    navigator.serviceWorker?.register(`offline.js?engine=${engine}`).catch(() => {});
  },
});
