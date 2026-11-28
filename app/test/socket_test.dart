import 'package:flutter_test/flutter_test.dart';

import 'support/test_market.dart';

void main() {
  late TestMarket market;
  setUp(() async => market = await TestMarket.start());
  tearDown(() async => market.close());

  test(
    'repository reads the complete quote catalog and historical prices',
    () async {
      final repository = market.repository();
      addTearDown(repository.socket.close);
      final quotes = await repository.snapshot();
      expect(quotes, hasLength(30));
      expect(quotes.map((quote) => quote.symbol).toSet(), hasLength(30));
      for (final quote in quotes) {
        expect(quote.price, inInclusiveRange(quote.low, quote.high));
        final history = await repository.history(quote.symbol);
        expect(history, hasLength(30));
        expect(history.last.price, quote.price);
        expect(history[history.length - 2].price, quote.previousClose);
        expect(history.last.timestamp, quote.timestamp);
      }
    },
  );

  test('connects, subscribes, processes a quote and unsubscribes', () async {
    final repository = market.repository();
    addTearDown(repository.socket.close);
    await repository.socket.connect();
    repository.subscriptions.openDetails('AVLX');
    await market.poll(
      () => market.server.clients.single.symbols.contains('AVLX'),
    );
    final received = repository.updates.first;
    market.server.tick();
    final quote = await received.timeout(const Duration(seconds: 3));
    expect(quote.symbol, 'AVLX');
    expect(quote.sequence, 1);
    expect(quote.price, inInclusiveRange(quote.low, quote.high));
    repository.subscriptions.closeDetails('AVLX');
    await market.poll(() => market.server.clients.single.symbols.isEmpty);
  });

  for (final scenario in ['delayed', 'duplicate', 'out-of-order']) {
    test(
      'mock scenario $scenario produces the documented frame order',
      () async {
        final repository = market.repository();
        addTearDown(repository.socket.close);
        await market.scenario(scenario);
        await repository.socket.connect();
        repository.subscriptions.openDetails('AVLX');
        await market.poll(
          () => market.server.clients.single.symbols.isNotEmpty,
        );
        final firstTwo = repository.updates
            .take(2)
            .map((quote) => quote.sequence)
            .toList();
        for (var i = 0; i < 3; i++) {
          market.server.tick();
        }
        expect(
          await firstTwo.timeout(const Duration(seconds: 3)),
          switch (scenario) {
            'delayed' => [1, 2],
            'duplicate' => [1, 1],
            _ => [2, 1],
          },
        );
      },
    );
  }

  for (final scenario in [
    'temporary',
    'repeated',
    'sequence-reset',
    'sequence-continue',
  ]) {
    test(
      'mock scenario $scenario interrupts and resumes with the expected sequence',
      () async {
        await market.scenario(scenario);
        final disruptions = scenario == 'repeated' ? 3 : 1;
        for (var i = 0; i <= disruptions; i++) {
          final repository = market.repository();
          addTearDown(repository.socket.close);
          await repository.socket.connect();
          repository.subscriptions.openDetails('AVLX');
          await market.poll(
            () => market.server.clients.single.symbols.isNotEmpty,
          );
          final next = repository.updates.first;
          market.server.tick();
          final quote = await next.timeout(const Duration(seconds: 3));
          expect(quote.sequence, scenario == 'sequence-reset' ? 1 : 1 + i * 2);
          if (i < disruptions) {
            market.server.tick();
            market.server.tick();
            expect(market.server.clients, isEmpty);
            await market.poll(
              () => !market.server.unavailableUntil!.isAfter(DateTime.now()),
            );
          }
        }
      },
    );
  }
}
