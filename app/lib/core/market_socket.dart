import 'dart:async';
import 'dart:convert';

import 'package:web_socket_channel/web_socket_channel.dart';

enum ConnectionStatus { connecting, connected, disconnected }

class MarketSocket {
  MarketSocket(this.uri);
  final Uri uri;
  final _frames = StreamController<Map<String, dynamic>>.broadcast();
  final _statuses = StreamController<ConnectionStatus>.broadcast();
  final _openChannels = <WebSocketChannel>{};
  WebSocketChannel? _channel;
  bool _closed = false;

  Stream<Map<String, dynamic>> get frames => _frames.stream;
  Stream<ConnectionStatus> get statuses => _statuses.stream;

  Future<void> connect() async {
    if (_closed) return;
    _statuses.add(ConnectionStatus.connecting);
    final channel = WebSocketChannel.connect(uri);
    _channel = channel;
    _openChannels.add(channel);
    channel.stream.listen(
      (message) {
        if (_closed || message is! String) return;
        try {
          final data = jsonDecode(message);
          if (data is Map<String, dynamic>) _frames.add(data);
        } on FormatException {
          return;
        }
      },
      onDone: () => _disconnected(channel),
      onError: (Object _) => _disconnected(channel),
    );
    try {
      await channel.ready;
      if (_closed) return;
      _statuses.add(ConnectionStatus.connected);
    } catch (_) {
      _disconnected(channel);
    }
  }

  void _disconnected(WebSocketChannel channel) {
    _openChannels.remove(channel);
    if (_closed || _channel != channel) return;
    _channel = null;
    _statuses.add(ConnectionStatus.disconnected);
  }

  void send(String operation, String symbol) {
    _channel?.sink.add(jsonEncode({'op': operation, 'symbol': symbol}));
  }

  Future<void> close() async {
    _closed = true;
    _channel = null;
    await Future.wait(
      _openChannels.toList().map((channel) => channel.sink.close()),
    );
    await _frames.close();
    await _statuses.close();
  }
}
