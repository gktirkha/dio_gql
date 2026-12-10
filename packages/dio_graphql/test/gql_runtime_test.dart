import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:dio_graphql/dio_graphql.dart';
import 'package:test/test.dart';

import 'fake_adapter.dart';

void main() {
  late Dio dio;
  late FakeAdapter adapter;

  setUp(() {
    adapter = FakeAdapter({
      'data': {
        'user': {'id': '1'},
      },
    });
    dio = Dio(BaseOptions(baseUrl: 'https://dio.example/graphql'))
      ..httpClientAdapter = adapter;
  });

  Future<GqlRawResult> run({
    String? baseUrl,
    Map<String, dynamic> variables = const {},
    Map<String, dynamic>? headers,
  }) => GqlRuntime.execute(
    dio,
    baseUrl: baseUrl,
    document: 'query GetUser { user { id } }',
    operationName: 'GetUser',
    operationType: 'query',
    variables: variables,
    headers: headers,
  );

  test('posts JSON body with metadata in extra', () async {
    final result = await run(variables: {'id': '1'});
    final req = adapter.requests.single;
    expect(req.uri.toString(), 'https://dio.example/graphql');
    expect(req.method, 'POST');
    expect(req.extra[GqlExtra.operationName], 'GetUser');
    expect(req.extra[GqlExtra.operationType], 'query');
    expect(req.extra[GqlExtra.hasUploads], false);
    expect(jsonDecode(adapter.bodies.single), {
      'query': 'query GetUser { user { id } }',
      'operationName': 'GetUser',
      'variables': {'id': '1'},
    });
    expect(result.unwrap('user', (j) => j, nullable: false), {'id': '1'});
  });

  test('baseUrl argument overrides dio baseUrl', () async {
    await run(baseUrl: 'https://other.example/gql');
    expect(adapter.requests.single.uri.toString(), 'https://other.example/gql');
  });

  test('keeps dio default headers and adds per-call headers', () async {
    dio.options.headers['Authorization'] = 'Bearer t';
    await run(headers: {'X-Trace': 'abc'});
    final h = adapter.requests.single.headers;
    expect(h['Authorization'], 'Bearer t');
    expect(h['X-Trace'], 'abc');
  });

  test('unwrap throws GraphQLException on errors', () async {
    adapter.body = {
      'data': null,
      'errors': [
        {
          'message': 'Token expired',
          'path': ['user'],
          'extensions': {'code': 'UNAUTHENTICATED'},
        },
      ],
    };
    final result = await run();
    expect(
      () => result.unwrap('user', (j) => j, nullable: true),
      throwsA(
        isA<GraphQLException>().having(
          (e) => e.errors.single.code,
          'code',
          'UNAUTHENTICATED',
        ),
      ),
    );
  });

  test('toResponse keeps partial data and errors', () async {
    adapter.body = {
      'data': {
        'user': {'id': '1'},
      },
      'errors': [
        {'message': 'partial'},
      ],
    };
    final r = (await run()).toResponse('user', (j) => j);
    expect(r.data, {'id': '1'});
    expect(r.hasErrors, isTrue);
  });

  test('null non-nullable field throws', () async {
    adapter.body = {
      'data': {'user': null},
    };
    final result = await run();
    expect(
      () => result.unwrap('user', (j) => j, nullable: false),
      throwsA(isA<GraphQLException>()),
    );
    expect(result.unwrap('user', (j) => j, nullable: true), isNull);
  });

  test('a null field parses all of data (roots)', () async {
    adapter.body = {
      'data': {
        'home': {'name': 'h'},
        'flat': {'name': 'f'},
      },
    };
    final result = await run();
    expect(result.unwrap(null, (j) => j, nullable: false), {
      'home': {'name': 'h'},
      'flat': {'name': 'f'},
    });
    expect(
      (await result.unwrapAsync(null, (j) => j, nullable: false)),
      containsPair('flat', {'name': 'f'}),
    );
    expect(result.toResponse(null, (j) => j).data, isA<Map<String, dynamic>>());
  });

  test('a null field with no data throws, or is null when nullable', () async {
    adapter.body = {'data': null};
    final result = await run();
    expect(
      () => result.unwrap(null, (j) => j, nullable: false),
      throwsA(
        isA<GraphQLException>().having(
          (e) => e.errors.single.message,
          'message',
          'No data returned.',
        ),
      ),
    );
    expect(result.unwrap(null, (j) => j, nullable: true), isNull);
  });

  test('a null field reports an empty field to the error logger', () async {
    adapter.body = {
      'data': {'home': 1},
    };
    final result = await run();
    final logger = _RecordingLogger();
    expect(
      () => result.unwrap(
        null,
        (j) => throw const FormatException('bad'),
        nullable: false,
        errorLogger: logger,
      ),
      throwsFormatException,
    );
    expect(logger.contexts.single.field, '');
    expect(logger.contexts.single.json, {'home': 1});
  });

  test('400 with GraphQL body becomes GraphQL errors', () async {
    adapter
      ..status = 400
      ..body = {
        'errors': [
          {'message': 'Cannot query field "x"'},
        ],
      };
    final result = await run();
    expect(result.errors.single.message, 'Cannot query field "x"');
    expect(result.dioException, isNotNull);
  });

  test('400 without GraphQL body rethrows DioException', () async {
    adapter
      ..status = 500
      ..body = {'oops': true};
    expect(run, throwsA(isA<DioException>()));
  });

  group('your own interceptors', () {
    setUp(() {
      adapter.body = {
        'data': null,
        'errors': [
          {
            'message': 'expired',
            'extensions': {'code': 'UNAUTHENTICATED'},
          },
        ],
      };
    });

    test('a rejected 200 still reports its GraphQL errors', () async {
      DioException? seen;
      dio.interceptors.addAll([
        InterceptorsWrapper(
          onResponse: (r, h) => h.reject(
            DioException(requestOptions: r.requestOptions, response: r),
            true,
          ),
        ),
        InterceptorsWrapper(
          onError: (e, h) {
            seen = e;
            h.next(e);
          },
        ),
      ]);
      final result = await run();
      expect(seen, isNotNull);
      expect(result.errors.single.code, 'UNAUTHENTICATED');
      expect(result.dioException, same(seen));
    });

    test('an interceptor can refresh and retry from onResponse', () async {
      dio.interceptors.add(
        InterceptorsWrapper(
          onResponse: (r, h) async {
            final body = GqlRuntime.asJsonMap(r.data);
            final expired = GqlRawResult.parseErrors(body?['errors'])
                .any((e) => e.code == 'UNAUTHENTICATED');
            if (!expired) return h.next(r);
            adapter.body = {
              'data': {
                'user': {'id': '2'},
              },
            };
            h.resolve(await dio.fetch<dynamic>(r.requestOptions));
          },
        ),
      );
      final result = await run();
      expect(result.unwrap('user', (j) => j, nullable: false), {'id': '2'});
    });
  });

  group('GET', () {
    Future<GqlRawResult> get({
      String operationType = 'query',
      Map<String, dynamic> variables = const {},
      GqlKeys keys = const GqlKeys(),
      bool preflight = true,
    }) => GqlRuntime.execute(
      dio,
      baseUrl: null,
      document: 'query GetUser { user { id } }',
      operationName: 'GetUser',
      operationType: operationType,
      variables: variables,
      keys: keys,
      uploadPreflightHeader: preflight,
      method: GqlMethod.get,
    );

    test('sends the query in the URL without a body', () async {
      final r = await get(variables: {'id': '1'});
      final req = adapter.requests.single;
      expect(req.method, 'GET');
      expect(req.uri.path, '/graphql');
      expect(req.uri.queryParameters, {
        'query': 'query GetUser { user { id } }',
        'operationName': 'GetUser',
        'variables': '{"id":"1"}',
      });
      expect(adapter.bodies.single, isEmpty);
      expect(req.headers['Apollo-Require-Preflight'], 'true');
      expect(r.unwrap('user', (j) => j, nullable: false), {'id': '1'});
    });

    test('leaves out empty variables and uses custom keys', () async {
      await get(
        keys: const GqlKeys(query: 'q', operationName: 'op'),
      );
      expect(adapter.requests.single.uri.queryParameters, {
        'q': 'query GetUser { user { id } }',
        'op': 'GetUser',
      });
    });

    test('preflight header can be turned off', () async {
      await get(preflight: false);
      expect(
        adapter.requests.single.headers.containsKey('Apollo-Require-Preflight'),
        isFalse,
      );
    });

    test('sends mutations too, but not uploads in the URL', () async {
      await get(operationType: 'mutation');
      expect(adapter.requests.single.method, 'GET');
      adapter.requests.clear();
      expect(
        () => get(
          variables: {
            'file': GqlUpload.fromBytes([1], filename: 'a'),
          },
        ),
        throwsArgumentError,
      );
      expect(adapter.requests, isEmpty);
    });
  });

  group('QUERY', () {
    Future<GqlRawResult> query({
      String operationType = 'query',
      Map<String, dynamic> variables = const {},
    }) => GqlRuntime.execute(
      dio,
      baseUrl: null,
      document: 'query GetUser { user { id } }',
      operationName: 'GetUser',
      operationType: operationType,
      variables: variables,
      method: GqlMethod.query,
    );

    test('sends the body like POST under the QUERY method', () async {
      final r = await query(variables: {'id': '1'});
      final req = adapter.requests.single;
      expect(req.method, 'QUERY');
      expect(req.uri.queryParameters, isEmpty);
      expect(req.contentType, startsWith('application/json'));
      expect(jsonDecode(adapter.bodies.single), {
        'query': 'query GetUser { user { id } }',
        'operationName': 'GetUser',
        'variables': {'id': '1'},
      });
      expect(r.unwrap('user', (j) => j, nullable: false), {'id': '1'});
    });

    test('can send uploads', () async {
      await query(
        variables: {
          'file': GqlUpload.fromBytes([1], filename: 'a'),
        },
      );
      final req = adapter.requests.single;
      expect(req.method, 'QUERY');
      expect(req.contentType, startsWith('multipart/form-data'));
    });

    test('sends mutations too', () async {
      await query(operationType: 'mutation');
      expect(adapter.requests.single.method, 'QUERY');
      expect(jsonDecode(adapter.bodies.single)['operationName'], 'GetUser');
    });

    test('httpName', () {
      expect(GqlMethod.values.map((m) => m.httpName), [
        'POST',
        'GET',
        'QUERY',
        'PUT',
        'PATCH',
        'DELETE',
        'HEAD',
        'OPTIONS',
      ]);
    });
  });

  group('other methods', () {
    Future<GqlRawResult> send(
      GqlMethod method, {
      String operationType = 'mutation',
    }) => GqlRuntime.execute(
      dio,
      baseUrl: null,
      document: 'mutation M { m }',
      operationName: 'M',
      operationType: operationType,
      variables: {'id': '1'},
      method: method,
    );

    for (final method in [GqlMethod.put, GqlMethod.patch, GqlMethod.delete]) {
      test('${method.httpName} sends a body, for mutations too', () async {
        await send(method);
        final req = adapter.requests.single;
        expect(req.method, method.httpName);
        expect(jsonDecode(adapter.bodies.single)['variables'], {'id': '1'});
      });
    }

    test('HEAD puts the query in the URL', () async {
      await send(GqlMethod.head, operationType: 'query');
      final req = adapter.requests.single;
      expect(req.method, 'HEAD');
      expect(req.uri.queryParameters['operationName'], 'M');
    });

    test('OPTIONS sends a body', () async {
      await send(GqlMethod.options, operationType: 'query');
      expect(adapter.requests.single.method, 'OPTIONS');
      expect(jsonDecode(adapter.bodies.single)['operationName'], 'M');
    });

    test('every method works for mutations', () async {
      for (final method in GqlMethod.values) {
        await send(method);
      }
      expect(adapter.requests.map((r) => r.method), [
        for (final m in GqlMethod.values) m.httpName,
      ]);
    });

    test('sendsBody', () {
      expect(GqlMethod.values.where((m) => !m.sendsBody), [
        GqlMethod.get,
        GqlMethod.head,
      ]);
    });

    test('inUrl: false sends a body with GET', () async {
      await GqlRuntime.execute(
        dio,
        baseUrl: null,
        document: 'query GetUser { user { id } }',
        operationName: 'GetUser',
        operationType: 'query',
        variables: {
          'id': '1',
          'file': GqlUpload.fromBytes([1], filename: 'a'),
        },
        method: GqlMethod.get,
        inUrl: false,
      );
      final req = adapter.requests.single;
      expect(req.method, 'GET');
      expect(req.uri.queryParameters, isEmpty);
      expect(req.contentType, startsWith('multipart/form-data'));
    });

    test('inUrl: true puts a POST in the URL', () async {
      await GqlRuntime.execute(
        dio,
        baseUrl: null,
        document: 'query Q { q }',
        operationName: 'Q',
        operationType: 'query',
        variables: {'id': '1'},
        inUrl: true,
      );
      final req = adapter.requests.single;
      expect(req.method, 'POST');
      expect(req.uri.queryParameters, {
        'query': 'query Q { q }',
        'operationName': 'Q',
        'variables': '{"id":"1"}',
      });
      expect(adapter.bodies.single, isEmpty);
    });
  });

  group('content type', () {
    Future<void> send(String? contentType, {Map<String, dynamic>? vars}) =>
        GqlRuntime.execute(
          dio,
          baseUrl: null,
          document: 'mutation M(\$id: ID!) { m(id: \$id) }',
          operationName: 'M',
          operationType: 'mutation',
          variables: vars ?? {'id': '1'},
          contentType: contentType,
        );

    test('defaults to JSON', () async {
      await send(null);
      final req = adapter.requests.single;
      expect(req.contentType, startsWith('application/json'));
      expect(jsonDecode(adapter.bodies.single)['variables'], {'id': '1'});
      expect(req.headers.containsKey('Apollo-Require-Preflight'), isFalse);
    });

    test('multipart without files', () async {
      await send(GqlContentType.multipart);
      final req = adapter.requests.single;
      expect(req.contentType, startsWith('multipart/form-data; boundary='));
      final body = adapter.bodies.single;
      final ops = RegExp(r'name="operations"\r\n\r\n(.*?)\r\n')
          .firstMatch(body)!;
      expect(jsonDecode(ops.group(1)!)['variables'], {'id': '1'});
      expect(body, contains('name="map"\r\n\r\n{}'));
      expect(req.headers['Apollo-Require-Preflight'], 'true');
    });

    test('text/plain sends the JSON request as text', () async {
      await send(GqlContentType.text);
      final req = adapter.requests.single;
      expect(req.contentType, GqlContentType.text);
      expect(jsonDecode(adapter.bodies.single), {
        'query': 'mutation M(\$id: ID!) { m(id: \$id) }',
        'operationName': 'M',
        'variables': {'id': '1'},
      });
      expect(req.headers['Apollo-Require-Preflight'], 'true');
    });

    test('any other type sends the JSON request with that type', () async {
      await send('application/graphql+json');
      final req = adapter.requests.single;
      expect(req.contentType, 'application/graphql+json');
      expect(jsonDecode(adapter.bodies.single)['operationName'], 'M');
      expect(req.headers.containsKey('Apollo-Require-Preflight'), isFalse);
    });

    test('uploads need a multipart type', () {
      expect(
        () => send(
          GqlContentType.json,
          vars: {
            'f': GqlUpload.fromBytes([1], filename: 'a'),
          },
        ),
        throwsArgumentError,
      );
      expect(adapter.requests, isEmpty);
    });
  });

  group('preflight headers', () {
    test('custom headers replace Apollo\'s', () async {
      await GqlRuntime.execute(
        dio,
        baseUrl: null,
        document: 'mutation Up(\$f: Upload!) { up }',
        operationName: 'Up',
        operationType: 'mutation',
        variables: {
          'f': GqlUpload.fromBytes([1], filename: 'a'),
        },
        preflightHeaders: const {'X-CSRF-Protection': '1'},
      );
      final headers = adapter.requests.single.headers;
      expect(headers['X-CSRF-Protection'], '1');
      expect(headers.containsKey('Apollo-Require-Preflight'), isFalse);
    });

    test('a header the call already has is kept', () async {
      await run(
        variables: {
          'f': GqlUpload.fromBytes([1], filename: 'a'),
        },
        headers: {'apollo-require-preflight': 'mine'},
      );
      final headers = adapter.requests.single.headers;
      // Dio's header map ignores case: this is the call's own header.
      expect(headers['Apollo-Require-Preflight'], 'mine');
    });
  });

  group('error codes', () {
    test('read from extensions.code, else the error itself', () {
      final errors = GqlRawResult.parseErrors([
        {
          'message': 'a',
          'extensions': {'code': 'UNAUTHENTICATED'},
        },
        {'message': 'b', 'code': 'BAD_INPUT'},
      ]);
      expect(errors.map((e) => e.code), ['UNAUTHENTICATED', 'BAD_INPUT']);
    });

    test('read at GqlKeys.errorCode', () async {
      adapter.body = {
        'errors': [
          {
            'message': 'nope',
            'extensions': {'type': 'FORBIDDEN', 'code': 403},
          },
        ],
      };
      final r = await GqlRuntime.execute(
        dio,
        baseUrl: null,
        document: 'query Q { q }',
        operationName: 'Q',
        operationType: 'query',
        keys: const GqlKeys(errorCode: 'type'),
      );
      expect(r.errors.single.code, 'FORBIDDEN');
    });

    test('a hand-built error still reads extensions.code', () {
      const e = GraphQLError(message: 'x', extensions: {'code': 'C'});
      expect(e.code, 'C');
      expect(const GraphQLError(message: 'x', code: 'D').code, 'D');
    });
  });

  group('custom keys', () {
    const keys = GqlKeys(
      query: 'q',
      operationName: 'op',
      variables: 'vars',
      data: 'result',
      errors: 'problems',
      extensions: 'meta',
    );

    Future<GqlRawResult> runWith(Map<String, dynamic> variables) =>
        GqlRuntime.execute(
          dio,
          baseUrl: null,
          document: 'query GetUser { user { id } }',
          operationName: 'GetUser',
          operationType: 'query',
          variables: variables,
          keys: keys,
        );

    test('key names travel in extra as a plain map', () async {
      await runWith(const {});
      final names =
          adapter.requests.single.extra[GqlExtra.keyNames]
              as Map<String, String>;
      expect(names, keys.toMap());
      expect(names['query'], 'q');
      expect(names['data'], 'result');
      expect(names['errorCode'], 'code');
      expect(names.keys, hasLength(11));
    });

    test('name the request and read the response', () async {
      adapter.body = {
        'result': {
          'user': {'id': '7'},
        },
        'problems': [
          {'message': 'partial'},
        ],
        'meta': {'cost': 1},
      };
      final r = await runWith({'id': '7'});
      expect(jsonDecode(adapter.bodies.single), {
        'q': 'query GetUser { user { id } }',
        'op': 'GetUser',
        'vars': {'id': '7'},
      });
      expect(r.data, {
        'user': {'id': '7'},
      });
      expect(r.errors.single.message, 'partial');
      expect(r.extensions, {'cost': 1});
    });

    test('name multipart map paths after the variables key', () async {
      await runWith({
        'file': GqlUpload.fromBytes([1], filename: 'a.png'),
      });
      final body = adapter.bodies.single;
      final map = RegExp(r'name="map"\r\n\r\n(.*?)\r\n').firstMatch(body)!;
      expect(jsonDecode(map.group(1)!), {
        '0': ['vars.file'],
      });
      expect(body, contains('"vars":{"file":null}'));
    });

    test('name multipart fields and file parts', () async {
      final file = GqlUpload.fromBytes([1], filename: 'a.png');
      await GqlRuntime.execute(
        dio,
        baseUrl: null,
        document: 'mutation Up(\$a: Upload!, \$b: Upload!) { up }',
        operationName: 'Up',
        operationType: 'mutation',
        variables: {
          'a': file,
          'b': GqlUpload.fromBytes([2], filename: 'b.png'),
        },
        keys: const GqlKeys(operations: 'ops', map: 'files', filePrefix: r'$'),
      );
      final body = adapter.bodies.single;
      expect(body, contains('name="ops"'));
      expect(body, isNot(contains('name="operations"')));
      final map = RegExp(r'name="files"\r\n\r\n(.*?)\r\n').firstMatch(body)!;
      expect(jsonDecode(map.group(1)!), {
        r'$0': ['variables.a'],
        r'$1': ['variables.b'],
      });
      expect(body, contains(r'name="$0"; filename="a.png"'));
      expect(body, contains(r'name="$1"; filename="b.png"'));
    });

    test('add a suffix to file parts', () async {
      await GqlRuntime.execute(
        dio,
        baseUrl: null,
        document: 'mutation Up(\$a: Upload!) { up }',
        operationName: 'Up',
        operationType: 'mutation',
        variables: {
          'a': GqlUpload.fromBytes([1], filename: 'a.png'),
        },
        keys: const GqlKeys(filePrefix: 'file_', fileSuffix: '_upload'),
      );
      final body = adapter.bodies.single;
      final map = RegExp(r'name="map"\r\n\r\n(.*?)\r\n').firstMatch(body)!;
      expect(jsonDecode(map.group(1)!), {
        'file_0_upload': ['variables.a'],
      });
      expect(body, contains('name="file_0_upload"; filename="a.png"'));
    });

    test('read errors from a non-2xx body', () async {
      adapter
        ..status = 400
        ..body = {
          'problems': [
            {'message': 'bad'},
          ],
        };
      final r = await runWith({});
      expect(r.errors.single.message, 'bad');
      expect(r.dioException, isNotNull);
    });
  });

  group('uploads', () {
    test('sends multipart per spec with preflight header', () async {
      final file = GqlUpload.fromBytes([1, 2, 3], filename: 'a.png');
      await run(
        variables: {
          'file': file,
          'input': {
            'images': [
              file,
              GqlUpload.fromBytes([4], filename: 'b.txt'),
            ],
          },
        },
      );
      final req = adapter.requests.single;
      expect(req.extra[GqlExtra.hasUploads], true);
      expect(req.headers['Apollo-Require-Preflight'], 'true');
      expect(req.contentType, startsWith('multipart/form-data'));

      final body = adapter.bodies.single;
      final operations = RegExp(r'name="operations"\r\n\r\n(.*?)\r\n')
          .firstMatch(body)!
          .group(1)!;
      final map = RegExp(r'name="map"\r\n\r\n(.*?)\r\n').firstMatch(body)!;
      expect(jsonDecode(operations)['variables'], {
        'file': null,
        'input': {
          'images': [null, null],
        },
      });
      expect(jsonDecode(map.group(1)!), {
        '0': ['variables.file', 'variables.input.images.0'],
        '1': ['variables.input.images.1'],
      });
      expect(body, contains('filename="a.png"'));
      expect(body, contains('filename="b.txt"'));
    });

    test('uploads inside toJson objects are found', () {
      final file = GqlUpload.fromBytes([1], filename: 'x');
      final extracted = extractUploads({'input': _Input(file)});
      expect(extracted.variables, {
        'input': {'title': 't', 'cover': null},
      });
      expect(extracted.files[file], ['variables.input.cover']);
    });

    test('request can be cloned and resent (retry interceptors)', () async {
      final file = GqlUpload.fromBytes([1, 2, 3], filename: 'a.png');
      await run(variables: {'file': file});
      final first = adapter.requests.single;
      final clone = first.copyWith(data: (first.data as FormData).clone());
      await dio.fetch<dynamic>(clone);
      expect(adapter.bodies[1], contains('filename="a.png"'));
    });
  });
}

class _Input {
  _Input(this.cover);
  final GqlUpload cover;
  Map<String, dynamic> toJson() => {'title': 't', 'cover': cover};
}

class _RecordingLogger implements ParseErrorLogger {
  final contexts = <GqlParseContext>[];

  @override
  void logError(Object error, StackTrace stackTrace, GqlParseContext context) {
    contexts.add(context);
  }
}
