import 'dart:async';

/// Runs the parsing of a result somewhere else, such as on another isolate.
///
/// [parse] turns the response's JSON into your models; the runner calls it
/// and returns its result. One runner handles every result type, so it is
/// generic per call. `Isolate.run` fits as it is:
///
/// ```dart
/// final api = UserApi(dio, parseRunner: Isolate.run);
/// ```
///
/// Anything else is a one-line function:
///
/// ```dart
/// UserApi(dio, parseRunner: <R>(parse) => compute((_) => parse(), null));
/// UserApi(dio, parseRunner: <R>(parse) async =>
///     kIsWeb ? await parse() : await Isolate.run(parse));
/// ```
///
/// Only operations with `parseOnRunner: true`, on the operation or on
/// `@GraphQLApi`, use it. GraphQL errors are checked before it is called.
typedef GqlParseRunner = Future<R> Function<R>(FutureOr<R> Function() parse);

/// Calls [runner] with a closure that only holds [convert] and [json], so
/// it can be sent to another isolate.
Future<T> runParse<T>(
  GqlParseRunner runner,
  T Function(Object? json) convert,
  Object? json,
) => runner<T>(() => convert(json));
