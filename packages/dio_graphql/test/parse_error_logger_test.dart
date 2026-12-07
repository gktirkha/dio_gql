import 'package:dio/dio.dart';
import 'package:dio_graphql/dio_graphql.dart';
import 'package:test/test.dart';

class _Logger implements ParseErrorLogger {
  final logged = <(Object, GqlParseContext)>[];

  @override
  void logError(Object error, StackTrace stackTrace, GqlParseContext context) =>
      logged.add((error, context));
}

GqlRawResult _result(Map<String, dynamic> body) => GqlRawResult.fromJson(
  body,
  response: Response<dynamic>(
    requestOptions: RequestOptions(path: '/graphql'),
    data: body,
  ),
);

String _name(Object? json) => (json! as Map)['name'] as String;

void main() {
  late _Logger logger;
  setUp(() => logger = _Logger());

  test('logs a parse error with its context, then rethrows', () {
    final result = _result({
      'data': {
        'user': {'name': 42},
      },
    });
    expect(
      () => result.unwrap(
        'user',
        _name,
        nullable: false,
        errorLogger: logger,
        operationName: 'GetUser',
      ),
      throwsA(isA<TypeError>()),
    );
    final (error, context) = logger.logged.single;
    expect(error, isA<TypeError>());
    expect(context.operationName, 'GetUser');
    expect(context.operationType, 'query');
    expect(context.field, 'user');
    expect(context.json, {'name': 42});
    expect(context.options?.path, '/graphql');
  });

  test('GraphQL errors are not parse errors', () {
    final result = _result({
      'errors': [
        {'message': 'nope'},
      ],
    });
    expect(
      () => result.unwrap('user', _name, nullable: false, errorLogger: logger),
      throwsA(isA<GraphQLException>()),
    );
    expect(logger.logged, isEmpty);
  });

  test('toResponse logs too', () {
    final result = _result({
      'data': {'user': 'not a map'},
    });
    expect(
      () => result.toResponse(
        'user',
        _name,
        errorLogger: logger,
        operationType: 'mutation',
      ),
      throwsA(isA<TypeError>()),
    );
    expect(logger.logged.single.$2.operationType, 'mutation');
  });

  test('parses as before without a logger or an error', () {
    final result = _result({
      'data': {
        'user': {'name': 'Ada'},
      },
    });
    expect(
      result.unwrap('user', _name, nullable: false, errorLogger: logger),
      'Ada',
    );
    expect(logger.logged, isEmpty);
  });
}
