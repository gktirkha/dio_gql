import 'package:dio/dio.dart';

import 'graphql_error.dart';

/// A GraphQL result that keeps errors and partial data instead of throwing.
///
/// Return `Future<GqlResponse<T>>` from an API method to get one.
class GqlResponse<T> {
  /// Creates a [GqlResponse].
  const GqlResponse({
    required this.data,
    required this.errors,
    this.response,
    this.extensions,
  });

  /// The parsed root field, or `null` if the server returned none.
  final T? data;

  /// The response's errors. Empty when the operation succeeded.
  final List<GraphQLError> errors;

  /// The response's `extensions`.
  final Map<String, dynamic>? extensions;

  /// The HTTP response, or `null` for subscription events.
  final Response<dynamic>? response;

  /// Whether the response has errors.
  bool get hasErrors => errors.isNotEmpty;
}
