import 'dart:async';
import 'dart:convert';
import 'dart:isolate';

import 'package:dio/dio.dart';
import 'package:dio_graphql/dio_graphql.dart';
import 'package:dio_graphql_example/feed_api.dart';
import 'package:dio_graphql_example/feed_models.dart';
import 'package:dio_graphql_example/geo.dart';
import 'package:dio_graphql_example/result.dart';
import 'package:test/test.dart';

import 'fake_adapter.dart';
import 'fake_server.dart';

const _author = {'id': 'a1', 'name': 'Ada'};

Map<String, dynamic> _article(String id) => {
  'id': id,
  'title': 'Title $id',
  'author': _author,
  'thumbnail': 'https://img/$id-small.webp',
  'comments': [
    {
      'id': 'c1',
      'body': 'Nice',
      'author': _author,
      'replies': [
        {'id': 'c2', 'body': 'Thanks', 'author': _author},
      ],
    },
  ],
  'media': [
    {'runtimeType': 'Photo', 'url': 'p.jpg', 'width': 640},
    {'runtimeType': 'Video', 'url': 'v.mp4', 'duration_ms': 1500},
  ],
  'publishedAt': '2026-03-04T05:06:07.000Z',
  'followers': {
    'edges': [
      {'cursor': 'f1', 'node': _author},
    ],
    'pageInfo': {'hasNextPage': false, 'endCursor': 'f1'},
  },
};

class _RecordingLogger implements ParseErrorLogger {
  final contexts = <GqlParseContext>[];

  @override
  void logError(Object error, StackTrace stackTrace, GqlParseContext context) =>
      contexts.add(context);
}

