import 'dart:convert';

import 'package:dio/dio.dart';

import 'graphql_error.dart';
import 'gql_response.dart';
import 'multipart.dart';
import 'subscriptions.dart';

/// Keys dio_graphql adds to `RequestOptions.extra`, for interceptors.
abstract final class GqlExtra {
  /// The operation name, such as `GetUser`.
  static const operationName = 'gql.operationName';

  /// `query` or `mutation`.
  static const operationType = 'gql.operationType';

  /// Whether the request is a multipart upload.
  static const hasUploads = 'gql.hasUploads';
}

/// A decoded GraphQL response, before the root field is parsed.
class GqlRawResult {
  /// Creates a [GqlRawResult].
  GqlRawResult({
    required this.data,
    required this.errors,
    required this.extensions,
    required this.response,
    this.dioException,
  });

  /// Decodes a GraphQL result object (`data`, `errors`, `extensions`).
  factory GqlRawResult.fromJson(
    Map<String, dynamic> body, {
    Response<dynamic>? response,
    DioException? dioException,
  }) => GqlRawResult(
    data: (body['data'] as Map?)?.cast<String, dynamic>(),
    errors: parseErrors(body['errors']),
    extensions: (body['extensions'] as Map?)?.cast<String, dynamic>(),
    response: response,
    dioException: dioException,
  );

  /// The response's `data`.
  final Map<String, dynamic>? data;

  /// The response's `errors`.
  final List<GraphQLError> errors;

  /// The response's `extensions`.
  final Map<String, dynamic>? extensions;

  /// The HTTP response, or `null` for subscription events.
  final Response<dynamic>? response;

  /// Set when Dio raised an error for a response that still had a GraphQL
  /// body: a non-2xx status, or [GqlErrorInterceptor].
  final DioException? dioException;

  /// Parses an `errors` array.
  static List<GraphQLError> parseErrors(Object? errors) => [
    for (final e in (errors as List?) ?? const [])
      if (e is Map) GraphQLError.fromJson(e.cast<String, dynamic>()),
  ];

  GraphQLException _exception(List<GraphQLError> errors) => GraphQLException(
    errors,
    data: data,
    extensions: extensions,
    response: response,
    dioException: dioException,
  );

  /// Returns the root [field] parsed with [convert], or throws a
  /// [GraphQLException] if there are errors or a non-nullable result is
  /// missing.
  T unwrap<T>(
    String field,
    T Function(Object? json) convert, {
    required bool nullable,
  }) {
    if (errors.isNotEmpty) throw _exception(errors);
    final value = data?[field];
    if (value == null && !nullable) {
      throw _exception([
        GraphQLError(message: 'No data returned for non-nullable "$field".'),
      ]);
    }
    return convert(value);
  }

  /// Throws a [GraphQLException] if there are errors.
  void ensureNoErrors() {
    if (errors.isNotEmpty) throw _exception(errors);
  }

  /// Wraps the result in a [GqlResponse], keeping errors and partial data.
  GqlResponse<T> toResponse<T>(String field, T Function(Object? json) convert) {
    final value = data?[field];
    return GqlResponse<T>(
      data: value == null ? null : convert(value),
      errors: errors,
      extensions: extensions,
      response: response,
    );
  }
}

/// Runs GraphQL operations over Dio. Called by generated code.
abstract final class GqlRuntime {
  /// Sends one operation through [dio] and decodes the response.
  static Future<GqlRawResult> execute(
    Dio dio, {
    required String? baseUrl,
    required String document,
    required String? operationName,
    required String operationType,
    Map<String, dynamic> variables = const {},
    Map<String, dynamic>? headers,
    Map<String, Object?>? extra,
    CancelToken? cancelToken,
    ProgressCallback? onSendProgress,
    ProgressCallback? onReceiveProgress,
    bool uploadPreflightHeader = true,
  }) async {
    final extracted = extractUploads(variables);
    final hasUploads = extracted.files.isNotEmpty;
    final payload = <String, dynamic>{
      'query': document,
      'operationName': ?operationName,
      'variables': extracted.variables,
    };

    final requestHeaders = <String, dynamic>{...?headers};
    if (hasUploads &&
        uploadPreflightHeader &&
        !requestHeaders.keys.any(
          (k) => k.toLowerCase() == 'apollo-require-preflight',
        )) {
      requestHeaders['Apollo-Require-Preflight'] = 'true';
    }

    final options = Options(
      method: 'POST',
      headers: requestHeaders,
      contentType: hasUploads ? null : Headers.jsonContentType,
      responseType: ResponseType.json,
      extra: {
        ...?extra,
        GqlExtra.operationName: operationName,
        GqlExtra.operationType: operationType,
        GqlExtra.hasUploads: hasUploads,
      },
    );

    var requestOptions = options.compose(
      dio.options,
      '',
      data: hasUploads ? buildMultipartBody(payload, extracted.files) : payload,
      cancelToken: cancelToken,
      onSendProgress: onSendProgress,
      onReceiveProgress: onReceiveProgress,
    );
    if (baseUrl != null) {
      requestOptions = requestOptions.copyWith(baseUrl: baseUrl);
    }

    try {
      final response = await dio.fetch<dynamic>(requestOptions);
      return _decode(response);
    } on DioException catch (e) {
      // Servers like Apollo answer 400 with a GraphQL error body for
      // validation errors. Keep those as GraphQL errors.
      final response = e.response;
      if (response != null) {
        final body = asJsonMap(response.data);
        if (body != null && body['errors'] is List) {
          return _decode(response, dioException: e);
        }
      }
      rethrow;
    }
  }

