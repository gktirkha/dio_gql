import 'dart:convert';

import 'package:dio/dio.dart';

import 'graphql_error.dart';
import 'gql_response.dart';
import 'gql_content_type.dart';
import 'gql_keys.dart';
import 'gql_method.dart';
import 'multipart.dart';
import 'parse_error_logger.dart';
import 'parse_runner.dart';
import 'subscriptions.dart';

/// Keys dio_graphql adds to `RequestOptions.extra`, for interceptors.
abstract final class GqlExtra {
  /// The operation name, such as `GetUser`.
  static const operationName = 'gql.operationName';

  /// `query` or `mutation`.
  static const operationType = 'gql.operationType';

  /// Whether the request is a multipart upload.
  static const hasUploads = 'gql.hasUploads';

  /// The [GqlKeys] of the operation, so interceptors read the body with the
  /// same key names. `GqlOperation.of(options)` reads it.
  static const keys = 'gql.keys';

  /// The same key names as [keys], as a plain `Map<String, String>`
  /// ([GqlKeys.toMap]), so debug tools and other packages can read the body
  /// without importing dio_graphql.
  static const keyNames = 'gql.keyNames';

  /// How many times `GqlInterceptor.retry` has resent the request.
  static const retries = 'gql.retries';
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

  /// Decodes a GraphQL result object (`data`, `errors`, `extensions`, or
  /// the names in [keys]).
  factory GqlRawResult.fromJson(
    Map<String, dynamic> body, {
    Response<dynamic>? response,
    DioException? dioException,
    GqlKeys keys = const GqlKeys(),
  }) => GqlRawResult(
    data: (body[keys.data] as Map?)?.cast<String, dynamic>(),
    errors: parseErrors(body[keys.errors], keys: keys),
    extensions: (body[keys.extensions] as Map?)?.cast<String, dynamic>(),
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
  /// body: a non-2xx status, or an interceptor of yours that rejected it.
  final DioException? dioException;

  /// Parses an `errors` array, reading codes at [GqlKeys.errorCode].
  static List<GraphQLError> parseErrors(
    Object? errors, {
    GqlKeys keys = const GqlKeys(),
  }) => [
    for (final e in (errors as List?) ?? const [])
      if (e is Map)
        GraphQLError.fromJson(e.cast<String, dynamic>(), keys: keys),
  ];

  GraphQLException _exception(List<GraphQLError> errors) => GraphQLException(
    errors,
    data: data,
    extensions: extensions,
    response: response,
    dioException: dioException,
  );

  /// The root [field] of [data], or all of [data] when [field] is `null`
  /// (operations that select several root fields, `@Query.roots`).
  Object? _valueOf(String? field) => field == null ? data : data?[field];

  static String _missing(String? field) => field == null
      ? 'No data returned.'
      : 'No data returned for non-nullable "$field".';

  /// Returns the root [field] parsed with [convert], or throws a
  /// [GraphQLException] if there are errors or a non-nullable result is
  /// missing. A `null` [field] parses all of `data`, for operations that
  /// select several root fields.
  T unwrap<T>(
    String? field,
    T Function(Object? json) convert, {
    required bool nullable,
    ParseErrorLogger? errorLogger,
    String? operationName,
    String operationType = 'query',
  }) {
    if (errors.isNotEmpty) throw _exception(errors);
    final value = _valueOf(field);
    if (value == null && !nullable) {
      throw _exception([GraphQLError(message: _missing(field))]);
    }
    return _parse(
      value,
      convert,
      field,
      errorLogger,
      operationName,
      operationType,
    );
  }

  /// Runs [convert] on [value], telling [errorLogger] if it throws.
  T _parse<T>(
    Object? value,
    T Function(Object? json) convert,
    String? field,
    ParseErrorLogger? errorLogger,
    String? operationName,
    String operationType,
  ) {
    if (errorLogger == null) return convert(value);
    try {
      return convert(value);
    } on Object catch (e, s) {
      errorLogger.logError(
        e,
        s,
        GqlParseContext(
          operationType: operationType,
          operationName: operationName,
          field: field ?? '',
          json: value,
          response: response,
        ),
      );
      rethrow;
    }
  }

  /// Like [unwrap], but parses with [parseRunner], such as `Isolate.run`,
  /// when one is given. Errors are checked here first, so only [convert]
  /// goes to the runner. [convert] must be sendable to wherever the runner
  /// runs it: generated code passes a static method.
  Future<T> unwrapAsync<T>(
    String? field,
    T Function(Object? json) convert, {
    required bool nullable,
    GqlParseRunner? parseRunner,
    ParseErrorLogger? errorLogger,
    String? operationName,
    String operationType = 'query',
  }) async {
    if (parseRunner == null) {
      return unwrap(
        field,
        convert,
        nullable: nullable,
        errorLogger: errorLogger,
        operationName: operationName,
        operationType: operationType,
      );
    }
    if (errors.isNotEmpty) throw _exception(errors);
    final value = _valueOf(field);
    if (value == null && !nullable) {
      throw _exception([GraphQLError(message: _missing(field))]);
    }
    return _parseOn(
      parseRunner,
      value,
      convert,
      field,
      errorLogger,
      operationName,
      operationType,
    );
  }

  /// Like [toResponse], but parses with [parseRunner] when one is given.
  Future<GqlResponse<T>> toResponseAsync<T>(
    String? field,
    T Function(Object? json) convert, {
    GqlParseRunner? parseRunner,
    ParseErrorLogger? errorLogger,
    String? operationName,
    String operationType = 'query',
  }) async {
    if (parseRunner == null) {
      return toResponse(
        field,
        convert,
        errorLogger: errorLogger,
        operationName: operationName,
        operationType: operationType,
      );
    }
    final value = _valueOf(field);
    return GqlResponse<T>(
      data: value == null
          ? null
          : await _parseOn(
              parseRunner,
              value,
              convert,
              field,
              errorLogger,
              operationName,
              operationType,
            ),
      errors: errors,
      extensions: extensions,
      response: response,
    );
  }

  Future<T> _parseOn<T>(
    GqlParseRunner runner,
    Object? value,
    T Function(Object? json) convert,
    String? field,
    ParseErrorLogger? errorLogger,
    String? operationName,
    String operationType,
  ) async {
    try {
      return await runParse(runner, convert, value);
    } on Object catch (e, s) {
      errorLogger?.logError(
        e,
        s,
        GqlParseContext(
          operationType: operationType,
          operationName: operationName,
          field: field ?? '',
          json: value,
          response: response,
        ),
      );
      rethrow;
    }
  }

  /// Throws a [GraphQLException] if there are errors.
  void ensureNoErrors() {
    if (errors.isNotEmpty) throw _exception(errors);
  }

  /// Wraps the result in a [GqlResponse], keeping errors and partial data.
  GqlResponse<T> toResponse<T>(
    String? field,
    T Function(Object? json) convert, {
    ParseErrorLogger? errorLogger,
    String? operationName,
    String operationType = 'query',
  }) {
    final value = _valueOf(field);
    return GqlResponse<T>(
      data: value == null
          ? null
          : _parse(
              value,
              convert,
              field,
              errorLogger,
              operationName,
              operationType,
            ),
      errors: errors,
      extensions: extensions,
      response: response,
    );
  }
}

/// Runs GraphQL operations over Dio. Called by generated code.
abstract final class GqlRuntime {
  /// Headers sent with multipart and GET requests unless changed with
  /// `@GraphQLApi(preflightHeaders:)`: Apollo Server's CSRF header.
  static const defaultPreflightHeaders = {'Apollo-Require-Preflight': 'true'};

