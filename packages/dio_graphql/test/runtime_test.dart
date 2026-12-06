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
