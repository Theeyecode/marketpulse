import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/market_socket.dart';
import '../../../core/market_widgets.dart';
import 'market_cubit.dart';

class OverviewPage extends StatelessWidget {
  const OverviewPage({super.key});

  @override
  Widget build(BuildContext context) {
    final connection = context.select(
      (MarketCubit cubit) => cubit.state.connection,
    );
    final theme = Theme.of(context);
    return MarketContent(
      builder: (quotes) {
        if (quotes.isEmpty) {
          return const Center(child: Text('No market quotes available.'));
        }
        final ranked = quotes.values.toList()
          ..sort((a, b) => b.percent.compareTo(a.percent));
        final advancing = ranked.where((quote) => quote.change > 0).length;
        final declining = ranked.where((quote) => quote.change < 0).length;
        return MarketList(
          children: [
            Card(
              color: theme.colorScheme.primaryContainer,
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Simulated market',
                      style: theme.textTheme.headlineMedium,
                    ),
                    const SizedBox(height: 8),
                    Text(
                      '$advancing advancing · $declining declining · ${ranked.length - advancing - declining} unchanged',
                    ),
                    const SizedBox(height: 8),
                    Text(
                      connection == ConnectionStatus.connected
                          ? 'Live simulation'
                          : 'Streaming ${connection.name}',
                    ),
                  ],
                ),
              ),
            ),
            const SectionTitle('Indices'),
            LayoutBuilder(
              builder: (context, constraints) {
                final groups = [
                  ('Pulse Composite', quotes.values.toList()),
                  ('Pulse Growth', quotes.values.take(15).toList()),
                  ('Pulse Select', quotes.values.skip(15).toList()),
                ];
                final width = constraints.maxWidth >= 620
                    ? constraints.maxWidth / 3
                    : constraints.maxWidth;
                return Wrap(
                  children: [
                    for (final (name, group) in groups)
                      if (group.isNotEmpty)
                        SizedBox(
                          width: width,
                          child: Card(
                            child: Padding(
                              padding: const EdgeInsets.all(16),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(name),
                                  Text(
                                    (1000 +
                                            10 *
                                                group.fold<double>(
                                                  0,
                                                  (sum, quote) =>
                                                      sum + quote.percent,
                                                ) /
                                                group.length)
                                        .toStringAsFixed(2),
                                    style: theme.textTheme.headlineSmall,
                                  ),
                                  Movement(
                                    group.fold<double>(
                                          0,
                                          (sum, quote) => sum + quote.percent,
                                        ) /
                                        group.length,
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                  ],
                );
              },
            ),
            const SectionTitle('Top gainers'),
            for (final quote
                in ranked.where((quote) => quote.change > 0).take(4))
              StockCard(quote),
            if (advancing == 0) const Text('No gainers.'),
            const SectionTitle('Top losers'),
            for (final quote
                in ranked.reversed.where((quote) => quote.change < 0).take(4))
              StockCard(quote),
            if (declining == 0) const Text('No losers.'),
          ],
        );
      },
    );
  }
}
