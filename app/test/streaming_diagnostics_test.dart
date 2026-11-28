import 'package:flutter_test/flutter_test.dart';
import 'package:marketpulse/core/market_socket.dart';
import 'package:marketpulse/features/market/presentation/market_cubit.dart';

import 'support/test_market.dart';

void main() {
  late TestMarket market;
  setUp(() async => market = await TestMarket.start());
  tearDown(() async => market.close());

  test(
    'reports concurrent connections and overlapping subscriptions',
    () async {
      final repository = market.repository();
      addTearDown(repository.socket.close);
      await Future.wait([
        repository.socket.connect(),
        repository.socket.connect(),
      ]);
      await market.poll(() => market.server.clients.length >= 2);
      repository.subscriptions.replaceMarket(['AVLX']);
      repository.subscriptions.openDetails('AVLX');
      await market.poll(
        () => market.server.clients.any((client) => client.symbols.length >= 2),
      );
      final active = market.server.clients
          .expand((client) => client.symbols)
          .where((symbol) => symbol == 'AVLX')
          .length;
      // These assertions record baseline observations for the exercise.
      expect(market.server.clients.length, 2);
      expect(active, 2);
    },
    tags: 'diagnostic',
  );

  for (final scenario in ['delayed', 'out-of-order']) {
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
      await market.poll(() => observed.length >= 2);
      expect(observed.take(2), scenario == 'delayed' ? [1, 2] : [2, 1]);
    }, tags: 'diagnostic');
  }

  test(
    'records the outcome when the retry occurs during a repeated outage',
    () async {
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
      await market.poll(
        () => !market.server.unavailableUntil!.isAfter(DateTime.now()),
      );
      expect(cubit.state.connection, ConnectionStatus.disconnected);
    },
    tags: 'diagnostic',
  );
}