  /// Sends one operation through [dio] and decodes the response.
  ///
  /// Any [method] works for any operation. [inUrl] puts the document,
  /// operation name and variables in the URL instead of the body; when
  /// `null` it follows [GqlMethod.sendsBody] (URL for GET and HEAD, body for
  /// the rest). File uploads need a body.
  ///
  /// [contentType] picks the body: a [GqlContentType.multipart] type sends a
  /// multipart request, even without files; any other type sends the JSON
  /// request with that content type. When `null`, the request is JSON, or
  /// multipart when it has files. Requests in the URL have no body and
  /// ignore it.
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
    Map<String, String> preflightHeaders = defaultPreflightHeaders,
    GqlKeys keys = const GqlKeys(),
    GqlMethod method = GqlMethod.post,
    bool? inUrl,
    String? contentType,
  }) async {
    final extracted = extractUploads(variables, root: keys.variables);
    final hasUploads = extracted.files.isNotEmpty;
    final urlOnly = inUrl ?? !method.sendsBody;
    if (urlOnly && hasUploads) {
      throw ArgumentError(
        'File uploads need a body; this ${method.httpName} request puts '
        'everything in the URL. Pass `inUrl: false`.',
      );
    }
    final type =
        contentType ??
        (hasUploads ? GqlContentType.multipart : GqlContentType.json);
    final isMultipart = !urlOnly && GqlContentType.isMultipart(type);
    if (hasUploads && !isMultipart) {
      throw ArgumentError(
        'File uploads need a multipart content type, not "$type".',
      );
    }
    final payload = keys.request(
      document: document,
      operationName: operationName,
      variables: extracted.variables,
    );

    final requestHeaders = <String, dynamic>{...?headers};
    // CSRF protection (such as Apollo's) rejects GET requests and bodies a
    // browser sends without a CORS preflight (multipart, text/plain) unless
    // a header forces one.
    if ((urlOnly || GqlContentType.isSimple(type)) && uploadPreflightHeader) {
      for (final MapEntry(:key, :value) in preflightHeaders.entries) {
        final name = key.toLowerCase();
        if (!requestHeaders.keys.any((k) => k.toLowerCase() == name)) {
          requestHeaders[key] = value;
        }
      }
    }

    final options = Options(
      method: method.httpName,
      headers: requestHeaders,
      // FormData sets its own multipart type with the boundary.
      contentType: urlOnly || isMultipart ? null : type,
      responseType: ResponseType.json,
      extra: {
        ...?extra,
        GqlExtra.operationName: operationName,
        GqlExtra.operationType: operationType,
        GqlExtra.hasUploads: hasUploads,
        GqlExtra.keys: keys,
        GqlExtra.keyNames: keys.toMap(),
      },
    );

    var requestOptions = options.compose(
      dio.options,
      '',
      data: urlOnly
          ? null
          : isMultipart
          ? buildMultipartBody(payload, extracted.files, keys: keys)
          // Dio encodes a map as JSON only for JSON types; encode it here
          // for any other.
          : Transformer.isJsonMimeType(type)
          ? payload
          : jsonEncode(payload),
      queryParameters: urlOnly
          ? {
              keys.query: document,
              keys.operationName: ?operationName,
              if (extracted.variables.isNotEmpty)
                keys.variables: jsonEncode(extracted.variables),
            }
          : null,
      cancelToken: cancelToken,
      onSendProgress: onSendProgress,
      onReceiveProgress: onReceiveProgress,
    );
    if (baseUrl != null) {
      requestOptions = requestOptions.copyWith(baseUrl: baseUrl);
    }

    try {
      final response = await dio.fetch<dynamic>(requestOptions);
      return _decode(response, keys: keys);
    } on DioException catch (e) {
      // Servers like Apollo answer 400 with a GraphQL error body for
      // validation errors. Keep those as GraphQL errors.
      final response = e.response;
      if (response != null) {
        final body = asJsonMap(response.data);
        if (body != null && body[keys.errors] is List) {
          return _decode(response, dioException: e, keys: keys);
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
    GqlKeys keys = const GqlKeys(),
  }) {
    if (transport == null) {
      throw StateError(
        'No SubscriptionTransport. Pass `subscriptionTransport:` to the API '
        'factory, for example a WebSocketTransport.',
      );
    }
    final extracted = extractUploads(variables, root: keys.variables);
    if (extracted.files.isNotEmpty) {
      throw ArgumentError('Subscriptions cannot send file uploads.');
    }
    return transport.subscribe(
      GqlRequest(
        document: document,
        operationName: operationName,
        variables: extracted.variables,
        keys: keys,
      ),
    );
  }

  static GqlRawResult _decode(
    Response<dynamic> response, {
    DioException? dioException,
    required GqlKeys keys,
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
      keys: keys,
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
