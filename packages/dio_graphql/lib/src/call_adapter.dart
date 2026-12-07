/// Adapts a call returning [R] into a method returning [T], such as
/// `Future<User>` into `Future<Result<User>>`: wrap results, map errors,
/// log or time calls, in one place.
///
/// Extend it with type parameters for the parts that vary, and use them in
/// both types:
///
/// ```dart
/// class ResultAdapter<T> extends CallAdapter<Future<T>, Future<Result<T>>> {
///   @override
///   Future<Result<T>> adapt(Future<T> Function() call) async {
///     try {
///       return Success(await call());
///     } on GraphQLException catch (e) {
///       return Failure(e);
///     }
///   }
/// }
/// ```
///
/// Then return the adapted type and name the adapter, on a method with
/// [UseCallAdapter] or for the whole API with `@GraphQLApi(callAdapter:)`:
///
/// ```dart
/// @Query('user')
/// @UseCallAdapter(ResultAdapter)
/// Future<Result<User>> user(@Arg(type: 'ID!') String id);
/// ```
///
/// The generator matches the method's return type against [T] to find the
/// type arguments (`T = User` above), and builds the call for [R]
/// (`Future<User>`). [R] must be a `Future` (queries and mutations) or a
/// `Stream` (subscriptions) of a type the method could return without the
/// adapter. The adapter needs an unnamed constructor without required
/// parameters; it is created for each call.
abstract class CallAdapter<R, T> {
  /// Creates a [CallAdapter].
  const CallAdapter();

  /// Runs [call], which sends the request and parses the result, and
  /// returns what the method returns.
  T adapt(R Function() call);
}

/// Adapts a method's call with a [CallAdapter] subclass, such as
/// `@UseCallAdapter(ResultAdapter)`. Wins over `@GraphQLApi(callAdapter:)`.
/// The method must return the adapter's adapted type.
class UseCallAdapter {
  /// Creates a [UseCallAdapter] annotation.
  const UseCallAdapter(this.callAdapter);

  /// The [CallAdapter] subclass, without type arguments.
  final Type callAdapter;
}
