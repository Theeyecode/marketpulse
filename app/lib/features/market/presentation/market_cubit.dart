import 'dart:async';

import 'package:equatable/equatable.dart';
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
  bool _recoveryAttempt = false;

  Future<void> load() async {
    emit(MarketState(quotes: state.quotes, connection: state.connection));
    try {
      final quotes = await repository.snapshot();
      if (isClosed) return;
      emit(
        MarketState(
          phase: MarketPhase.ready,
          quotes: Map.unmodifiable({
            for (final quote in quotes) quote.symbol: quote,
          }),
          connection: state.connection,
        ),
      );
      repository.subscriptions.replaceMarket(
        quotes.map((quote) => quote.symbol),
      );
      if (state.connection == ConnectionStatus.disconnected) reconnect();
    } catch (_) {
      if (!isClosed) {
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
    _recoveryAttempt = false;
    unawaited(repository.socket.connect());
  }

  void _update(Quote quote) {
    emit(
      MarketState(
        phase: state.phase,
        quotes: Map.unmodifiable({...state.quotes, quote.symbol: quote}),
        connection: state.connection,
      ),
    );
  }

  void _connectionChanged(ConnectionStatus status) {
    emit(
      MarketState(phase: state.phase, quotes: state.quotes, connection: status),
    );
    switch (status) {
      case ConnectionStatus.connected:
        _recoveryAttempt = false;
        repository.subscriptions.replay();
      case ConnectionStatus.disconnected:
        if (!_recoveryAttempt) {
          _retry = Timer(const Duration(seconds: 1), () {
            _recoveryAttempt = true;
            unawaited(repository.socket.connect());
          });
        }
      case ConnectionStatus.connecting:
        break;
    }
  }

  @override
  Future<void> close() async {
    _retry?.cancel();
    await _updates.cancel();
    await _statuses.cancel();
    await repository.socket.close();
    await super.close();
  }
}
