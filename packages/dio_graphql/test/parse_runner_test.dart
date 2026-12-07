import 'dart:isolate';

import 'package:dio/dio.dart';
import 'package:dio_graphql/dio_graphql.dart';
import 'package:test/test.dart';

class _Logger implements ParseErrorLogger {
  final logged = <GqlParseContext>[];

  @override
  void logError(Object error, StackTrace stackTrace, GqlParseContext context) =>
      logged.add(context);
}

GqlRawResult _result(Map<String, dynamic> body) => GqlRawResult.fromJson(
  body,
  response: Response<dynamic>(
    requestOptions: RequestOptions(path: '/graphql'),
    data: body,
  ),
);

String _name(Object? json) => (json! as Map)['name'] as String;

/// The isolate the parse ran on.
String _where(Object? json) => Isolate.current.debugName ?? '';

void main() {
  test('Isolate.run is a GqlParseRunner', () async {
    const GqlParseRunner runner = Isolate.run;
    final result = _result({
      'data': {
        'user': {'name': 'Ada'},
      },
    });
    expect(
      await result.unwrapAsync(
        'user',
        _name,
        nullable: false,
        parseRunner: runner,
      ),
      'Ada',
    );
    final main = Isolate.current.debugName;
    final where = await result.unwrapAsync(
      'user',
      _where,
      nullable: false,
      parseRunner: runner,
    );
    expect(where, isNot(main));
  });

  test('the runner gets only the parse; errors are checked first', () async {
    var calls = 0;
    Future<R> counting<R>(Object? Function() parse) async {
      calls++;
      return parse() as R;
    }

    final result = _result({
      'errors': [
        {'message': 'nope'},
      ],
    });
    await expectLater(
      result.unwrapAsync('user', _name, nullable: true, parseRunner: counting),
      throwsA(isA<GraphQLException>()),
    );
    expect(calls, 0);

    final ok = _result({
      'data': {
        'user': {'name': 'Ada'},
      },
    });
    expect(
      await ok.unwrapAsync(
        'user',
        _name,
        nullable: true,
        parseRunner: counting,
      ),
      'Ada',
    );
    expect(calls, 1);
  });

  test('without a runner, parses in place', () async {
    final main = Isolate.current.debugName;
    final result = _result({
      'data': {'user': <String, dynamic>{}},
    });
    expect(await result.unwrapAsync('user', _where, nullable: false), main);
  });

  test('parse errors on the runner are logged and rethrown', () async {
    final logger = _Logger();
    final result = _result({
      'data': {
        'user': {'name': 42},
      },
    });
    await expectLater(
      result.toResponseAsync(
        'user',
        _name,
        parseRunner: Isolate.run,
        errorLogger: logger,
        operationName: 'GetUser',
      ),
      throwsA(isA<TypeError>()),
    );
    expect(logger.logged.single.operationName, 'GetUser');
    expect(logger.logged.single.json, {'name': 42});
  });

  test('toResponseAsync keeps errors with partial data', () async {
    final result = _result({
      'data': {
        'user': {'name': 'Ada'},
      },
      'errors': [
        {'message': 'partial'},
      ],
    });
    final response = await result.toResponseAsync(
      'user',
      _name,
      parseRunner: Isolate.run,
    );
    expect(response.data, 'Ada');
    expect(response.errors.single.message, 'partial');
  });
}
