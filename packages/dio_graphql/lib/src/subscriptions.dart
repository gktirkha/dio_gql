import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:stream_channel/stream_channel.dart';
import 'package:web_socket_channel/web_socket_channel.dart';

import 'graphql_error.dart';
import 'gql_keys.dart';
import 'gql_runtime.dart';

/// One GraphQL operation sent over a [SubscriptionTransport].
class GqlRequest {
  /// Creates a [GqlRequest].
  const GqlRequest({
    required this.document,
    this.operationName,
    this.variables = const {},
    this.keys = const GqlKeys(),
  });

  /// The GraphQL document.
  final String document;

  /// The operation name.
  final String? operationName;

  /// JSON-encodable variables.
  final Map<String, dynamic> variables;

  /// Key names for the request payload and the results.
  final GqlKeys keys;

  /// The request payload.
  Map<String, dynamic> toJson() => keys.request(
    document: document,
    operationName: operationName,
    variables: variables,
  );
}

/// Delivers GraphQL subscription results.
///
/// Pass one to the API factory:
///
/// ```dart
/// final api = ChatApi(
///   dio,
///   subscriptionTransport: WebSocketTransport(
///     Uri.parse('wss://api.example.com/graphql'),
///     connectionParams: () async => {'Authorization': 'Bearer ${await token()}'},
///   ),
/// );
/// ```
abstract interface class SubscriptionTransport {
  /// Starts [request]. Cancelling the subscription stops it on the server.
  Stream<GqlRawResult> subscribe(GqlRequest request);

  /// Stops every subscription and closes the connection.
  Future<void> close();
}

/// WebSocket sub-protocols for GraphQL subscriptions.
enum GqlWsProtocol {
  /// `graphql-transport-ws`, used by graphql-ws, Apollo Server 4+, Hasura,
  /// graphql-yoga and most current servers.
  graphqlTransportWs('graphql-transport-ws'),

  /// The legacy `subscriptions-transport-ws` protocol (sub-protocol name
  /// `graphql-ws`).
  subscriptionsTransportWs('graphql-ws');

  const GqlWsProtocol(this.subprotocol);

  /// The `Sec-WebSocket-Protocol` value.
  final String subprotocol;
}

/// Opens a channel. The default uses `WebSocketChannel.connect`.
typedef GqlChannelFactory = FutureOr<StreamChannel<dynamic>> Function(
  Uri url,
  Iterable<String> protocols,
);

/// Thrown into subscription streams when the connection fails for good.
class GqlConnectionException implements Exception {
  /// Creates a [GqlConnectionException].
  GqlConnectionException(this.message, {this.closeCode, this.cause});

  /// What happened.
  final String message;

  /// The WebSocket close code, if known.
  final int? closeCode;

  /// The underlying error, if any.
  final Object? cause;

  @override
  String toString() =>
      'GqlConnectionException: $message'
      '${closeCode == null ? '' : ' (close code $closeCode)'}'
      '${cause == null ? '' : ': $cause'}';
}

class _Sub {
  _Sub(this.id, this.request, this.controller);
  final String id;
  final GqlRequest request;
  final StreamController<GqlRawResult> controller;
}

/// A [SubscriptionTransport] over a single shared WebSocket.
///
/// - Connects lazily on the first subscription and disconnects when the
///   last one is cancelled.
/// - Calls [connectionParams] on every connect, so refreshed tokens are used
///   after a reconnect.
/// - Reconnects with backoff after unexpected disconnects and resubscribes
///   active subscriptions.
class WebSocketTransport implements SubscriptionTransport {
  /// Creates a [WebSocketTransport].
  WebSocketTransport(
    this.url, {
    this.protocol = GqlWsProtocol.graphqlTransportWs,
    this.connectionParams,
    this.pingInterval = const Duration(seconds: 20),
    this.ackTimeout = const Duration(seconds: 10),
    this.retryDelay = defaultRetryDelay,
    this.shouldReconnect = defaultShouldReconnect,
    this.maxRetries,
    GqlChannelFactory? channelFactory,
  }) : _channelFactory = channelFactory ?? _defaultChannel;

  /// WebSocket endpoint (`ws://` or `wss://`).
  final Uri url;

  /// The sub-protocol to speak.
  final GqlWsProtocol protocol;

