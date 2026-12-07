# MarketPulse

MarketPulse is a Flutter starter project for tracking a fictional stock market. It includes a live market overview, a saved watchlist, symbol and company search, quote details with an interactive historical chart, sample portfolio valuation, and display preferences.

| Directory | Contents |
| --- | --- |
| `app/` | Android and iOS Flutter project, feature modules, and tests |
| `mock_server/` | Standalone Dart market-data server |
| `fixtures/` | Original JSON fixture with 30 fictional equities and 30 historical prices per equity |

## Run locally

Use Flutter 3.41 with Dart 3.11 or a compatible toolchain. From the repository root, start the server in its own terminal.

```sh
dart mock_server/bin/server.dart
```

Open `app/` in Android Studio with the Flutter plugin installed, select an Android emulator or iOS simulator, and run `lib/main.dart`. The equivalent terminal commands are:

```sh
cd app
flutter pub get
flutter run
```

The app uses port 8080. The Android emulator uses `10.0.2.2` to reach the host. The iOS simulator uses `127.0.0.1`. For a different local port, start the mock server with `--port=8081` and run Flutter with `--dart-define=MARKET_URL=http://10.0.2.2:8081` on Android, or use `127.0.0.1` on iOS. The server binds to IPv4 loopback and targets emulators and simulators.

## Tests

Run from `app/`. The tests create their own Hive storage and the socket tests use a local server on an ephemeral port.

```sh
flutter analyze
flutter test --exclude-tags diagnostic
flutter test --tags diagnostic --reporter expanded
```

The baseline suite checks model parsing, repository requests, watchlist persistence, BLoC states, navigation, WebSocket subscription operations, and the mock server’s failure modes. The diagnostic suite checks recovery after repeated interruptions, overlapping subscriptions during connection startup, and delayed, duplicate, and out-of-order delivery.

## Streaming behavior

The app retries failed connections with capped exponential backoff and jitter. Settings also offers a manual reconnect action. Market and quote-detail views share one subscription per symbol on each connection. The app compares timestamps first and uses sequence numbers to break ties. This allows a newer quote with a reset sequence to replace an older quote, and protects live prices when a REST snapshot arrives late.

The controlled recovery test checks that quotes are resubscribed within five seconds of service restoration. The last known prices stay visible while the app remains open. Hive stores watchlist and display preferences, and quotes and history are held in memory. See the [mock server guide](mock_server/README.md) for scenario controls.

## Dependencies

Flutter Material 3, flutter_bloc, Equatable, Dio, GoRouter, GetIt, Hive, path_provider, web_socket_channel, and fl_chart. The tests use flutter_test, bloc_test, and mocktail.

The direct pub packages use MIT, BSD-style, or Apache-2.0 licenses. MarketPulse’s launcher mark and fixture are original to this project.
# marketpulse
