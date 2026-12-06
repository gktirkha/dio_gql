/// Marks an abstract class as a GraphQL API definition.
///
/// `dio_graphql_generator` generates the implementation:
///
/// ```dart
/// @GraphQLApi(baseUrl: 'https://api.example.com/graphql')
/// abstract class UserApi {
///   factory UserApi(Dio dio, {String? baseUrl}) = _UserApi;
///
///   @Query('user')
///   Future<User> getUser(@Arg(type: 'ID!') String id);
/// }
/// ```
///
/// The endpoint is resolved in this order: the `baseUrl` passed to the
/// factory, then [baseUrl], then `dio.options.baseUrl`.
class GraphQLApi {
  /// Creates a [GraphQLApi] annotation.
  const GraphQLApi({this.baseUrl, this.uploadPreflightHeader = true});

  /// The GraphQL endpoint.
  final String? baseUrl;

  /// Whether to send `Apollo-Require-Preflight: true` with multipart
  /// (file upload) requests. Apollo Server's CSRF protection rejects
  /// multipart requests without it; other servers ignore it.
  final bool uploadPreflightHeader;
}

/// Base class for [Query] and [Mutation].
abstract class GraphQLOperation {
  const GraphQLOperation._(this.field, {this.name, this.document, this.file});

  /// The root field to select, and to unwrap from `data`.
  ///
  /// With [document] or [file], this only picks the field to unwrap. It can
  /// be omitted when the document selects exactly one root field.
  final String? field;

  /// Operation name. Defaults to the method name in PascalCase
  /// (`getUser` → `GetUser`).
  final String? name;

  /// A hand-written GraphQL document. Skips query generation; the return
  /// type is still used to parse the response.
  final String? document;

  /// Path of a `.graphql` file, relative to the package root, holding a
  /// hand-written document.
  final String? file;
}

/// A GraphQL query.
///
/// `@Query('user')` generates the selection set from the method's return
/// type. Use [Query.document] or [Query.file] for a hand-written query.
class Query extends GraphQLOperation {
  /// Generates a query selecting the root [field].
  const Query(String super.field, {super.name}) : super._();

  /// Uses a hand-written [document].
  const Query.document(String document, {String? field, String? name})
    : super._(field, name: name, document: document);

  /// Uses the document in [file] (relative to the package root).
  const Query.file(String file, {String? field, String? name})
    : super._(field, name: name, file: file);
}

/// A GraphQL mutation. See [Query] for the options.
class Mutation extends GraphQLOperation {
  /// Generates a mutation selecting the root [field].
  const Mutation(String super.field, {super.name}) : super._();

  /// Uses a hand-written [document].
  const Mutation.document(String document, {String? field, String? name})
    : super._(field, name: name, document: document);

  /// Uses the document in [file] (relative to the package root).
  const Mutation.file(String file, {String? field, String? name})
    : super._(field, name: name, file: file);
}

/// Customizes how a method parameter becomes a GraphQL variable.
///
/// Parameters without another dio_graphql annotation are variables even
/// without `@Arg`. Use it to rename the variable or set its GraphQL type:
///
/// ```dart
/// Future<User> getUser(@Arg(type: 'ID!') String id);
/// ```
class Arg {
  /// Creates an [Arg] annotation.
  const Arg({this.name, this.type});

  /// Variable and argument name. Defaults to the parameter name.
  final String? name;

  /// GraphQL type, such as `ID!` or `[String!]`. Defaults to a type
  /// inferred from the Dart type.
  final String? type;
}

/// Sends the parameter's value as an HTTP header.
class Header {
  /// Creates a [Header] annotation.
  const Header(this.name);

  /// Header name.
  final String name;
}

/// Adds static HTTP headers to a request.
///
/// Named `StaticHeaders` so it does not clash with Dio's `Headers` class.
class StaticHeaders {
  /// Creates a [StaticHeaders] annotation.
  const StaticHeaders(this.value);

  /// Header names and values.
  final Map<String, dynamic> value;
}

/// Adds values to Dio's `RequestOptions.extra`, for your interceptors.
///
/// On a method, adds static values. On a `Map<String, dynamic>` parameter,
/// adds the parameter's entries.
class Extra {
  /// Creates an [Extra] annotation.
  const Extra([this.value = const {}]);

  /// Static values to add.
  final Map<String, Object?> value;
}

/// Marks a `CancelToken` parameter.
class CancelRequest {
  /// Creates a [CancelRequest] annotation.
  const CancelRequest();
}

/// Marks a `ProgressCallback` parameter for upload progress.
class SendProgress {
  /// Creates a [SendProgress] annotation.
  const SendProgress();
}

/// Marks a `ProgressCallback` parameter for download progress.
class ReceiveProgress {
  /// Creates a [ReceiveProgress] annotation.
  const ReceiveProgress();
}
