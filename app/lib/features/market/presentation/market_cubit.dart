import 'dart:async';
import 'dart:math';

import 'package:equatable/equatable.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/market_socket.dart';
import '../data/quote_repository.dart';
import '../domain/quote.dart';

enum MarketPhase { loading, ready, failed }

class MarketState extends Equatable {
  const MarketState({
    this.phase = MarketPhase.loading,
    this.quotes = const {},
    this.connection = ConnectionStatus.disconnected,
  });

  final MarketPhase phase;
  final Map<String, Quote> quotes;
  final ConnectionStatus connection;

  @override
  List<Object> get props => [phase, quotes, connection];
}

class MarketCubit extends Cubit<MarketState> {
  MarketCubit(this.repository) : super(const MarketState()) {
    _updates = repository.updates.listen(_update, onError: (Object _) {});
    _statuses = repository.statuses.listen(_connectionChanged);
  }

  final QuoteRepository repository;
  late final StreamSubscription<Quote> _updates;
  late final StreamSubscription<ConnectionStatus> _statuses;
  Timer? _retry;
  int _retryAttempt = 0;
  final _random = Random();
  bool _closing = false;
  int _loadGeneration = 0;

  Future<void> load() async {
    if (isClosed || _closing) return;
    final generation = ++_loadGeneration;
    emit(MarketState(quotes: state.quotes, connection: state.connection));
    try {
      final quotes = await repository.snapshot();
      if (isClosed || _closing || generation != _loadGeneration) return;
      final merged = <String, Quote>{};
      for (final quote in quotes) {
        final current = state.quotes[quote.symbol];
        merged[quote.symbol] = current == null || _isNewer(quote, current)
            ? quote
            : current;
      }
      emit(
        MarketState(
          phase: MarketPhase.ready,
          quotes: Map.unmodifiable(merged),
          connection: state.connection,
        ),
      );
      repository.subscriptions.replaceMarket(
        quotes.map((quote) => quote.symbol),
      );
      if (state.connection == ConnectionStatus.disconnected) reconnect();
    } catch (_) {
      if (!isClosed && !_closing && generation == _loadGeneration) {
        emit(
          MarketState(
            phase: MarketPhase.failed,
            quotes: state.quotes,
            connection: state.connection,
          ),
        );
      }
    }
  }

  void reconnect() {
    if (isClosed || _closing) return;

    _retry?.cancel();
    _retry = null;
    _retryAttempt = 0;

    unawaited(repository.socket.connect());
  }

  void _scheduleReconnect() {
    if (isClosed || _closing || _retry?.isActive == true) {
      return;
    }

    final delay = min(1000 * (1 << min(_retryAttempt, 2)), 4000);
    final jitter = _random.nextInt(250);

    _retryAttempt++;
    if (kDebugMode) {
      print(
        'Reconnect attempt $_retryAttempt '
        'scheduled in ${delay + jitter}ms',
      );
    }

    _retry = Timer(Duration(milliseconds: delay + jitter), () {
      _retry = null;

      if (isClosed || _closing) return;

      unawaited(repository.socket.connect());
    });
  }

  void _update(Quote quote) {
    if (isClosed || _closing) return;

    final current = state.quotes[quote.symbol];

    if (current != null && !_isNewer(quote, current)) return;

    emit(
      MarketState(
        phase: state.phase,
        quotes: Map.unmodifiable({...state.quotes, quote.symbol: quote}),
        connection: state.connection,
      ),
    );
  }

  bool _isNewer(Quote incoming, Quote current) {
    final timeOrder = incoming.timestamp.compareTo(current.timestamp);
    return timeOrder > 0 ||
        (timeOrder == 0 && incoming.sequence > current.sequence);
  }

  void _connectionChanged(ConnectionStatus status) {
    if (isClosed || _closing) return;
    if (kDebugMode) {
      print('WebSocket status: $status');
    }
    emit(
      MarketState(phase: state.phase, quotes: state.quotes, connection: status),
    );

    switch (status) {
      case ConnectionStatus.connected:
        _retry?.cancel();
        _retry = null;
        _retryAttempt = 0;
        repository.subscriptions.replay();

      case ConnectionStatus.disconnected:
        _scheduleReconnect();

      case ConnectionStatus.connecting:
        _retry?.cancel();
        _retry = null;
    }
  }

  @override
  Future<void> close() async {
    _closing = true;
    _retry?.cancel();
    _retry = null;

    await _updates.cancel();
    await _statuses.cancel();
    await repository.socket.close();
    await super.close();
  }
}
