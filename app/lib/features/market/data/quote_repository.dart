import 'package:dio/dio.dart';

import '../../../core/market_socket.dart';
import '../domain/quote.dart';
import 'quote_json.dart';
import 'quote_subscriptions.dart';

class QuoteRepository {
  QuoteRepository(this.http, this.socket, this.subscriptions);
  final Dio http;
  final MarketSocket socket;
  final QuoteSubscriptions subscriptions;

  Stream<Quote> get updates => socket.frames.map(parseQuote);
  Stream<ConnectionStatus> get statuses => socket.statuses;

  Future<List<Quote>> snapshot() async {
    final response = await http.get<List<dynamic>>('/quotes');
    return response.data!.cast<Map<String, dynamic>>().map(parseQuote).toList();
  }

  Future<List<PricePoint>> history(String symbol) async {
    final response = await http.get<List<dynamic>>(
      '/history/${Uri.encodeComponent(symbol)}',
    );
    return response.data!
        .cast<Map<String, dynamic>>()
        .map(
          (row) => PricePoint(
            DateTime.parse(row['timestamp'] as String),
            (row['price'] as num).toDouble(),
          ),
        )
        .toList();
  }
}
