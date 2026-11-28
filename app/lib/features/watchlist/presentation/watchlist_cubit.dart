import 'package:flutter_bloc/flutter_bloc.dart';

import '../data/watchlist_store.dart';

class WatchlistCubit extends Cubit<List<String>> {
  WatchlistCubit(this.store) : super(List.unmodifiable(store.read()));
  final WatchlistStore store;

  Future<void> toggle(String symbol) async {
    final next = [...state];
    if (!next.remove(symbol)) next.add(symbol);
    await store.write(next);
    if (!isClosed) emit(List.unmodifiable(store.read()));
  }
}
