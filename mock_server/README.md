# MarketPulse mock server

Run `dart mock_server/bin/server.dart --port=8080 --interval-ms=1000` from the repository root. Both flags are optional. Use `--outage-ms=2000` to set how long the server rejects handshakes after each interruption. The server requires Dart 3.11 and has no package dependencies. It reads the JSON fixture relative to its source file.

| Endpoint | Behavior |
| --- | --- |
| `GET /quotes` | Current quote snapshot for all symbols |
| `GET /history/AVLX` | Historical daily prices for a symbol |
| `GET /health` | Scenario, connection count, and active symbols per connection |
| `WS /ws` | Live JSON quote frames |
| `POST /scenario/<name>` | Select a scenario and reset its tick counter |

On a WebSocket connection, send `{"op":"subscribe","symbol":"AVLX"}` to subscribe or `{"op":"unsubscribe","symbol":"AVLX"}` to unsubscribe. Frames include a UTC timestamp and a sequence number per symbol. The server logs connections, subscription changes, and simulated interruptions.

```sh
curl -X POST http://127.0.0.1:8080/scenario/out-of-order
curl http://127.0.0.1:8080/health
curl -X POST http://127.0.0.1:8080/scenario/normal
```

| Scenario | Behavior after selection |
| --- | --- |
| `normal` | Sends each update immediately |
| `temporary` | Disconnects clients on tick 3 |
| `repeated` | Disconnects clients on ticks 3, 6, and 9 |
| `delayed` | Holds each update for one interval |
| `duplicate` | Sends each frame twice |
| `out-of-order` | Sends the second frame of each pair before the first |
| `sequence-reset` | Disconnects clients on tick 3 and resets all sequence counters to zero |
| `sequence-continue` | Disconnects clients on tick 3 and preserves sequence counters |

Ticks advance while at least one client is connected. During an interruption, new WebSocket handshakes receive HTTP 503 for two update intervals by default. REST remains available. Select `normal` to clear the outage and queued frames. Restart the server to restore initial prices and sequence counters. With the same subscriptions and tick order, the fixed random seed reproduces the price movements.
