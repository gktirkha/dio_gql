import 'package:dio/dio.dart';

/// Where a parse error happened: the operation, the field and the JSON that
/// `fromJson` could not read.
class GqlParseContext {
  /// Creates a [GqlParseContext].
  const GqlParseContext({
    required this.operationType,
    required this.field,
    this.operationName,
    this.json,
    this.response,
  });

  /// `query`, `mutation` or `subscription`.
  final String operationType;

  /// The operation name, such as `GetUser`.
  final String? operationName;

  /// The root field being parsed, such as `user`. Empty when the operation
  /// parses all of `data` (`@Query.roots`, `@Mutation.roots`).
  final String field;

  /// The value of [field] that failed to parse.
  final Object? json;

  /// The HTTP response, or `null` for subscription events.
  final Response<dynamic>? response;

  /// The request, or `null` for subscription events.
  RequestOptions? get options => response?.requestOptions;
}

/// Told about errors thrown while parsing a result into your models, such
/// as a `fromJson` that meets a missing field or a wrong type. The error is
/// still rethrown afterwards; this is for logging and crash reporting.
///
/// ```dart
/// class CrashlyticsParseLogger implements ParseErrorLogger {
///   @override
///   void logError(Object error, StackTrace stackTrace, GqlParseContext context) {
///     crashlytics.recordError(
///       error,
///       stackTrace,
///       reason: 'Parsing ${context.operationName}.${context.field}',
///     );
///   }
/// }
///
/// final api = UserApi(dio, errorLogger: CrashlyticsParseLogger());
/// ```
///
/// GraphQL errors and network errors are not parse errors and are not
/// logged here.
abstract class ParseErrorLogger {
  /// Called with the [error] a parser threw, its [stackTrace], and where it
  /// happened.
  void logError(Object error, StackTrace stackTrace, GqlParseContext context);
}
