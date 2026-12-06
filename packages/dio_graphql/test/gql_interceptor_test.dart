import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:dio_graphql/dio_graphql.dart';
import 'package:test/test.dart';

import 'fake_adapter.dart';

/// Answers UNAUTHENTICATED until [validToken] is sent, then data.
class _AuthAdapter extends FakeAdapter {
  _AuthAdapter(this.validToken, {this.status401 = false}) : super(const {});

  String validToken;
  final bool status401;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<List<int>>? requestStream,
    Future<void>? cancelFuture,
  ) {
    final ok = options.headers['Authorization'] == 'Bearer $validToken';
    body = ok
        ? {
            'result': {
              'user': {'id': '1'},
            },
          }
        : {
            'problems': [
              {
                'message': 'expired',
                'extensions': {'code': 'UNAUTHENTICATED'},
              },
            ],
          };
    status = ok || !status401 ? 200 : 401;
    return super.fetch(options, requestStream?.cast(), cancelFuture);
  }
}

class _Auth extends GqlInterceptor {
  _Auth(this.dio);

  final Dio dio;
  String token = 'old';
  int refreshes = 0;
  final seen = <GqlOperation>[];
  final results = <GqlResult>[];

  @override
  void onOperation(RequestOptions options, GqlOperation operation) {
    seen.add(operation);
    options.headers['Authorization'] = 'Bearer $token';
  }

  @override
  Future<Response<dynamic>?> onResult(GqlResult result) async {
    results.add(result);
    final expired =
        result.statusCode == 401 ||
        result.hasErrorCode(const ['UNAUTHENTICATED']);
    if (!expired || result.operation.retries > 0) return null;
    refreshes++;
    token = 'new';
    return retry(dio, result.options);
  }
}

void main() {
  const keys = GqlKeys(data: 'result', errors: 'problems');

  Future<GqlRawResult> run(
    Dio dio, {
    Map<String, dynamic> variables = const {},
  }) => GqlRuntime.execute(
    dio,
    baseUrl: null,
    document: 'query GetUser { user { id } }',
    operationName: 'GetUser',
    operationType: 'query',
    variables: variables,
    keys: keys,
  );

  late Dio dio;
  late _AuthAdapter adapter;
  late _Auth auth;

  setUp(() {
    adapter = _AuthAdapter('new');
    dio = Dio(BaseOptions(baseUrl: 'https://dio.example/graphql'))
      ..httpClientAdapter = adapter;
    auth = _Auth(dio);
    dio.interceptors.add(auth);
  });

  test('passes the operation and its keys to the hooks', () async {
    adapter.validToken = 'old';
    await run(dio);
    final op = auth.seen.single;
    expect(op.type, 'query');
    expect(op.name, 'GetUser');
    expect(op.hasUploads, isFalse);
    expect(op.keys, same(keys));
    expect(op.retries, 0);
    final result = auth.results.single;
    expect(result.data, {
      'user': {'id': '1'},
    });
    expect(result.errors, isEmpty);
  });

  test('reads errors with the keys and retries with a new token', () async {
    final result = await run(dio);
    expect(result.errors, isEmpty);
    expect(result.unwrap('user', (j) => j, nullable: false), {'id': '1'});
    expect(auth.refreshes, 1);
    expect(adapter.requests, hasLength(2));
    expect(auth.seen.last.retries, 1);
    expect(auth.results.first.errors.single.code, 'UNAUTHENTICATED');
  });

  test('retries once, then lets the error through', () async {
    adapter.validToken = 'never';
    await expectLater(
      run(dio).then((r) => r.ensureNoErrors()),
      throwsA(isA<GraphQLException>()),
    );
    expect(auth.refreshes, 1);
    expect(adapter.requests, hasLength(2));
  });

  test('sees Dio errors, such as HTTP 401', () async {
    adapter = _AuthAdapter('new', status401: true);
    dio.httpClientAdapter = adapter;
    final result = await run(dio);
    expect(result.errors, isEmpty);
    expect(auth.results.first.error?.response?.statusCode, 401);
    expect(auth.refreshes, 1);
  });

  test('retry resends file uploads', () async {
    await run(
      dio,
      variables: {
        'file': GqlUpload.fromBytes([1, 2, 3], filename: 'a.png'),
      },
    );
    expect(adapter.requests, hasLength(2));
    expect(adapter.bodies[1], contains('filename="a.png"'));
    expect(auth.seen.first.hasUploads, isTrue);
  });

  test('leaves other requests alone', () async {
    await dio.get<dynamic>('https://dio.example/health');
    expect(auth.seen, isEmpty);
    expect(auth.results, isEmpty);
    expect(adapter.requests.single.headers['Authorization'], isNull);
  });

  test('a thrown error fails the request as a DioException', () async {
    final failing = Dio()..httpClientAdapter = adapter;
    failing.interceptors.add(_Throwing());
    await expectLater(
      run(failing),
      throwsA(isA<DioException>().having((e) => e.error, 'error', 'no token')),
    );
    expect(jsonEncode(adapter.requests), '[]');
  });
}

class _Throwing extends GqlInterceptor {
  @override
  void onOperation(RequestOptions options, GqlOperation operation) =>
      throw 'no token';
}
