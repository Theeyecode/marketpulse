import 'package:flutter_test/flutter_test.dart';
import 'package:marketpulse/core/market_socket.dart';
import 'package:marketpulse/features/market/presentation/market_cubit.dart';

import 'support/test_market.dart';

void main() {
  late TestMarket market;
  setUp(() async => market = await TestMarket.start());
  tearDown(() async => market.close());

  test(
    'deduplicates subscriptions opened before and after the handshake',
    () async {
      final repository = market.repository();
      addTearDown(repository.socket.close);

      final opening = repository.socket.connect();
      final concurrent = repository.socket.connect();
      repository.subscriptions.replaceMarket(['AVLX']);
      repository.subscriptions.openDetails('AVLX');
      repository.subscriptions.openDetails('BRVN');
      repository.subscriptions.closeDetails('BRVN');
      await Future.wait([opening, concurrent]);
      repository.subscriptions.openDetails('AVLX');
      repository.subscriptions.replay();
      repository.subscriptions.replay();
      repository.subscriptions.openDetails('CEND');
      await market.poll(
        () => market.server.clients.any(
          (client) => client.symbols.contains('CEND'),
        ),
      );
      final client = market.server.clients.single;
      expect(client.symbols, ['AVLX', 'CEND']);

      repository.subscriptions.replaceMarket([]);
      repository.subscriptions.closeDetails('AVLX');
      repository.subscriptions.closeDetails('CEND');
      await market.poll(() => !client.symbols.contains('CEND'));
      expect(client.symbols, ['AVLX']);
      repository.subscriptions.closeDetails('AVLX');
      await market.poll(() => client.symbols.isEmpty);
    },
    tags: 'diagnostic',
  );

  for (final scenario in ['delayed', 'out-of-order', 'duplicate']) {
    test('records displayed sequence under $scenario delivery', () async {
      await market.scenario(scenario);
      final cubit = MarketCubit(market.repository());
      addTearDown(cubit.close);
      await cubit.load();
      await market.poll(
        () => market.server.clients.any(
          (client) => client.symbols.contains('AVLX'),
        ),
      );
      final observed = <int>[];
      final observer = cubit.stream
          .map((state) => state.quotes['AVLX']!.sequence)
          .distinct()
          .listen(observed.add);
      addTearDown(observer.cancel);
      for (var i = 0; i < 3; i++) {
        market.server.tick();
      }
      if (scenario == 'delayed') {
        await market.poll(() => observed.length >= 2);
        expect(observed.take(2), [1, 2]);
      } else if (scenario == 'duplicate') {
        await market.poll(() => observed.contains(3));
        expect(observed, [1, 2, 3]);
      } else {
        await market.poll(() => observed.contains(2));

        await Future<void>.delayed(const Duration(milliseconds: 200));

        expect(observed, [2]);
        expect(cubit.state.quotes['AVLX']!.sequence, 2);
      }
    }, tags: 'diagnostic');
  }

  test(
    'accepts a newer live quote after the server resets its sequence',
    () async {
      await market.scenario('sequence-reset');
      final cubit = MarketCubit(market.repository());
      addTearDown(cubit.close);
      await cubit.load();
      await market.poll(
        () => market.server.clients.any(
          (client) => client.symbols.contains('AVLX'),
        ),
      );

      market.server.tick();
      market.server.tick();
      await market.poll(() => cubit.state.quotes['AVLX']!.sequence == 2);
      final before = cubit.state.quotes['AVLX']!;

      market.server.tick();
      await market.poll(
        () => market.server.clients.any(
          (client) => client.symbols.contains('AVLX'),
        ),
      );
      market.server.tick();
      await market.poll(() => cubit.state.quotes['AVLX']!.sequence == 1);
      expect(
        cubit.state.quotes['AVLX']!.timestamp.isAfter(before.timestamp),
        isTrue,
      );
    },
    tags: 'diagnostic',
  );

  test('recovers within five seconds after a repeated outage', () async {
    final repository = market.repository();
    final cubit = MarketCubit(repository);
    addTearDown(cubit.close);
    await market.scenario('repeated');
    await cubit.load();
    await market.poll(
      () => market.server.clients.any(
        (client) => client.symbols.contains('AVLX'),
      ),
    );
    for (var outage = 0; outage < 3; outage++) {
      final disconnected = repository.statuses.firstWhere(
        (status) => status == ConnectionStatus.disconnected,
      );
      for (var i = 0; i < 3; i++) {
        market.server.tick();
      }
      await disconnected.timeout(const Duration(seconds: 3));
      if (outage == 2) {
        market.server.unavailableUntil = DateTime.now().add(
          const Duration(seconds: 2),
        );
      }
      final outcome = await repository.statuses
          .firstWhere((status) => status != ConnectionStatus.connecting)
          .timeout(const Duration(seconds: 3));
      expect(
        outcome,
        outage == 2
            ? ConnectionStatus.disconnected
            : ConnectionStatus.connected,
      );
      if (outage < 2) {
        await market.poll(
          () => market.server.clients.any(
            (client) => client.symbols.contains('AVLX'),
          ),
        );
      }
    }
    final restoredAt = market.server.unavailableUntil!;
    await market.poll(() => !restoredAt.isAfter(DateTime.now()));
    await market.poll(
      () => cubit.state.connection == ConnectionStatus.connected,
    );

    await market.poll(
      () => market.server.clients.any(
        (client) => client.symbols.contains('AVLX'),
      ),
    );

    expect(market.server.clients.length, 1);

    final active = market.server.clients
        .expand((client) => client.symbols)
        .where((symbol) => symbol == 'AVLX')
        .length;

    expect(active, 1);
    expect(
      DateTime.now().difference(restoredAt),
      lessThan(const Duration(seconds: 5)),
    );
  }, tags: 'diagnostic');
}
