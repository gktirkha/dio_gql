import 'dart:async';

import 'package:dio/dio.dart';

import 'gql_keys.dart';
import 'gql_runtime.dart';
import 'graphql_error.dart';

/// What dio_graphql knows about a request, read from its
/// `RequestOptions.extra`.
class GqlOperation {
  /// Creates a [GqlOperation].
  const GqlOperation({
    required this.type,
    this.name,
    this.hasUploads = false,
    this.keys = const GqlKeys(),
    this.retries = 0,
  });

  /// The operation of a request sent by dio_graphql, or `null` for any other
  /// request.
  static GqlOperation? of(RequestOptions options) {
    final extra = options.extra;
    final type = extra[GqlExtra.operationType];
    if (type is! String) return null;
    return GqlOperation(
      type: type,
      name: extra[GqlExtra.operationName] as String?,
      hasUploads: extra[GqlExtra.hasUploads] == true,
      keys: extra[GqlExtra.keys] as GqlKeys? ?? const GqlKeys(),
      retries: extra[GqlExtra.retries] as int? ?? 0,
    );
  }

  /// `query` or `mutation`.
  final String type;

  /// The operation name, such as `GetUser`.
  final String? name;

  /// Whether the request is a multipart upload.
  final bool hasUploads;

  /// The key names the operation uses for its body.
  final GqlKeys keys;

  /// How many times [GqlInterceptor.retry] has resent the request.
  final int retries;
}

/// The outcome of a GraphQL request, as a [GqlInterceptor] sees it.
class GqlResult {
  /// Creates a [GqlResult].
  GqlResult({
    required this.operation,
    required this.options,
    this.response,
    this.error,
  });

  /// The operation the request carried.
  final GqlOperation operation;

  /// The request.
  final RequestOptions options;

  /// The HTTP response, if there was one. With [error] set, this is the
  /// error's response.
  final Response<dynamic>? response;

  /// Set when Dio raised an error: a non-2xx status, a network failure, or
  /// an earlier interceptor that rejected the request.
  final DioException? error;

  /// The HTTP status, if there was a response.
  int? get statusCode => response?.statusCode;

  /// The response body as a JSON object, if it is one.
  late final Map<String, dynamic>? body = GqlRuntime.asJsonMap(response?.data);

  /// The GraphQL `data`, read with the operation's [GqlKeys].
  Map<String, dynamic>? get data =>
      (body?[operation.keys.data] as Map?)?.cast<String, dynamic>();

  /// The GraphQL `extensions`, read with the operation's [GqlKeys].
  Map<String, dynamic>? get extensions =>
      (body?[operation.keys.extensions] as Map?)?.cast<String, dynamic>();

  /// The GraphQL errors, read with the operation's [GqlKeys].
  late final List<GraphQLError> errors = GqlRawResult.parseErrors(
    body?[operation.keys.errors],
    keys: operation.keys,
  );

  /// Whether any GraphQL error has one of [codes] as its `code`.
  bool hasErrorCode(Iterable<String> codes) =>
      errors.any((e) => codes.contains(e.code));
}

/// A Dio interceptor for dio_graphql requests. Extend it and override the
/// hooks you need; requests that are not GraphQL pass through untouched.
///
/// - [onOperation] runs before each request is sent: add headers, log.
/// - [onResult] runs on each result, success or Dio error, with the GraphQL
///   errors already read with the operation's [GqlKeys]. Return `null` to
///   let it go on, or a [Response] to answer with instead, such as one from
///   [retry]. Throw a [DioException] to fail the request.
///
/// For example, auth with a token refresh:
///
/// ```dart
/// class AuthInterceptor extends GqlInterceptor {
///   AuthInterceptor(this.dio, this.tokens);
///
///   final Dio dio;
///   final TokenStore tokens;
///
///   @override
///   void onOperation(RequestOptions options, GqlOperation operation) {
///     options.headers['Authorization'] = 'Bearer ${tokens.access}';
///   }
///
///   @override
///   Future<Response<dynamic>?> onResult(GqlResult result) async {
///     final expired = result.statusCode == 401 ||
///         result.hasErrorCode(const ['UNAUTHENTICATED']);
///     if (!expired || result.operation.retries > 0) return null;
///     await tokens.refresh(); // share one refresh between requests
///     return retry(dio, result.options);
///   }
/// }
///
/// dio.interceptors.add(AuthInterceptor(dio, tokens));
/// ```
///
/// Extends Dio's [Interceptor], so the hooks of different requests run
/// concurrently: a [retry] from [onResult] does not wait on itself.
abstract class GqlInterceptor extends Interceptor {
  /// Creates a [GqlInterceptor].
  GqlInterceptor();

  /// Called before a GraphQL request is sent. Change [options] in place.
  FutureOr<void> onOperation(RequestOptions options, GqlOperation operation) {}

  /// Called with each GraphQL result. Return `null` to pass it on, or a
  /// [Response] to answer with instead.
  FutureOr<Response<dynamic>?> onResult(GqlResult result) => null;

  /// Sends [options] again through [dio], with its interceptors, and counts
  /// the retry in [GqlOperation.retries]. File uploads are cloned, so they
  /// can be sent again.
  Future<Response<dynamic>> retry(Dio dio, RequestOptions options) {
    final data = options.data;
    return dio.fetch<dynamic>(
      options.copyWith(
        data: data is FormData ? data.clone() : data,
        extra: {
          ...options.extra,
          GqlExtra.retries: (options.extra[GqlExtra.retries] as int? ?? 0) + 1,
        },
      ),
    );
  }

  @override
  Future<void> onRequest(
    RequestOptions options,
    RequestInterceptorHandler handler,
  ) async {
    final operation = GqlOperation.of(options);
    if (operation == null) return handler.next(options);
    try {
      await onOperation(options, operation);
      handler.next(options);
    } on Object catch (e, s) {
      handler.reject(_asDioException(e, s, options), true);
    }
  }

  @override
  Future<void> onResponse(
    Response<dynamic> response,
    ResponseInterceptorHandler handler,
  ) async {
    final options = response.requestOptions;
    final operation = GqlOperation.of(options);
    if (operation == null) return handler.next(response);
    try {
      final replaced = await onResult(
        GqlResult(operation: operation, options: options, response: response),
      );
      replaced == null ? handler.next(response) : handler.resolve(replaced);
    } on Object catch (e, s) {
      handler.reject(_asDioException(e, s, options, response), true);
    }
  }

  @override
  Future<void> onError(
    DioException err,
    ErrorInterceptorHandler handler,
  ) async {
    final options = err.requestOptions;
    final operation = GqlOperation.of(options);
    if (operation == null) return handler.next(err);
    try {
      final replaced = await onResult(
        GqlResult(
          operation: operation,
          options: options,
          response: err.response,
          error: err,
        ),
      );
      replaced == null ? handler.next(err) : handler.resolve(replaced);
    } on Object catch (e, s) {
      handler.next(_asDioException(e, s, options, err.response));
    }
  }

  static DioException _asDioException(
    Object e,
    StackTrace s,
    RequestOptions options, [
    Response<dynamic>? response,
  ]) => e is DioException
      ? e
      : DioException(
          requestOptions: options,
          response: response,
          error: e,
          stackTrace: s,
        );
}