  /// Payload of `connection_init`, for example auth headers.
  final FutureOr<Map<String, dynamic>?> Function()? connectionParams;

  /// How often to ping the server (`graphql-transport-ws` only). `null`
  /// disables pings.
  final Duration? pingInterval;

  /// How long to wait for `connection_ack`.
  final Duration ackTimeout;

  /// Delay before reconnect attempt number `attempt` (starting at 1).
  final Duration Function(int attempt) retryDelay;

  /// Whether to reconnect after the socket closed with `closeCode`.
  final bool Function(int? closeCode) shouldReconnect;

  /// Reconnect attempts before giving up. `null` retries forever.
  final int? maxRetries;

  final GqlChannelFactory _channelFactory;

  final _subs = <String, _Sub>{};
  final _started = <String>{};
  var _nextId = 0;
  var _attempt = 0;
  var _closed = false;
  StreamChannel<dynamic>? _channel;
  StreamSubscription<dynamic>? _channelSub;
  Completer<void>? _connecting;
  Completer<void>? _ack;
  Timer? _pingTimer;
  Timer? _retryTimer;

  /// Exponential backoff: 1s, 2s, 4s … up to 30s, with jitter.
  static Duration defaultRetryDelay(int attempt) {
    final base = min(30000, 1000 * pow(2, attempt - 1).toInt());
    return Duration(milliseconds: base ~/ 2 + Random().nextInt(base ~/ 2 + 1));
  }

  /// Reconnects unless the server rejected the request or the protocol
  /// (close codes 4400, 4403, 4406, 4409 and 4429 are not retried).
  static bool defaultShouldReconnect(int? closeCode) =>
      !const {4400, 4403, 4406, 4409, 4429}.contains(closeCode);

  static Future<StreamChannel<dynamic>> _defaultChannel(
    Uri url,
    Iterable<String> protocols,
  ) async {
    final channel = WebSocketChannel.connect(url, protocols: protocols);
    await channel.ready;
    return channel;
  }

  bool get _legacy => protocol == GqlWsProtocol.subscriptionsTransportWs;

  @override
  Stream<GqlRawResult> subscribe(GqlRequest request) {
    if (_closed) throw StateError('WebSocketTransport is closed.');
    final id = '${++_nextId}';
    late final StreamController<GqlRawResult> controller;
    controller = StreamController<GqlRawResult>(
      onListen: () {
        _subs[id] = _Sub(id, request, controller);
        _connect().then((_) => _start(id), onError: (_) {});
      },
      onCancel: () {
        _subs.remove(id);
        if (_started.remove(id)) {
          _send({'id': id, 'type': _legacy ? 'stop' : 'complete'});
        }
        if (_subs.isEmpty) _disconnect();
      },
    );
    return controller.stream;
  }

  @override
  Future<void> close() async {
    _closed = true;
    final subs = _subs.values.toList();
    _subs.clear();
    _disconnect();
    for (final s in subs) {
      await s.controller.close();
    }
  }

  void _start(String id) {
    final sub = _subs[id];
    if (sub == null || _ack?.isCompleted != true || _started.contains(id)) {
      return;
    }
    _started.add(id);
    _send({
      'id': id,
      'type': _legacy ? 'start' : 'subscribe',
      'payload': sub.request.toJson(),
    });
  }

  Future<void> _connect() {
    final existing = _connecting;
    if (existing != null) return existing.future;
    final completer = _connecting = Completer<void>();
    // Avoid unhandled errors when nobody awaits a failed attempt.
    completer.future.ignore();
    _retryTimer?.cancel();
    _open().then(
      (_) {
        if (!identical(_connecting, completer)) return;
        _attempt = 0;
        completer.complete();
        for (final id in _subs.keys.toList()) {
          _start(id);
        }
      },
      onError: (Object e) {
        if (identical(_connecting, completer)) _connecting = null;
        completer.completeError(e);
        _onConnectionLost(e is GqlConnectionException ? e.closeCode : null, e);
      },
    );
    return completer.future;
  }

