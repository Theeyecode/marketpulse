import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:marketpulse/core/market_socket.dart';
import 'package:marketpulse/features/market/data/quote_subscriptions.dart';
import 'package:marketpulse/features/market/domain/quote.dart';
import 'package:marketpulse/main.dart';
import 'package:mocktail/mocktail.dart';

import 'market_test.dart' show MockRepository, MockSocket, quote;

void main() {
  testWidgets('market, search, details, portfolio and appearance work', (
    tester,
  ) async {
    final directory = (await tester.runAsync(
      () => Directory.systemTemp.createTemp('marketpulse-ui'),
    ))!;
    Hive.init(directory.path);
    final box = (await tester.runAsync(() => Hive.openBox<dynamic>('ui')))!;
    addTearDown(() async {
      await box.close();
      await directory.delete(recursive: true);
    });

    final repository = MockRepository();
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
    when(repository.snapshot).thenAnswer((_) async => [quote]);
    when(() => repository.history('AVLX')).thenAnswer(
      (_) async => [
        PricePoint(DateTime.utc(2026, 1, 29), 100),
        PricePoint(DateTime.utc(2026, 1, 30), 105),
      ],
    );
    await tester.pumpWidget(MarketPulse(repository: repository, box: box));
    await tester.pumpAndSettle();
    expect(find.text('Simulated market'), findsOneWidget);
    await tester.tap(find.byIcon(Icons.search));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'solar');
    await tester.pumpAndSettle();
    expect(find.text('Avelix Solar'), findsOneWidget);
    await tester.tap(find.text('AVLX'));
    await tester.pumpAndSettle();
    expect(find.text('Price history'), findsOneWidget);
    await tester.tap(find.text('7 days'));
    await tester.pumpAndSettle();
    await tester.pageBack();
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.bookmark_outline));
    await tester.pumpAndSettle();
    expect(find.text('AVLX'), findsOneWidget);
    await tester.tap(find.byIcon(Icons.pie_chart_outline));
    await tester.pumpAndSettle();
    expect(find.text('Priced holdings value'), findsOneWidget);
    await tester.tap(find.byIcon(Icons.settings_outlined));
    await tester.pumpAndSettle();
    expect(find.text('Connection status'), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpAndSettle();
  });
}
