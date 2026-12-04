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

### Reading players' feedback

Players send feedback from the table menu; each report is kept on the volume
(`/data/feedback`) with the game state it was sent from. **Once**, set the
maintainer's secret (pick any long random string and keep it private):

```bash
fly secrets set ADMIN_TOKEN=<your-secret>
```

Then read every report, oldest first:

```bash
curl -s "https://api.sheephead.club/feedback?token=<your-secret>" | jq .
```

Without `ADMIN_TOKEN` set, reports are still kept but nobody can read them
over the API.

### Downloading the game archive

Every online game is archived when it ends (and an abandoned one when its
table is dropped after 6 idle hours) in `/data/games`: the table settings and
seed, who sat where (names, never tokens), every move by everyone, and the
final standings. The moves replay the whole game exactly from the seed. With
the same `ADMIN_TOKEN`:

```bash
curl -s "https://api.sheephead.club/games?token=<your-secret>" > games.json
```

### Hands for players to review (Epic H)

Find scenarios on your machine, let look-ahead judge them, upload the review
file, and later download the answers:

```bash
cd packages/sheephead_sim
dart run bin/scenarios.dart 1000000 30000 > scenarios.json
dart run tool/ml/judge.dart scenarios.json 300 > review.json
curl -s -X POST --data-binary @review.json \
  "https://api.sheephead.club/scenarios?token=<your-secret>"
curl -s "https://api.sheephead.club/scenarios/answers?token=<your-secret>" > answers.json
```

Uploading again adds to what is there; a scenario already uploaded (same seed
and decision) is replaced, keeping its answers.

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
