import 'dart:async';
import 'dart:io';

import 'package:bloc_test/bloc_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:marketpulse/core/market_socket.dart';
import 'package:marketpulse/features/market/data/quote_json.dart';
import 'package:marketpulse/features/market/data/quote_repository.dart';
import 'package:marketpulse/features/market/data/quote_subscriptions.dart';
import 'package:marketpulse/features/market/domain/quote.dart';
import 'package:marketpulse/features/market/presentation/market_cubit.dart';
import 'package:marketpulse/features/watchlist/data/watchlist_store.dart';
import 'package:marketpulse/features/watchlist/presentation/watchlist_cubit.dart';
import 'package:mocktail/mocktail.dart';

class MockRepository extends Mock implements QuoteRepository {}

class MockSocket extends Mock implements MarketSocket {}

const quotePayload = {
  'symbol': 'AVLX',
  'name': 'Avelix Solar',
  'price': 105,
  'previousClose': 100,
  'open': 99,
  'high': 106,
  'low': 98,
  'volume': 195032,
  'timestamp': '2026-01-30T16:00:00Z',
  'sequence': 42,
};
final quote = parseQuote(quotePayload);

void main() {
  test('parses a quote and calculates signed movement', () {
    expect(quote.symbol, 'AVLX');
    expect(quote.timestamp.isUtc, isTrue);
    expect(quote.sequence, 42);
    expect(quote.change, 5);
    expect(quote.percent, 5);
  });

  late MockRepository repository;
  setUp(() {
    repository = MockRepository();
    final socket = MockSocket();
    when(socket.connect).thenAnswer((_) async {});
    when(socket.close).thenAnswer((_) async {});
    when(() => repository.socket).thenReturn(socket);
    when(() => repository.subscriptions).thenReturn(QuoteSubscriptions(socket));
    when(
      () => repository.updates,
    ).thenAnswer((_) => const Stream<Quote>.empty());
    when(
      () => repository.statuses,
    ).thenAnswer((_) => const Stream<ConnectionStatus>.empty());
  });

  blocTest<MarketCubit, MarketState>(
    'moves from loading to ready with quotes indexed by symbol',
    build: () {
      when(repository.snapshot).thenAnswer((_) async => [quote]);
      return MarketCubit(repository);
    },
    act: (cubit) => cubit.load(),
    expect: () => [
      const MarketState(),
      MarketState(phase: MarketPhase.ready, quotes: {'AVLX': quote}),
    ],
  );

  blocTest<MarketCubit, MarketState>(
    'reports an unavailable snapshot',
    build: () {
      when(repository.snapshot).thenThrow(StateError('offline'));
      return MarketCubit(repository);
    },
    act: (cubit) => cubit.load(),
    expect: () => [
      const MarketState(),
      const MarketState(phase: MarketPhase.failed),
    ],
  );

  test('a late REST snapshot preserves a newer streamed quote', () async {
    final updates = StreamController<Quote>();
    final snapshot = Completer<List<Quote>>();
    when(() => repository.updates).thenAnswer((_) => updates.stream);
    when(repository.snapshot).thenAnswer((_) => snapshot.future);
    final cubit = MarketCubit(repository);
    addTearDown(() async {
      await cubit.close();
      await updates.close();
    });

    final loading = cubit.load();
    final received = cubit.stream.firstWhere(
      (state) => state.quotes['AVLX'] == quote,
    );
    updates.add(quote);
    await received;
    snapshot.complete([
      parseQuote({...quotePayload, 'price': 103, 'sequence': 41}),
    ]);
    await loading;

    expect(cubit.state.phase, MarketPhase.ready);
    expect(cubit.state.quotes['AVLX'], quote);
  });

  test('watchlist adds, removes, and survives reopening the box', () async {
    final directory = await Directory.systemTemp.createTemp('marketpulse');
    addTearDown(() async {
      await Hive.close();
      await directory.delete(recursive: true);
    });
    Hive.init(directory.path);
    final box = await Hive.openBox<dynamic>('preferences');
    final cubit = WatchlistCubit(WatchlistStore(box));
    await cubit.toggle('ELVO');
    await cubit.toggle('AVLX');
    expect(cubit.state, ['BRVN', 'CEND', 'ELVO']);
    await cubit.close();
    await box.close();
    final reopened = await Hive.openBox<dynamic>('preferences');
    expect(WatchlistStore(reopened).read(), ['BRVN', 'CEND', 'ELVO']);
  });
}
