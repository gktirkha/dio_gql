import 'dart:async';
import 'dart:convert';

import 'package:stream_channel/stream_channel.dart';

/// One fake WebSocket server connection.
class FakeServer {
  FakeServer() {
    _ctrl.foreign.stream.listen(
      (m) => _inbox.add(jsonDecode(m as String) as Map<String, dynamic>),
      onDone: () => closedByClient.complete(),
    );
  }

  final _ctrl = StreamChannelController<dynamic>();
  final _inbox = StreamController<Map<String, dynamic>>();
  late final StreamIterator<Map<String, dynamic>> inbox = StreamIterator(
    _inbox.stream,
  );
  final closedByClient = Completer<void>();

  StreamChannel<dynamic> get client => _ctrl.local;

  Future<Map<String, dynamic>> next() async {
    if (!await inbox.moveNext()) throw StateError('client closed');
    return inbox.current;
  }

  void send(Map<String, dynamic> m) => _ctrl.foreign.sink.add(jsonEncode(m));

  Future<void> drop() => _ctrl.foreign.sink.close();
}
