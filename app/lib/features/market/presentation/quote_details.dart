import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/market_widgets.dart';
import '../data/quote_repository.dart';
import '../domain/quote.dart';
import 'market_cubit.dart';

class QuoteDetails extends StatefulWidget {
  const QuoteDetails(this.symbol, {super.key});
  final String symbol;

  @override
  State<QuoteDetails> createState() => _QuoteDetailsState();
}

class _QuoteDetailsState extends State<QuoteDetails> {
  late final QuoteRepository _repository;
  late Future<List<PricePoint>> _history;
  int _days = 30;

  @override
  void initState() {
    super.initState();
    _repository = context.read<MarketCubit>().repository;
    _repository.subscriptions.openDetails(widget.symbol);
    _history = _repository.history(widget.symbol);
  }

  @override
  void dispose() {
    _repository.subscriptions.closeDetails(widget.symbol);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: Text(widget.symbol),
      actions: [WatchButton(widget.symbol)],
    ),
    body: MarketContent(
      builder: (quotes) {
        final quote = quotes[widget.symbol];
        if (quote == null) {
          return const Center(child: Text('Quote unavailable.'));
        }
        return MarketList(
          children: [
            Text(quote.name, style: Theme.of(context).textTheme.titleLarge),
            Text(
              money(quote.price),
              style: Theme.of(context).textTheme.displaySmall,
            ),
            Movement(quote.percent, change: quote.change),
            const SectionTitle('Price history'),
            FutureBuilder(
              future: _history,
              builder: (context, snapshot) {
                if (snapshot.hasError) {
                  return OutlinedButton(
                    onPressed: () => setState(
                      () => _history = _repository.history(widget.symbol),
                    ),
                    child: const Text('History unavailable · Retry'),
                  );
                }
                final data = snapshot.data;
                if (data == null) {
                  return const Center(
                    child: CircularProgressIndicator(
                      semanticsLabel: 'Loading price history',
                    ),
                  );
                }
                if (data.isEmpty) {
                  return const Text('No price history available.');
                }
                final points = data
                    .skip(data.length > _days ? data.length - _days : 0)
                    .toList();
                final colors = Theme.of(context).colorScheme;
                final dates = MaterialLocalizations.of(context);
                return Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        SegmentedButton<int>(
                          segments: const [
                            ButtonSegment(value: 7, label: Text('7 days')),
                            ButtonSegment(value: 30, label: Text('30 days')),
                          ],
                          selected: {_days},
                          onSelectionChanged: (selection) =>
                              setState(() => _days = selection.single),
                        ),
                        const SizedBox(height: 20),
                        Semantics(
                          label:
                              'Historical prices from ${money(points.first.price)} to ${money(points.last.price)}',
                          child: SizedBox(
                            height: 220,
                            child: LineChart(
                              LineChartData(
                                titlesData: const FlTitlesData(show: false),
                                borderData: FlBorderData(show: false),
                                lineTouchData: LineTouchData(
                                  touchTooltipData: LineTouchTooltipData(
                                    getTooltipColor: (_) =>
                                        colors.inverseSurface,
                                    getTooltipItems: (spots) => [
                                      for (final spot in spots)
                                        LineTooltipItem(
                                          '${dates.formatShortDate(points[spot.spotIndex].timestamp)}\n${money(spot.y)}',
                                          TextStyle(
                                            color: colors.onInverseSurface,
                                          ),
                                        ),
                                    ],
                                  ),
                                ),
                                lineBarsData: [
                                  LineChartBarData(
                                    spots: [
                                      for (final (index, point)
                                          in points.indexed)
                                        FlSpot(index.toDouble(), point.price),
                                    ],
                                    color: colors.primary,
                                    barWidth: 3,
                                    dotData: const FlDotData(show: false),
                                    belowBarData: BarAreaData(
                                      show: true,
                                      color: colors.primary.withValues(
                                        alpha: .12,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
            const SectionTitle('Trading statistics'),
            for (final (label, value) in [
              ('Previous close', money(quote.previousClose)),
              ('Open', money(quote.open)),
              ('High', money(quote.high)),
              ('Low', money(quote.low)),
              (
                'Volume',
                MaterialLocalizations.of(context).formatDecimal(quote.volume),
              ),
            ])
              ListTile(title: Text(label), trailing: Text(value)),
          ],
        );
      },
    ),
  );
}
