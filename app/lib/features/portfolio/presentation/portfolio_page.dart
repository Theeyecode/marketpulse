import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../core/market_widgets.dart';

class PortfolioPage extends StatelessWidget {
  const PortfolioPage({super.key});

  static const holdings = [
    (symbol: 'AVLX', shares: 12, entry: 145.0),
    (symbol: 'BRVN', shares: 8, entry: 122.0),
    (symbol: 'CEND', shares: 20, entry: 94.0),
  ];

  @override
  Widget build(BuildContext context) => MarketContent(
    builder: (quotes) {
      final available = holdings.where(
        (holding) => quotes.containsKey(holding.symbol),
      );
      if (available.isEmpty) {
        return const Center(child: Text('Holding prices unavailable.'));
      }
      var value = 0.0;
      var cost = 0.0;
      for (final holding in available) {
        value += quotes[holding.symbol]!.price * holding.shares;
        cost += holding.entry * holding.shares;
      }
      return MarketList(
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    available.length == holdings.length
                        ? 'Sample portfolio value'
                        : 'Priced holdings value',
                  ),
                  Text(
                    money(value),
                    style: Theme.of(context).textTheme.displaySmall,
                  ),
                  Movement((value - cost) / cost * 100, change: value - cost),
                ],
              ),
            ),
          ),
          const SectionTitle('Holdings'),
          for (final holding in available)
            ListTile(
              title: Text(holding.symbol),
              subtitle: Text(
                '${holding.shares} shares · ${money(holding.entry)} average cost',
              ),
              onTap: () => context.push('/quote/${holding.symbol}'),
              trailing: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(money(quotes[holding.symbol]!.price * holding.shares)),
                  Movement(
                    (quotes[holding.symbol]!.price - holding.entry) /
                        holding.entry *
                        100,
                    change:
                        (quotes[holding.symbol]!.price - holding.entry) *
                        holding.shares,
                  ),
                ],
              ),
            ),
        ],
      );
    },
  );
}
