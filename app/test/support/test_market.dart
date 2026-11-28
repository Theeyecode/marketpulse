import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:marketpulse/core/market_socket.dart';
import 'package:marketpulse/features/market/data/quote_repository.dart';
import 'package:marketpulse/features/market/data/quote_subscriptions.dart';

import '../../../mock_server/bin/server.dart';

class TestMarket {
  TestMarket(this.http, this.server, this.dio);
  final HttpServer http;
  final MarketServer server;
  final Dio dio;

  static Future<TestMarket> start() async {
    final rows =
        (jsonDecode(await File('../fixtures/market_data.json').readAsString())
                as List)
            .cast<Map<String, dynamic>>();
    final server = MarketServer({
      for (final row in rows) row['symbol'] as String: row,
    }, 50);
    final http = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    http.listen((request) => unawaited(server.handle(request)));
    return TestMarket(
      http,
      server,
      Dio(BaseOptions(baseUrl: 'http://127.0.0.1:${http.port}')),
    );
  }

  QuoteRepository repository() {
    final socket = MarketSocket(Uri.parse('ws://127.0.0.1:${http.port}/ws'));
    return QuoteRepository(dio, socket, QuoteSubscriptions(socket));
  }

  Future<void> scenario(String name) async => dio.post<void>('/scenario/$name');

  Future<void> poll(bool Function() condition) async {
    final elapsed = Stopwatch()..start();
    while (!condition()) {
      if (elapsed.elapsed > const Duration(seconds: 3)) {
        throw TimeoutException(
          'Expected mock server or client state did not arrive.',
        );
      }
      await Future<void>.delayed(const Duration(milliseconds: 5));
    }
  }

  Future<void> close() async {
    await Future.wait(
      server.clients.toList().map((client) => client.socket.close()),
    );
    await http.close(force: true);
    dio.close(force: true);
  }
}
