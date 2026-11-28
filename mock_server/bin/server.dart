import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

const scenarios = {
  'normal',
  'temporary',
  'repeated',
  'delayed',
  'duplicate',
  'out-of-order',
  'sequence-reset',
  'sequence-continue',
};

Future<void> main(List<String> args) async {
  String option(String key, String fallback) =>
      args
          .where((arg) => arg.startsWith('--$key='))
          .map((arg) => arg.substring(key.length + 3))
          .firstOrNull ??
      fallback;

  final fixture = File.fromUri(
    Platform.script.resolve('../../fixtures/market_data.json'),
  );
  final rows = (jsonDecode(await fixture.readAsString()) as List)
      .cast<Map<String, dynamic>>();
  final quotes = {for (final row in rows) row['symbol'] as String: row};
  final intervalMs = int.parse(option('interval-ms', '1000'));
  final outageMs = int.parse(option('outage-ms', '${intervalMs * 2}'));
  if (intervalMs < 25) throw ArgumentError('Minimum interval is 25 ms.');
  if (outageMs < 0) throw ArgumentError('Outage duration cannot be negative.');
  final market = MarketServer(quotes, intervalMs, outageMs: outageMs);
  final server = await HttpServer.bind(
    InternetAddress.loopbackIPv4,
    int.parse(option('port', '8080')),
  );
  print('MarketPulse listening on http://127.0.0.1:${server.port}');
  Timer.periodic(
    Duration(milliseconds: market.intervalMs),
    (_) => market.tick(),
  );
  await for (final request in server) {
    unawaited(
      market
          .handle(request)
          .catchError((Object error) => stderr.writeln(error)),
    );
  }
}

class MarketServer {
  MarketServer(this.quotes, this.intervalMs, {int? outageMs})
    : outageMs = outageMs ?? intervalMs * 2,
      history = {
        for (final entry in quotes.entries)
          entry.key: entry.value.remove('history') as List,
      };

  final Map<String, Map<String, dynamic>> quotes;
  final Map<String, List> history;
  final int intervalMs;
  final int outageMs;
  final random = Random(445);
  final clients = <Client>{};
  String scenario = 'normal';
  int step = 0;
  DateTime? unavailableUntil;

  Future<void> handle(HttpRequest request) async {
    final path = request.uri.pathSegments;
    if (request.uri.path == '/ws' &&
        WebSocketTransformer.isUpgradeRequest(request)) {
      if (unavailableUntil?.isAfter(DateTime.now()) ?? false) {
        request.response.statusCode = 503;
        await request.response.close();
        return;
      }
      final client = Client(await WebSocketTransformer.upgrade(request));
      clients.add(client);
      print('connect (${clients.length} clients)');
      void disconnect() {
        if (clients.remove(client))
          print('disconnect (${clients.length} clients)');
      }

      client.socket.listen(
        (message) {
          if (message is! String) return;
          final Object? command;
          try {
            command = jsonDecode(message);
          } on FormatException {
            return;
          }
          if (command is! Map || !quotes.containsKey(command['symbol'])) return;
          final symbol = command['symbol'] as String;
          switch (command['op']) {
            case 'subscribe':
              client.symbols.add(symbol);
            case 'unsubscribe':
              client.symbols.remove(symbol);
            default:
              return;
          }
          print(
            '${command['op']} $symbol active=${client.symbols.where((item) => item == symbol).length}',
          );
        },
        onDone: disconnect,
        onError: (Object _) => disconnect(),
      );
      return;
    }

    final response = request.response;
    response.headers.contentType = ContentType.json;
    Object body = {'error': 'Unknown endpoint'};
    response.statusCode = 404;
    if (request.method == 'GET' && request.uri.path == '/health') {
      response.statusCode = 200;
      body = {
        'scenario': scenario,
        'clients': clients.length,
        'subscriptions': [for (final client in clients) client.symbols],
      };
    } else if (request.method == 'GET' && request.uri.path == '/quotes') {
      response.statusCode = 200;
      body = quotes.values.toList();
    } else if (request.method == 'GET' &&
        path.length == 2 &&
        path.first == 'history' &&
        history.containsKey(path.last)) {
      response.statusCode = 200;
      body = history[path.last]!;
    } else if (request.method == 'POST' &&
        path.length == 2 &&
        path.first == 'scenario' &&
        scenarios.contains(path.last)) {
      scenario = path.last;
      step = 0;
      unavailableUntil = null;
      for (final client in clients) {
        client.held.clear();
      }
      response.statusCode = 200;
      body = {
        'scenario': scenario,
        'intervalMs': intervalMs,
        'outageMs': outageMs,
      };
      print('scenario $scenario');
    }
    response.write(jsonEncode(body));
    await response.close();
  }

  void tick() {
    if (clients.isEmpty) return;
    step++;
    final interruption = switch (scenario) {
      'temporary' || 'sequence-reset' || 'sequence-continue' => step == 3,
      'repeated' => const [3, 6, 9].contains(step),
      _ => false,
    };
    if (interruption) {
      unavailableUntil = DateTime.now().add(Duration(milliseconds: outageMs));
      for (final client in clients.toList()) {
        clients.remove(client);
        unawaited(client.socket.close(4001, 'Simulated interruption'));
      }
      print('interruption at tick $step');
      if (scenario == 'sequence-reset') {
        for (final quote in quotes.values) {
          quote['sequence'] = 0;
        }
      }
      return;
    }
    final symbols = clients.expand((client) => client.symbols).toSet();
    for (final symbol in symbols) {
      final quote = quotes[symbol]!;
      final price = max(
        0.01,
        ((quote['price'] as num) *
                    (1 + (random.nextDouble() - .5) * .004) *
                    100)
                .round() /
            100,
      );
      quote['price'] = price;
      quote['high'] = max(quote['high'] as num, price);
      quote['low'] = min(quote['low'] as num, price);
      quote['volume'] = (quote['volume'] as int) + random.nextInt(4000);
      quote['sequence'] = (quote['sequence'] as int) + 1;
      quote['timestamp'] = DateTime.now().toUtc().toIso8601String();
    }
    for (final client in clients) {
      for (final symbol in client.symbols) {
        final frame = jsonEncode(quotes[symbol]);
        if (scenario == 'delayed' || scenario == 'out-of-order') {
          final previous = client.held.remove(symbol);
          if (previous == null) {
            client.held[symbol] = frame;
            continue;
          }
          if (scenario == 'delayed') {
            client.socket.add(previous);
            client.held[symbol] = frame;
            continue;
          }
          client.socket.add(frame);
          client.socket.add(previous);
          continue;
        }
        client.socket.add(frame);
        if (scenario == 'duplicate') client.socket.add(frame);
      }
    }
  }
}

class Client {
  Client(this.socket);
  final WebSocket socket;
  final symbols = <String>[];
  final held = <String, String>{};
}
