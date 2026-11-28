import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../core/market_widgets.dart';
import 'watchlist_cubit.dart';

class WatchlistPage extends StatelessWidget {
  const WatchlistPage({super.key});

  @override
  Widget build(BuildContext context) {
    final symbols = context.watch<WatchlistCubit>().state;
    if (symbols.isEmpty) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('Your watchlist is empty.'),
            TextButton(
              onPressed: () => context.go('/search'),
              child: const Text('Search stocks'),
            ),
          ],
        ),
      );
    }
    return MarketContent(
      builder: (quotes) => MarketList(
        children: [
          for (final symbol in symbols)
            if (quotes[symbol] case final quote?)
              StockCard(quote)
            else
              ListTile(
                title: Text(symbol),
                subtitle: const Text('Quote unavailable'),
                trailing: WatchButton(symbol),
              ),
        ],
      ),
    );
  }
}