  Future<void> _open() async {
    final channel = await _channelFactory(url, [protocol.subprotocol]);
    if (_closed || _subs.isEmpty) {
      await channel.sink.close();
      throw GqlConnectionException('No active subscriptions.');
    }
    _channel = channel;
    final ack = _ack = Completer<void>();
    _channelSub = channel.stream.listen(
      _onMessage,
      onError: (Object e) => _onSocketDone(channel, e),
      onDone: () => _onSocketDone(channel, null),
    );
    final params = await connectionParams?.call();
    _send({'type': 'connection_init', 'payload': ?params});
    try {
      await ack.future.timeout(ackTimeout);
    } on TimeoutException {
      _teardown(4408);
      throw GqlConnectionException('No connection_ack within $ackTimeout.');
    }
    if (!identical(_channel, channel)) {
      throw GqlConnectionException('Disconnected.');
    }
    final interval = pingInterval;
    if (!_legacy && interval != null) {
      _pingTimer = Timer.periodic(interval, (_) => _send({'type': 'ping'}));
    }
  }

  void _onMessage(dynamic raw) {
    final Map<String, dynamic> msg;
    try {
      msg = (jsonDecode(raw as String) as Map).cast<String, dynamic>();
    } on Object {
      return;
    }
    final id = msg['id']?.toString();
    final sub = id == null ? null : _subs[id];
    switch (msg['type']) {
      case 'connection_ack':
        if (_ack?.isCompleted == false) _ack!.complete();
      case 'ping':
        _send({'type': 'pong', 'payload': ?msg['payload']});
      case 'connection_error':
        if (_ack?.isCompleted == false) {
          _ack!.completeError(
            GqlConnectionException('connection_error: ${msg['payload']}'),
          );
        }
      case 'next' || 'data':
        final payload = (msg['payload'] as Map?)?.cast<String, dynamic>();
        if (sub != null && payload != null) {
          sub.controller.add(
            GqlRawResult.fromJson(payload, keys: sub.request.keys),
          );
        }
      case 'error':
        if (sub == null) return;
        final payload = msg['payload'];
        final errors = GqlRawResult.parseErrors(
          payload is List ? payload : [payload],
          keys: sub.request.keys,
        );
        _finish(sub, GraphQLException(errors));
      case 'complete':
        if (sub != null) _finish(sub, null);
    }
  }

  void _finish(_Sub sub, Object? error) {
    _subs.remove(sub.id);
    _started.remove(sub.id);
    if (error != null) sub.controller.addError(error);
    sub.controller.close();
    if (_subs.isEmpty) _disconnect();
  }

  void _onSocketDone(StreamChannel<dynamic> channel, Object? error) {
    if (!identical(channel, _channel)) return;
    final code = channel is WebSocketChannel ? channel.closeCode : null;
    final beforeAck = _ack?.isCompleted == false;
    _teardown(
      null,
      GqlConnectionException(
        'Connection closed before connection_ack.',
        closeCode: code,
        cause: error,
      ),
    );
    // Before the ack, _connect's error handler reconnects.
    if (!beforeAck) _onConnectionLost(code, error);
  }

  void _onConnectionLost(int? code, Object? error) {
    if (_closed || _subs.isEmpty) return;
    _attempt++;
    final max = maxRetries;
    if (!shouldReconnect(code) || (max != null && _attempt > max)) {
      final e = GqlConnectionException(
        'Subscription connection lost.',
        closeCode: code,
        cause: error,
      );
      for (final s in _subs.values.toList()) {
        _finish(s, e);
      }
      return;
    }
    _retryTimer = Timer(retryDelay(_attempt), () {
      if (!_closed && _subs.isNotEmpty) _connect().ignore();
    });
  }

  void _send(Map<String, dynamic> message) =>
      _channel?.sink.add(jsonEncode(message));

  void _teardown(int? code, [Object? ackError]) {
    final ack = _ack;
    if (ack != null && !ack.isCompleted) {
      ack.completeError(ackError ?? GqlConnectionException('Disconnected.'));
    }
    _pingTimer?.cancel();
    _pingTimer = null;
    _channelSub?.cancel();
    _channelSub = null;
    final channel = _channel;
    _channel = null;
    _connecting = null;
    _started.clear();
    if (channel is WebSocketChannel) {
      channel.sink.close(code);
    } else {
      channel?.sink.close();
    }
  }

  void _disconnect() {
    _retryTimer?.cancel();
    if (_channel == null) return; // A pending connect stops by itself.
    if (_legacy) _send({'type': 'connection_terminate'});
    _teardown(1000);
  }
}
