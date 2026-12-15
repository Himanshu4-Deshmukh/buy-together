import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:socket_io_client/socket_io_client.dart' as socket_io;

import 'api_client.dart';

class WorkflowRealtimeClient {
  WorkflowRealtimeClient._();
  static final WorkflowRealtimeClient instance = WorkflowRealtimeClient._();

  static const _events = [
    'notification:new',
    'property:offer-ready',
    'property:offer-response',
    'property:discount-revealed',
    'token-payment:updated',
    'vehicle-booking:progress-updated',
  ];

  final StreamController<Map<String, dynamic>> _controller =
      StreamController<Map<String, dynamic>>.broadcast();
  socket_io.Socket? _socket;
  bool _refreshingAuth = false;

  Stream<Map<String, dynamic>> get events => _controller.stream;

  Future<void> connect() async {
    if (_socket?.connected == true) return;
    final token = await ApiClient.instance.readAccessToken();
    if (token == null || token.isEmpty) return;
    _socket?.dispose();
    final apiUri = Uri.parse(apiBaseUrl);
    final origin = Uri(
      scheme: apiUri.scheme,
      host: apiUri.host,
      port: apiUri.hasPort ? apiUri.port : null,
    ).toString();
    final options = socket_io.OptionBuilder()
        .setAuth({'token': token})
        .setTransports(kIsWeb ? ['websocket', 'polling'] : ['websocket'])
        .disableAutoConnect()
        .enableReconnection()
        .enableForceNew()
        .build();
    final socket = socket_io.io('$origin/workflow', options);
    _socket = socket;
    socket.onConnect((_) => _publish('connection:restored', const {}));
    socket.onDisconnect((_) => _publish('connection:lost', const {}));
    socket.onConnectError((error) {
      final message = error.toString().toLowerCase();
      if (!_refreshingAuth &&
          (message.contains('unauthorized') ||
              message.contains('jwt expired'))) {
        _refreshingAuth = true;
        unawaited(_refreshAndReconnect(socket));
      }
    });
    for (final event in _events) {
      socket.on(event, (data) {
        _publish(event, data is Map ? Map<String, dynamic>.from(data) : data);
      });
    }
    socket.connect();
  }

  Future<void> _refreshAndReconnect(socket_io.Socket socket) async {
    try {
      // ApiClient's normal 401 interceptor rotates expired access tokens.
      await ApiClient.instance.get('/users/me');
      if (identical(_socket, socket)) await connect();
    } catch (_) {
      // Socket.IO keeps retrying while offline; the next authenticated app
      // request or screen open will retry with the current access token.
    } finally {
      _refreshingAuth = false;
    }
  }

  void disconnect() {
    _socket?.disconnect();
    _socket?.dispose();
    _socket = null;
  }

  void _publish(String event, Object? data) {
    if (!_controller.isClosed) _controller.add({'event': event, 'data': data});
  }
}
