import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../features/market/domain/quote.dart';
import '../features/market/presentation/market_cubit.dart';
import '../features/settings/presentation/settings_cubit.dart';
import '../features/watchlist/presentation/watchlist_cubit.dart';

String money(double value) => '\$${value.toStringAsFixed(2)}';

class Movement extends StatelessWidget {
  const Movement(this.percent, {this.change, super.key});
  final double percent;
  final double? change;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final color = percent < 0 ? colors.error : colors.primary;
    String signed(double value) =>
        '${value >= 0 ? '+' : ''}${value.toStringAsFixed(2)}';
    return Text(
      '${change == null ? '' : '${signed(change!)} · '}${signed(percent)}%',
      style: TextStyle(color: color, fontWeight: FontWeight.w600),
    );
  }
}

class WatchButton extends StatelessWidget {
  const WatchButton(this.symbol, {super.key});
  final String symbol;

  @override
  Widget build(BuildContext context) {
    final selected = context.select(
      (WatchlistCubit cubit) => cubit.state.contains(symbol),
    );
    return IconButton(
      tooltip: selected
          ? 'Remove $symbol from watchlist'
          : 'Add $symbol to watchlist',
      icon: Icon(selected ? Icons.bookmark : Icons.bookmark_border),
      onPressed: () async {
        try {
          await context.read<WatchlistCubit>().toggle(symbol);
        } catch (_) {
          if (context.mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text('Could not save the watchlist.')),
            );
          }
        }
      },
    );
  }
}

class StockCard extends StatelessWidget {
  const StockCard(this.quote, {super.key});
  final Quote quote;

  @override
  Widget build(BuildContext context) {
    final compact = context.select((SettingsCubit cubit) => cubit.state.$2);
    return Card(
      child: ListTile(
        dense: compact,
        title: Text(
          quote.symbol,
          style: const TextStyle(fontWeight: FontWeight.w700),
        ),
        subtitle: Text(quote.name),
        onTap: () => context.push('/quote/${quote.symbol}'),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  money(quote.price),
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                Movement(quote.percent, change: quote.change),
              ],
            ),
            WatchButton(quote.symbol),
          ],
        ),
      ),
    );
  }
}

class MarketContent extends StatelessWidget {
  const MarketContent({required this.builder, super.key});
  final Widget Function(Map<String, Quote>) builder;

  @override
  Widget build(BuildContext context) {
    final state = context.watch<MarketCubit>().state;
    if (state.quotes.isNotEmpty || state.phase == MarketPhase.ready) {
      return builder(state.quotes);
    }
    if (state.phase == MarketPhase.loading) {
      return const Center(
        child: CircularProgressIndicator(
          semanticsLabel: 'Loading market quotes',
        ),
      );
    }
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Text('Could not load market quotes.'),
          TextButton(
            onPressed: context.read<MarketCubit>().load,
            child: const Text('Retry'),
          ),
        ],
      ),
    );
  }
}

class MarketList extends StatelessWidget {
  const MarketList({required this.children, super.key});
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Center(
    child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 980),
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
        children: children,
      ),
    ),
  );
}

class SectionTitle extends StatelessWidget {
  const SectionTitle(this.text, {super.key});
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 20, bottom: 8),
    child: Semantics(
      header: true,
      child: Text(text, style: Theme.of(context).textTheme.titleLarge),
    ),
  );
}
