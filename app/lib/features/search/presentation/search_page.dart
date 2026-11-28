import 'package:flutter/material.dart';

import '../../../core/market_widgets.dart';

class SearchPage extends StatefulWidget {
  const SearchPage({super.key});

  @override
  State<SearchPage> createState() => _SearchPageState();
}

class _SearchPageState extends State<SearchPage> {
  String _query = '';

  @override
  Widget build(BuildContext context) => MarketContent(
    builder: (quotes) {
      final matches = quotes.values
          .where(
            (quote) =>
                quote.symbol.toLowerCase().contains(_query) ||
                quote.name.toLowerCase().contains(_query),
          )
          .toList();
      return MarketList(
        children: [
          TextField(
            decoration: const InputDecoration(
              labelText: 'Stock symbol or company',
              prefixIcon: Icon(Icons.search),
              border: OutlineInputBorder(),
            ),
            onChanged: (text) =>
                setState(() => _query = text.trim().toLowerCase()),
          ),
          const SizedBox(height: 12),
          if (matches.isEmpty) const Text('No matching stocks.'),
          for (final quote in matches) StockCard(quote),
        ],
      );
    },
  );
}
