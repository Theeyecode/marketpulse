import 'package:hive/hive.dart';

class WatchlistStore {
  WatchlistStore(this.box);
  final Box<dynamic> box;

  List<String> read() => List<String>.from(
    box.get('watchlist', defaultValue: ['AVLX', 'BRVN', 'CEND']) as List,
  );

  Future<void> write(List<String> symbols) => box.put('watchlist', symbols);
}