void main() {
  late FakeAdapter adapter;
  late FeedApi api;
  late List<FakeServer> servers;

  setUp(() {
    adapter = FakeAdapter({});
    servers = [];
    api = FeedApi(
      Dio(BaseOptions(baseUrl: 'https://api.example.com/graphql'))
        ..httpClientAdapter = adapter,
      subscriptionTransport: WebSocketTransport(
        Uri.parse('ws://test/graphql'),
        pingInterval: null,
        channelFactory: (url, protocols) {
          final s = FakeServer();
          servers.add(s);
          return s.client;
        },
      ),
    );
  });

  Map<String, dynamic> sent([int i = 0]) =>
      jsonDecode(adapter.bodies[i]) as Map<String, dynamic>;

  test(
    'article: fragment, alias, include, recursion, unions, nested args',
    () async {
      adapter.body = {
        'data': {'article': _article('1')},
      };
      final a = await api.article('1', withComments: true, followerLimit: 5);

      final body = sent();
      expect(body['variables'], {
        'id': '1',
        'withComments': true,
        'followerLimit': 5,
      });
      final query = body['query'] as String;
      expect(
        query,
        startsWith(
          r'query Article($id: ID!, $withComments: Boolean!, $followerLimit: Int) {',
        ),
      );
      expect(query, contains('thumbnail: cover(size: SMALL)'));
      expect(query, contains(r'comments @include(if: $withComments) {'));
      expect(query, contains(r'followers(first: $followerLimit) {'));
      expect(query, contains('runtimeType: __typename'));
      expect(
        query,
        endsWith('fragment AuthorFields on Author {\n  id\n  name\n}'),
      );

      expect(a.thumbnail, 'https://img/1-small.webp');
      expect(a.comments!.single.replies.single.body, 'Thanks');
      expect(a.media[0], isA<Photo>().having((p) => p.width, 'width', 640));
      expect(a.media[1], isA<Video>().having((v) => v.durationMs, 'ms', 1500));
      expect(a.publishedAt, DateTime.utc(2026, 3, 4, 5, 6, 7));
      expect(a.followers!.nodes.single.name, 'Ada');
    },
  );

  test('errorLogger sees a model that fails to parse', () async {
    final logger = _RecordingLogger();
    final logged = FeedApi(
      Dio(BaseOptions(baseUrl: 'https://api.example.com/graphql'))
        ..httpClientAdapter = adapter,
      errorLogger: logger,
    );
    adapter.body = {
      'data': {
        'article': {'id': '1'}, // no title, author, …
      },
    };
    await expectLater(logged.article('1'), throwsA(isA<TypeError>()));
    final context = logger.contexts.single;
    expect(context.operationName, 'Article');
    expect(context.operationType, 'query');
    expect(context.field, 'article');
    expect(context.json, {'id': '1'});
    expect(context.options?.extra[GqlExtra.operationName], 'Article');
  });

  test('call adapter returns results instead of throwing', () async {
    adapter.body = {
      'data': {'article': _article('1')},
    };
    final ok = await api.articleResult('1');
    expect(ok, isA<Ok<Article>>());
    expect((ok as Ok<Article>).value.title, 'Title 1');

    adapter.body = {
      'data': {'article': null},
      'errors': [
        {
          'message': 'No article 2',
          'extensions': {'code': 'NOT_FOUND'},
        },
      ],
    };
    final failed = await api.articleResult('2');
    expect(failed, isA<Failure<Article>>());
    expect((failed as Failure<Article>).codes, ['NOT_FOUND']);
  });

  test('parseOnRunner operations parse with the parseRunner', () async {
    final ran = <Object?>[];
    Future<R> runner<R>(FutureOr<R> Function() parse) async {
      final value = await Isolate.run(parse);
      ran.add(value);
      return value;
    }

    final onRunner = FeedApi(
      Dio(BaseOptions(baseUrl: 'https://api.example.com/graphql'))
        ..httpClientAdapter = adapter,
      parseRunner: runner,
    );
    adapter.body = {
      'data': {
        'articles': {
          'edges': [
            {'cursor': 'c1', 'node': _article('1')},
          ],
          'pageInfo': {'hasNextPage': false, 'endCursor': 'c1'},
        },
      },
    };
    final page = await onRunner.articles(first: 1);
    expect(page.nodes.single.title, 'Title 1');
    expect(ran.single, isA<Connection<Article>>());

    // article has no parseOnRunner: parsed in place.
    adapter.body = {
      'data': {'article': _article('2')},
    };
    await onRunner.article('2');
    expect(ran, hasLength(1));
  });

  test('annotated parse functions read and send a model', () async {
    adapter.body = {
      'data': {
        'articleLocation': {'lat': 52.5, 'lng': 13},
      },
    };
    expect(await api.articleLocation('1'), const GeoPoint(52.5, 13));

    adapter.body = {
      'data': {
        'route': [
          {'lat': 1, 'lng': 2},
          {'lat': 3, 'lng': 4},
        ],
      },
    };
    final route = await api.route(const GeoPoint(1, 2), const GeoPoint(3, 4));
    expect(route, [const GeoPoint(1, 2), const GeoPoint(3, 4)]);
    expect(sent(1)['variables'], {
      'from': {'lat': 1.0, 'lng': 2.0},
      'to': {'lat': 3.0, 'lng': 4.0},
    });
  });

  test('freezed union keyed by __typename', () async {
    adapter.body = {
      'data': {
        'search': [
          {'__typename': 'User', 'id': 'u1', 'name': 'Ada'},
          {'__typename': 'Article', 'id': '1', 'title': 'Hello'},
        ],
      },
    };
    final results = await api.search('a');
    expect(results[0], isA<UserResult>());
    expect(results[1], isA<ArticleResult>());
    expect(sent()['query'], contains('... on Article {'));
  });

  test('own Relay Connection model with Pager', () async {
    final pages = [
      {
        'edges': [
          {'cursor': 'c1', 'node': _article('1')},
        ],
        'pageInfo': {'hasNextPage': true, 'endCursor': 'c1'},
      },
      {
        'edges': [
          {'cursor': 'c2', 'node': _article('2')},
        ],
        'pageInfo': {'hasNextPage': false, 'endCursor': 'c2'},
      },
    ];
    var call = 0;
    final pager = Pager<Article, String>((after) async {
      adapter.body = {
        'data': {'articles': pages[call++]},
      };
      final page = await api.articles(first: 1, after: after);
      return (page.nodes, page.nextCursor);
    });
    final all = await pager.all().toList();
    expect(all.map((a) => a.id), ['1', '2']);
    expect(sent()['variables'], {'first': 1, 'withComments': false});
    expect(sent(1)['variables'], {
      'first': 1,
      'after': 'c1',
      'withComments': false,
    });
  });

  test('custom DateTime scalar variable', () async {
    adapter.body = {
      'data': {'articlesSince': <Object>[]},
    };
    await api.articlesSince(DateTime.utc(2026));
    expect(
      sent()['query'],
      startsWith(
        r'query ArticlesSince($since: DateTime!, $withComments: Boolean!)',
      ),
    );
    expect(sent()['variables']['since'], '2026-01-01T00:00:00.000Z');
  });

  test('subscription over WebSocketTransport', () async {
    final comments = <Comment>[];
    final sub = api.commentAdded('1').listen(comments.add);
    await pumpEventQueue();
    final server = servers.single;
    expect((await server.next())['type'], 'connection_init');
    server.send({'type': 'connection_ack'});
    final start = await server.next();
    expect(start['payload']['operationName'], 'CommentAdded');
    expect(start['payload']['variables'], {'articleId': '1'});
    expect(
      start['payload']['query'],
      startsWith(r'subscription CommentAdded($articleId: ID!) {'),
    );
    server.send({
      'id': start['id'],
      'type': 'next',
      'payload': {
        'data': {
          'commentAdded': {'id': 'c9', 'body': 'Hi', 'author': _author},
        },
      },
    });
    await pumpEventQueue();
    expect(comments.single.id, 'c9');
    await sub.cancel();
    expect((await server.next())['type'], 'complete');
  });

  test('subscription GqlResponse stream keeps errors', () async {
    final events = <GqlResponse<Article>>[];
    api.articlePublished().listen(events.add);
    await pumpEventQueue();
    final server = servers.single;
    await server.next();
    server.send({'type': 'connection_ack'});
    final start = await server.next();
    server.send({
      'id': start['id'],
      'type': 'next',
      'payload': {
        'data': {'articlePublished': _article('7')},
        'errors': [
          {'message': 'followers unavailable'},
        ],
      },
    });
    await pumpEventQueue();
    expect(events.single.data?.id, '7');
    expect(events.single.errors.single.message, 'followers unavailable');
    expect(events.single.response, isNull);
  });
}
