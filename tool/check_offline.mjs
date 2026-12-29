// Checks that a built web app opens with no connection: visits it in a real
// Chrome, stops the server, then starts Chrome again and opens it.
//
//   ./tool/build_web.sh && node tool/check_offline.mjs
//
// Needs Node 22+ and Chrome (set CHROME if it is not `google-chrome`). Runs
// once as Chrome and once as a browser without Chrome's own text support, as
// an iPhone is: the two draw with different engine files. KEEP=<folder> saves
// a picture of each offline screen.
import { spawn } from 'node:child_process';
import fs from 'node:fs';
import http from 'node:http';
import os from 'node:os';
import path from 'node:path';

const root = path.resolve(import.meta.dirname, '../apps/sheephead_web/build/web');
const types = {
  '.html': 'text/html',
  '.js': 'text/javascript',
  '.json': 'application/json',
  '.png': 'image/png',
  '.wasm': 'application/wasm',
};
const sleep = (ms) => new Promise((done) => setTimeout(done, ms));

/// Serves the build as Cloudflare does: unknown paths get the app, and
/// /index.html is redirected to /.
async function serve() {
  const server = http.createServer((request, response) => {
    const { pathname } = new URL(request.url, 'http://localhost');
    if (pathname === '/index.html') {
      response.writeHead(307, { location: '/' }).end();
      return;
    }
    let file = path.join(root, pathname);
    if (!fs.existsSync(file) || fs.statSync(file).isDirectory()) {
      file = path.join(root, 'index.html');
    }
    response.writeHead(200, {
      'content-type': types[path.extname(file)] ?? 'application/octet-stream',
      'cache-control': 'public, max-age=0, must-revalidate',
    });
    response.end(fs.readFileSync(file));
  });
  await new Promise((done) => server.listen(0, done));
  return server;
}

/// Opens Chrome on [url] with only this machine reachable.
async function open(profile, url, isPlain) {
  fs.rmSync(path.join(profile, 'DevToolsActivePort'), { force: true });
  const chrome = spawn(process.env.CHROME ?? 'google-chrome', [
    '--headless=new', '--no-first-run', '--no-sandbox',
    '--enable-unsafe-swiftshader', '--remote-debugging-port=0',
    '--host-resolver-rules=MAP * ~NOTFOUND , EXCLUDE localhost',
    `--user-data-dir=${profile}`, '--window-size=390,844', 'about:blank',
  ], { stdio: 'ignore' });
  const ended = new Promise((done) => chrome.once('exit', done));
  const portFile = path.join(profile, 'DevToolsActivePort');
  while (!fs.existsSync(portFile) || !fs.readFileSync(portFile, 'utf8').includes('\n')) {
    if (chrome.exitCode !== null) throw new Error('Chrome did not start');
    await sleep(100);
  }
  const port = fs.readFileSync(portFile, 'utf8').split('\n')[0];
  const tabs = await (await fetch(`http://127.0.0.1:${port}/json`)).json();
  const socket = new WebSocket(tabs.find((t) => t.type === 'page').webSocketDebuggerUrl);
  await new Promise((done) => (socket.onopen = done));
  const waiting = new Map();
  const asked = [];
  let id = 0;
  socket.onmessage = ({ data }) => {
    const message = JSON.parse(data);
    if (message.id) waiting.get(message.id)?.(message.result);
    if (message.method === 'Network.requestWillBeSent') asked.push(message.params.request.url);
  };
  const send = (method, params = {}) => new Promise((done) => {
    waiting.set(++id, done);
    socket.send(JSON.stringify({ id, method, params }));
  });
  await send('Network.enable');
  await send('Page.enable');
  if (isPlain) {
    await send('Page.addScriptToEvaluateOnNewDocument', { source: 'delete Intl.v8BreakIterator;' });
  }
  await send('Page.navigate', { url });
  return {
    asked,
    send,
    run: async (expression) =>
      (await send('Runtime.evaluate', { expression, awaitPromise: true, returnByValue: true }))
        ?.result?.value,
    close: async () => {
      send('Browser.close');
      await ended;
    },
  };
}

/// True once [expression] is, within [seconds].
async function until(page, expression, seconds) {
  for (let i = 0; i < seconds * 5; i++) {
    if (await page.run(expression)) return true;
    await sleep(200);
  }
  return false;
}

const isDrawn = "!!document.querySelector('flt-glass-pane, flutter-view')";

async function check(name, isPlain) {
  const problems = [];
  const profile = fs.mkdtempSync(path.join(os.tmpdir(), 'sheephead-offline-'));
  const server = await serve();
  const url = `http://localhost:${server.address().port}/`;

  const first = await open(profile, url, isPlain);
  if (!(await until(first, isDrawn, 30))) problems.push('did not open even with a connection');
  if (!(await until(first, '!!navigator.serviceWorker?.controller', 20))) {
    problems.push('kept no copy for offline');
  }
  await first.close();
  server.closeAllConnections();
  await new Promise((done) => server.close(done));

  const again = await open(profile, `${url}?t=ABCD`, isPlain);
  if (!(await until(again, isDrawn, 15))) problems.push('did not open without a connection');
  await sleep(2000);
  if (process.env.KEEP) {
    const { data } = await again.send('Page.captureScreenshot');
    fs.writeFileSync(path.join(process.env.KEEP, `offline-${name}.png`), Buffer.from(data, 'base64'));
  }
  const fonts = [...first.asked, ...again.asked].filter((u) => u.includes('fonts.gstatic.com'));
  if (fonts.length) problems.push(`needs fonts from elsewhere: ${[...new Set(fonts)].join(' ')}`);
  await again.close();
  fs.rmSync(profile, { recursive: true, force: true, maxRetries: 5, retryDelay: 200 });
  for (const problem of problems) console.error(`✗ ${name}: ${problem}`);
  if (!problems.length) console.log(`✓ ${name}: opens without a connection.`);
  return problems.length === 0;
}

const passed = await Promise.all([check('chrome', false), check('plain', true)]);
process.exit(passed.every(Boolean) ? 0 : 1);
