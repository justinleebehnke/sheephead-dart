# Deploying the Sheephead server

The server is `packages/sheephead_server`. It runs at **https://api.sheephead.club**:
HTTP for opening and joining tables, and WebSockets (`wss://`) on the same host for
play. Friends connect with the terminal client; later the web app at
`play.sheephead.club` will use the same API.

## Before you start

- Tables live in the server's memory. A restart ends every game in progress, and
  there must be exactly one server. `fly.toml` is set up for that; don't scale it up.
- Never start the server with `--test-mode` outside tests. It accepts stacked deals
  and fixed seeds.
- There are no accounts yet. Anyone who knows the address can open tables, and anyone
  with a table code can take an open seat.

## Quick option: play tonight from your own computer

```bash
dart run packages/sheephead_server/bin/server.dart --port 8080
cloudflared tunnel --url http://localhost:8080   # prints a public https://… address
```

Everyone uses the printed address with `--server`. It stops when your computer or
the tunnel stops.

## Permanent option: Fly.io

One-time setup:

```bash
brew install flyctl            # or see https://fly.io/docs/flyctl/install/
fly auth login
fly launch --copy-config --no-deploy   # uses fly.toml; pick a unique app name if
                                       # "sheephead-api" is taken, and update fly.toml
fly volumes create sheephead_data --region ord --size 1   # where tables are kept
fly deploy
fly scale count 1 --yes                 # fly launch creates TWO machines; tables
fly machine list                        # would vanish between requests. Expect one.
```

Check it: `curl -i https://sheephead-api.fly.dev/tables/TEST` should return
`404 {"error":"No table \"TEST\"."}`.

### Point api.sheephead.club at it

```bash
fly certs add api.sheephead.club
```

Then add the DNS record Fly shows you at your domain registrar, normally a
`CNAME api → sheephead-api.fly.dev`. Wait for `fly certs show api.sheephead.club`
to report the certificate as issued.

### Later deploys

```bash
./tool/test_all.sh && ./tool/check_image.sh && fly deploy --build-arg BUILD=$(git rev-parse --short HEAD)
```

`curl https://api.sheephead.club/about` then shows the version and the commit
that is live. Bump `sheepheadVersion` (packages/sheephead_protocol/lib/src/version.dart)
whenever the server or the wire format changes; the web app shows which server
version it expects next to the one the server reports.

`check_image.sh` builds the production image, runs it, and plays a hand against
it over HTTP and WebSockets. After deploying, the same spec can check the live server:
`SHEEPHEAD_SERVER=https://api.sheephead.club dart test test/specs/deployed_server.test.dart`
(from `packages/sheephead_acceptance`).

Tables are saved on the `sheephead_data` volume (mounted at `/data`), so a
deploy or restart no longer ends games: players' clients reconnect and the game
carries on. **Once**, before the first deploy that includes this, create the
volume: `fly volumes create sheephead_data --region ord --size 1` (deploy fails
without it). Keep exactly one machine — a volume belongs to one machine.
`fly logs` shows the server's output.

## The client for friends

Friends need the terminal client. Build a single program on each operating system:

```bash
./tool/build_client.sh        # → build/sheephead-<os>-<arch>
```

Send them the file. They run:

```bash
./sheephead-macos-arm64 --server https://api.sheephead.club --join ABCD --name Sam
```

On macOS they may need to allow it once: right-click → Open, or run
`xattr -d com.apple.quarantine sheephead-macos-arm64`.

To open a table yourself: `--server https://api.sheephead.club --ai <0-3>`. The table
code appears at the bottom of every screen.

## The web app (play.sheephead.club)

`apps/sheephead_web` is a Flutter web app: play the computer offline (the engine
runs in the browser), or open and join online tables on `api.sheephead.club`.

Either let Netlify build it from the repo — create a site from the GitHub repo;
`apps/sheephead_web/netlify.toml` sets the base directory, build command and
publish folder (the first build is slow while it downloads Flutter) — or build
here and upload:

```bash
npx netlify-cli login                     # once
cd apps/sheephead_web && npx netlify-cli link && cd -   # once: pick or create the site
./tool/deploy_web.sh                      # draft deploy with a preview URL
./tool/deploy_web.sh --prod               # live
```

Then in Netlify: Domain management → add `play.sheephead.club`. Since the domain's
DNS is already on Netlify, the record is created for you.

To try it against a local server: `flutter run -d chrome --dart-define=API=http://localhost:8080`.
