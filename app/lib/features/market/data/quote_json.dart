import '../domain/quote.dart';

Quote parseQuote(Map<String, dynamic> json) => Quote(
  symbol: json['symbol'] as String,
  name: json['name'] as String,
  price: (json['price'] as num).toDouble(),
  previousClose: (json['previousClose'] as num).toDouble(),
  open: (json['open'] as num).toDouble(),
  high: (json['high'] as num).toDouble(),
  low: (json['low'] as num).toDouble(),
  volume: json['volume'] as int,
  timestamp: DateTime.parse(json['timestamp'] as String),
  sequence: json['sequence'] as int,
);