  /// Starts a subscription on [transport]. Called by generated code.
  static Stream<GqlRawResult> subscribe(
    SubscriptionTransport? transport, {
    required String document,
    required String? operationName,
    Map<String, dynamic> variables = const {},
  }) {
    if (transport == null) {
      throw StateError(
        'No SubscriptionTransport. Pass `subscriptionTransport:` to the API '
        'factory, for example a WebSocketTransport.',
      );
    }
    final extracted = extractUploads(variables);
    if (extracted.files.isNotEmpty) {
      throw ArgumentError('Subscriptions cannot send file uploads.');
    }
    return transport.subscribe(
      GqlRequest(
        document: document,
        operationName: operationName,
        variables: extracted.variables,
      ),
    );
  }

  static GqlRawResult _decode(
    Response<dynamic> response, {
    DioException? dioException,
  }) {
    final body = asJsonMap(response.data);
    if (body == null) {
      throw DioException(
        requestOptions: response.requestOptions,
        response: response,
        type: DioExceptionType.badResponse,
        message: 'Response is not a GraphQL JSON object.',
      );
    }
    return GqlRawResult.fromJson(
      body,
      response: response,
      dioException: dioException,
    );
  }

  /// Decodes [data] into a JSON object, or returns `null`.
  static Map<String, dynamic>? asJsonMap(Object? data) {
    if (data is Map) return data.cast<String, dynamic>();
    if (data is String && data.isNotEmpty) {
      try {
        final decoded = jsonDecode(data);
        if (decoded is Map) return decoded.cast<String, dynamic>();
      } on FormatException {
        return null;
      }
    }
    return null;
  }
}

/// Makes GraphQL errors (which arrive with HTTP 200) go through Dio's error
/// pipeline, so `onError` interceptors such as token refresh or retry see
/// them.
///
/// Add it **before** the interceptors that should see the errors:
///
/// ```dart
/// dio.interceptors.addAll([GqlErrorInterceptor(), authInterceptor]);
/// ```
///
/// The rejected `DioException` has a [GraphQLException] as its `error`. If an
/// interceptor resolves the request (for example after refreshing a token
/// and retrying), the API method gets the new response. Otherwise the method
/// still reports the errors as usual: it throws [GraphQLException], or
/// returns them in a `GqlResponse`.
class GqlErrorInterceptor extends Interceptor {
  /// Creates a [GqlErrorInterceptor].
  ///
  /// By default any `errors` entry rejects the response. Pass [shouldReject]
  /// to choose, for example only when `data` is `null` or for some codes.
  GqlErrorInterceptor({this.shouldReject});

  /// Decides whether a result with errors is rejected.
  final bool Function(GqlRawResult result)? shouldReject;

  @override
  void onResponse(
    Response<dynamic> response,
    ResponseInterceptorHandler handler,
  ) {
    final isGraphQL =
        response.requestOptions.extra[GqlExtra.operationType] != null;
    final body = isGraphQL ? GqlRuntime.asJsonMap(response.data) : null;
    if (body == null) return handler.next(response);
    final result = GqlRawResult.fromJson(body, response: response);
    final reject =
        result.errors.isNotEmpty && (shouldReject?.call(result) ?? true);
    if (!reject) return handler.next(response);
    handler.reject(
      DioException(
        requestOptions: response.requestOptions,
        response: response,
        type: DioExceptionType.badResponse,
        error: GraphQLException(
          result.errors,
          data: result.data,
          extensions: result.extensions,
          response: response,
        ),
        message: result.errors.join('; '),
      ),
      true,
    );
  }
}
