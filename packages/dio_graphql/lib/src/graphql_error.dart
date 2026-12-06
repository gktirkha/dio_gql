import 'gql_keys.dart';

import 'package:dio/dio.dart';

/// A location in a GraphQL document.
class GraphQLErrorLocation {
  /// Creates a [GraphQLErrorLocation].
  const GraphQLErrorLocation({required this.line, required this.column});

  /// Parses a location from a response.
  factory GraphQLErrorLocation.fromJson(Map<String, dynamic> json) =>
      GraphQLErrorLocation(
        line: (json['line'] as num).toInt(),
        column: (json['column'] as num).toInt(),
      );

  /// 1-based line.
  final int line;

  /// 1-based column.
  final int column;

  @override
  String toString() => '$line:$column';
}

/// One entry of a GraphQL response's `errors` array.
class GraphQLError {
  /// Creates a [GraphQLError].
  const GraphQLError({
    required this.message,
    this.locations,
    this.path,
    this.extensions,
    this._code,
  });

  /// Parses an error from a response, reading its code at
  /// [GqlKeys.errorCode].
  factory GraphQLError.fromJson(
    Map<String, dynamic> json, {
    GqlKeys keys = const GqlKeys(),
  }) {
    final extensions = (json['extensions'] as Map?)?.cast<String, dynamic>();
    return GraphQLError(
      message: json['message']?.toString() ?? 'Unknown GraphQL error',
      locations: (json['locations'] as List?)
          ?.map(
            (e) => GraphQLErrorLocation.fromJson(
              (e as Map).cast<String, dynamic>(),
            ),
          )
          .toList(),
      path: (json['path'] as List?)?.cast<Object>(),
      extensions: extensions,
      code: (extensions?[keys.errorCode] ?? json[keys.errorCode])?.toString(),
    );
  }

  /// Error message.
  final String message;

  /// Locations in the document the error refers to.
  final List<GraphQLErrorLocation>? locations;

  /// Path of the response field that failed, such as `['user', 'posts', 0]`.
  final List<Object>? path;

  /// Server-specific details.
  final Map<String, dynamic>? extensions;

  final String? _code;

  /// The error's code, such as `UNAUTHENTICATED`: `extensions.code` by
  /// default, or where [GqlKeys.errorCode] says.
  String? get code => _code ?? extensions?['code']?.toString();

  @override
  String toString() {
    final where = path == null ? '' : ' at ${path!.join('.')}';
    final c = code == null ? '' : ' [$code]';
    return '$message$c$where';
  }
}

/// Thrown when a GraphQL response has errors, or has no data for a
/// non-nullable result.
class GraphQLException implements Exception {
  /// Creates a [GraphQLException].
  GraphQLException(
    this.errors, {
    this.data,
    this.extensions,
    this.response,
    this.dioException,
  });

  /// The response's errors.
  final List<GraphQLError> errors;

  /// The response's `data`, which may hold partial results.
  final Map<String, dynamic>? data;

  /// The response's `extensions`.
  final Map<String, dynamic>? extensions;

  /// The HTTP response.
  final Response<dynamic>? response;

  /// Set when the server answered with a non-2xx status and a GraphQL
  /// error body.
  final DioException? dioException;

  @override
  String toString() => 'GraphQLException: ${errors.join('; ')}';
}
