import 'package:equatable/equatable.dart';

class Quote extends Equatable {
  const Quote({
    required this.symbol,
    required this.name,
    required this.price,
    required this.previousClose,
    required this.open,
    required this.high,
    required this.low,
    required this.volume,
    required this.timestamp,
    required this.sequence,
  });

  final String symbol;
  final String name;
  final double price, previousClose, open, high, low;
  final int volume, sequence;
  final DateTime timestamp;

  double get change => price - previousClose;
  double get percent => previousClose == 0 ? 0 : change / previousClose * 100;

  @override
  List<Object> get props => [
    symbol,
    name,
    price,
    previousClose,
    open,
    high,
    low,
    volume,
    timestamp,
    sequence,
  ];
}

class PricePoint {
  const PricePoint(this.timestamp, this.price);
  final DateTime timestamp;
  final double price;
}
