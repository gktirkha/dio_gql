import 'package:dio/dio.dart';
import 'package:dio_graphql/dio_graphql.dart';

/// A call's outcome, for APIs that return results instead of throwing.
sealed class Result<T> {
  const Result();
}

/// The call succeeded with [value].
class Ok<T> extends Result<T> {
  const Ok(this.value);
  final T value;
}

/// The call failed: GraphQL errors, or an HTTP or network error.
class Failure<T> extends Result<T> {
  const Failure(this.error);
  final Object error;

  /// The GraphQL error codes, such as `NOT_FOUND`, if the server sent any.
  List<String?> get codes => switch (error) {
    final GraphQLException e => [for (final err in e.errors) err.code],
    _ => const [],
  };
}

/// Turns `Future<T>` into `Future<Result<T>>`: the method returns a
/// [Failure] instead of throwing.
class ResultAdapter<T> extends CallAdapter<Future<T>, Future<Result<T>>> {
  @override
  Future<Result<T>> adapt(Future<T> Function() call) async {
    try {
      return Ok(await call());
    } on GraphQLException catch (e) {
      return Failure(e);
    } on DioException catch (e) {
      return Failure(e);
    }
  }
}
