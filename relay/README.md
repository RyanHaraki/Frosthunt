# Frosthunt invite relay

Players need only the game. Each client opens an outbound WebSocket connection to the same Cloudflare Worker. The host runs the hunt. One Durable Object routes packets for each six-character code. It holds up to three guests and closes their connections when the host leaves.

## Local development

Use Node.js 22.19 or later. Run these commands from `relay/`.

```sh
npm ci
npm test
npm run dev
```

The tests start an isolated Worker on port 18790. They check room ownership, capacity, routing, peer IDs, disconnects and frame limits. Local close handshakes can take about 20 seconds.

Run the following command from the repository root in two terminals. Select **Host hunt** on one client. Enter the code under **Join hunt** on the other.

```sh
FROSTHUNT_RELAY=ws://127.0.0.1:8787 godot --path Frosthunt
```

Only debug builds read this override. Keep local development on loopback.

## Deployment

Run these commands from `relay/` with access to the Cloudflare account for Frosthunt.

```sh
npx wrangler login
npm run deploy
```

Verify the published hostname against `RELAY` in `Frosthunt/hunt.gd`. Use `wss://` without a trailing slash. If the hostname changes, update the game and rebuild both clients. Test a new hunt across separate networks. A deployment can disconnect live hunts.

## Access and limits

- Share codes only with trusted players. Anyone with the active code can request a seat. Avoid logging request paths because they contain invite codes.
- The relay accepts versioned paths under `/v1/host/` and `/v1/join/`. It assigns peer IDs and replaces each packet’s destination header with the sender ID. Only the host can address guests.
- The Worker limits connection attempts to 30 per minute per source IP at each Cloudflare location. Each sender has a 300-frame/s and 1 MiB/s budget with burst capacity. A single frame can contain up to 1 MiB including its header.
- The Worker uses SQLite-backed Durable Objects with WebSocket hibernation. It stores no hunt state in a database. Check the [Cloudflare usage limits](https://developers.cloudflare.com/durable-objects/platform/pricing/) before long sessions. The free plan has daily quotas.

## Four-player integration test

Import the game first. Run from the repository root with the local relay running.

```sh
FROSTHUNT_RELAY=ws://127.0.0.1:8787 python3 tests/invites.py
```

Omit the environment variable to test the deployed relay. Set GODOT to the executable path if needed.

## Restart tests

Run these commands from the repository root. The first test needs the local relay. The second uses ENet on loopback.

```sh
python3 tests/restart.py
python3 tests/restart.py --lan
```

Both tests click **Hunt again** in each order. They verify that the host can play alone while the guest waits. They also check health, scores and movement after both restarts.
