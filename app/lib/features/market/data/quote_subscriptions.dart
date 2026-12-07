import '../../../core/market_socket.dart';

class QuoteSubscriptions {
  QuoteSubscriptions(this.socket);

  final MarketSocket socket;
  final _market = <String>{};
  final _details = <String, int>{};
  final _sent = <String>{};
  Object? _connection;

  void replaceMarket(Iterable<String> symbols) {
    _market
      ..clear()
      ..addAll(symbols);
    replay();
  }

  void openDetails(String symbol) {
    _details.update(symbol, (count) => count + 1, ifAbsent: () => 1);
    replay();
  }

  void closeDetails(String symbol) {
    final count = _details[symbol] ?? 0;
    if (count <= 1) {
      _details.remove(symbol);
    } else {
      _details[symbol] = count - 1;
    }
    replay();
  }

  void replay() {
    final connection = socket.readyConnection;
    if (!identical(connection, _connection)) {
      _connection = connection;
      _sent.clear();
    }
    if (connection == null) return;

    final desired = {..._market, ..._details.keys};
    for (final symbol in _sent.difference(desired)) {
      socket.send('unsubscribe', symbol);
      _sent.remove(symbol);
    }
    for (final symbol in desired.difference(_sent)) {
      socket.send('subscribe', symbol);
      _sent.add(symbol);
    }
  }
}
