import '../../../core/market_socket.dart';

class QuoteSubscriptions {
  QuoteSubscriptions(this.socket);
  final MarketSocket socket;
  final _market = <String>[];
  final _details = <String>[];

  void replaceMarket(Iterable<String> symbols) {
    for (final symbol in _market) {
      socket.send('unsubscribe', symbol);
    }
    _market
      ..clear()
      ..addAll(symbols);
    for (final symbol in _market) {
      socket.send('subscribe', symbol);
    }
  }

  void replay() {
    for (final symbol in [..._market, ..._details]) {
      socket.send('subscribe', symbol);
    }
  }

  void openDetails(String symbol) {
    _details.add(symbol);
    socket.send('subscribe', symbol);
  }

  void closeDetails(String symbol) {
    _details.remove(symbol);
    socket.send('unsubscribe', symbol);
  }
}
