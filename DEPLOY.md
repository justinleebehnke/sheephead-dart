# Deploying the Sheephead server

The server is `packages/sheephead_server`. It runs at **https://api.sheephead.club**:
HTTP for opening and joining tables, and WebSockets (`wss://`) on the same host for
play. Friends connect with the terminal client; later the web app at
`sheephead.club` will use the same API.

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

## The web app (sheephead.club)

`apps/sheephead_web` is a Flutter web app: play the computer offline (the engine
runs in the browser), or open and join online tables on `api.sheephead.club`.

It is hosted on Cloudflare (`apps/sheephead_web/wrangler.jsonc`): plain files on the
free plan, with no badge on the page.

```bash
npx wrangler@4 login                      # once
./tool/deploy_web.sh                      # a preview URL
./tool/deploy_web.sh --prod               # live
```

The app keeps a copy of itself on the device and opens from it when there is no
connection (`offline/offline.js`). `tool/build_web.sh` makes a build that can do this; a
plain `flutter build web` cannot. `node tool/check_offline.mjs` proves it in a real
Chrome with the server stopped; CI and `deploy_web.sh` both run it.

### Moving the domain from Netlify to Cloudflare (once)

Netlify runs the DNS for the whole domain, so the game server and the sign-in emails
move too. Nothing changes for players until step 4.

1. Run `./tool/deploy_web.sh --prod` and play a hand at the `workers.dev` address it
   prints, offline and online.
2. In Cloudflare, add the site `sheephead.club` (Free plan). Compare the records it
   finds with Netlify's DNS page and add any that are missing. Set **every** record to
   "DNS only" (grey cloud). Besides the website's own (`@`, `www`, `play`) there must be:

   | Type  | Name                | Value                            |
   |-------|---------------------|----------------------------------|
   | A     | `api`               | 66.241.125.62                    |
   | AAAA  | `api`               | 2a09:8280:1::227:b6dd:0          |
   | CNAME | `send`              | send.forge.rmta.net              |
   | TXT   | `_dmarc`            | v=DMARC1; p=none;                |
   | TXT   | `resend._domainkey` | p=MIGf… (copy it from Netlify)   |

3. At Namecheap, set the domain's nameservers to the two Cloudflare names. Wait until
   Cloudflare says "Active", then check that the old site, an online table and a sign-in
   email all still work. To undo, put Netlify's nameservers back
   (`dns1`–`dns4.p03.nsone.net`).
   *Done 2026-12-28.*
4. Do the same for `sheephead.club`: delete its two A records, then add it to the
   `sheephead` Worker under Settings → Domains & Routes → Custom domain. Turn on
   "Always Use HTTPS" (SSL/TLS → Edge Certificates). *Added 2026-12-28.*
5. Two days after step 3 (from the evening of 2026-12-30), when no network still asks
   Netlify's DNS, move `play` over. In this order:
   1. `./tool/deploy_web.sh --prod`. The build sends anyone who opens
      `play.sheephead.club` to `sheephead.club` with their stars, settings and seats.
      Until `play` is on Cloudflare this changes nothing.
   2. Delete the two `play` A records and add `play.sheephead.club` as a second custom
      domain. Open it in a browser with stars: they should arrive at `sheephead.club`.
   3. Deploy the server (see above), so sign-in emails open `sheephead.club`.
   4. Replace the `www` records with a redirect to `sheephead.club`.
6. Leave the Netlify sites and DNS zone in place for a week before deleting them.
   `app.sheephead.club`, an older client, is on Netlify too and goes with them.
7. Keep `play` handing players over for a few months. A plain redirect would leave their
   saved stars behind.

To try it against a local server: `flutter run -d chrome --dart-define=API=http://localhost:8080`.
