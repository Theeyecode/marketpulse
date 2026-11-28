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

The baseline suite checks model parsing, repository requests, watchlist persistence, BLoC states, navigation, WebSocket subscription operations, and the mock server’s failure modes. The diagnostics assert the **current observations** so they can serve as reproducible starting points. A passing diagnostic can confirm that a reliability fault is present.

## Streaming exercise

The app exposes a manual reconnect action in Settings. The baseline uses a single delayed retry per disconnect and displays accepted frames in arrival order. Market and quote-detail flows can request the same symbol, and concurrent reconnect requests can open multiple connections. Under an outage that outlasts the retry, the app may stay disconnected. The current snapshot stays visible while the app remains open. The watchlist and display preferences persist in Hive, while quotes and history are held in memory.

The targets for later engineering work are recovery within five seconds of restoration under controlled conditions, zero duplicate active subscriptions per symbol, and no older update overwriting a newer valid update. The current implementation leaves those targets open. See the [mock server guide](mock_server/README.md) for scenario controls.

## Dependencies

Flutter Material 3, flutter_bloc, Equatable, Dio, GoRouter, GetIt, Hive, path_provider, web_socket_channel, and fl_chart. The tests use flutter_test, bloc_test, and mocktail.

The direct pub packages use MIT, BSD-style, or Apache-2.0 licenses. MarketPulse’s launcher mark and fixture are original to this project.
# marketpulse
