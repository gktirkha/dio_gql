import 'dart:async';
import 'dart:convert';

import 'package:dio_graphql/dio_graphql.dart';
import 'package:stream_channel/stream_channel.dart';
import 'package:test/test.dart';

/// One fake server connection: read what the client sent, send replies.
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

void main() {
  late List<FakeServer> servers;
  late List<Iterable<String>> protocols;
  var tokenCalls = 0;

  WebSocketTransport transport({
    GqlWsProtocol protocol = GqlWsProtocol.graphqlTransportWs,
    int? maxRetries,
  }) => WebSocketTransport(
    Uri.parse('ws://test/graphql'),
    protocol: protocol,
    connectionParams: () => {'token': 't${++tokenCalls}'},
    retryDelay: (_) => Duration.zero,
    maxRetries: maxRetries,
    pingInterval: null,
    channelFactory: (url, p) {
      protocols.add(p);
      final s = FakeServer();
      servers.add(s);
      return s.client;
    },
  );

  const request = GqlRequest(
    document: 'subscription OnMsg { message { id } }',
    operationName: 'OnMsg',
  );

  setUp(() {
    servers = [];
    protocols = [];
    tokenCalls = 0;
  });

  test('graphql-transport-ws: init, subscribe, next, complete', () async {
    final t = transport();
    final events = <GqlRawResult>[];
    final sub = t.subscribe(request).listen(events.add);

    await pumpEventQueue();
    final server = servers.single;
    expect(protocols.single, ['graphql-transport-ws']);
    expect(await server.next(), {
      'type': 'connection_init',
      'payload': {'token': 't1'},
    });
    server.send({'type': 'connection_ack'});
    final subscribe = await server.next();
    expect(subscribe['type'], 'subscribe');
    expect(subscribe['payload'], request.toJson());

    server.send({
      'id': subscribe['id'],
      'type': 'next',
      'payload': {
        'data': {
          'message': {'id': '1'},
        },
      },
    });
    await pumpEventQueue();
    expect(events.single.data, {
      'message': {'id': '1'},
    });

    server.send({'type': 'ping'});
    expect(await server.next(), {'type': 'pong'});

    await sub.cancel();
    expect(await server.next(), {'id': subscribe['id'], 'type': 'complete'});
    await server.closedByClient.future;
  });

  test('custom keys name the payload and read results', () async {
    final t = transport();
    final events = <GqlRawResult>[];
    t
        .subscribe(
          const GqlRequest(
            document: 'subscription OnMsg { message { id } }',
            variables: {'room': 'a'},
            keys: GqlKeys(query: 'q', variables: 'vars', data: 'result'),
          ),
        )
        .listen(events.add);
    await pumpEventQueue();
    final server = servers.single;
    await server.next();
    server.send({'type': 'connection_ack'});
    final subscribe = await server.next();
    expect(subscribe['payload'], {
      'q': 'subscription OnMsg { message { id } }',
      'vars': {'room': 'a'},
    });
    server.send({
      'id': subscribe['id'],
      'type': 'next',
      'payload': {
        'result': {
          'message': {'id': '1'},
        },
      },
    });
    await pumpEventQueue();
    expect(events.single.data, {
      'message': {'id': '1'},
    });
  });

  test('legacy protocol uses start / data / stop', () async {
    final t = transport(protocol: GqlWsProtocol.subscriptionsTransportWs);
    final events = <GqlRawResult>[];
    final sub = t.subscribe(request).listen(events.add);
    await pumpEventQueue();
    final server = servers.single;
    expect(protocols.single, ['graphql-ws']);
    await server.next();
    server.send({'type': 'connection_ack'});
    final start = await server.next();
    expect(start['type'], 'start');
    server
      ..send({'type': 'ka'})
      ..send({
        'id': start['id'],
        'type': 'data',
        'payload': {
          'data': {'x': 1},
        },
      });
    await pumpEventQueue();
    expect(events.single.data, {'x': 1});
    await sub.cancel();
    expect((await server.next())['type'], 'stop');
    expect((await server.next())['type'], 'connection_terminate');
  });

  test('error message ends the stream with GraphQLException', () async {
    final t = transport();
    final done = expectLater(
      t.subscribe(request),
      emitsInOrder([
        emitsError(
          isA<GraphQLException>().having(
            (e) => e.errors.single.message,
            'message',
            'bad',
          ),
        ),
        emitsDone,
      ]),
    );
    await pumpEventQueue();
    final server = servers.single;
    await server.next();
    server.send({'type': 'connection_ack'});
    final id = (await server.next())['id'];
    server.send({
      'id': id,
      'type': 'error',
      'payload': [
        {'message': 'bad'},
      ],
    });
    await done;
  });

  test('server complete closes the stream', () async {
    final t = transport();
    final done = expectLater(t.subscribe(request), emitsDone);
    await pumpEventQueue();
    final server = servers.single;
    await server.next();
    server.send({'type': 'connection_ack'});
    final id = (await server.next())['id'];
    server.send({'id': id, 'type': 'complete'});
    await done;
  });

  test('reconnects, refreshes connectionParams and resubscribes', () async {
    final t = transport();
    final events = <GqlRawResult>[];
    t.subscribe(request).listen(events.add);
    await pumpEventQueue();

    final first = servers.single;
    await first.next();
    first.send({'type': 'connection_ack'});
    await first.next();
    await first.drop();
    await pumpEventQueue();

    expect(servers, hasLength(2));
    final second = servers.last;
    expect(await second.next(), {
      'type': 'connection_init',
      'payload': {'token': 't2'},
    });
    second.send({'type': 'connection_ack'});
    final resub = await second.next();
    expect(resub['type'], 'subscribe');
    second.send({
      'id': resub['id'],
      'type': 'next',
      'payload': {
        'data': {'n': 2},
      },
    });
    await pumpEventQueue();
    expect(events.single.data, {'n': 2});
    await t.close();
  });

  test('gives up after maxRetries with GqlConnectionException', () async {
    final t = transport(maxRetries: 1);
    final done = expectLater(
      t.subscribe(request),
      emitsInOrder([emitsError(isA<GqlConnectionException>()), emitsDone]),
    );
    await pumpEventQueue();
    await servers[0].drop();
    await pumpEventQueue();
    await servers[1].drop();
    await done;
    expect(servers, hasLength(2));
  });

  test('GqlRuntime.subscribe checks transport and uploads', () {
    expect(
      () => GqlRuntime.subscribe(null, document: 'x', operationName: null),
      throwsStateError,
    );
    expect(
      () => GqlRuntime.subscribe(
        transport(),
        document: 'x',
        operationName: null,
        variables: {
          'f': GqlUpload.fromBytes([1], filename: 'a'),
        },
      ),
      throwsArgumentError,
    );
  });
}
