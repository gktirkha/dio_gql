import 'gql_content_type.dart';
import 'gql_keys.dart';
import 'gql_method.dart';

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
///   Future<User> getUser(@Arg(type: 'ID') String id);
/// }
/// ```
///
/// The endpoint is resolved in this order: the `baseUrl` passed to the
/// factory, then [baseUrl], then `dio.options.baseUrl`.
class GraphQLApi {
  /// Creates a [GraphQLApi] annotation.
  const GraphQLApi({
    this.baseUrl,
    this.uploadPreflightHeader = true,
    this.preflightHeaders,
    this.keys,
    this.queryMethod,
    this.mutationMethod,
    this.inUrl,
    this.contentType,
    this.callAdapter,
    this.parseOnRunner,
  });

  /// The GraphQL endpoint.
  final String? baseUrl;

  /// Whether to send [preflightHeaders] with multipart (file upload) and GET
  /// requests. CSRF protection, such as Apollo Server's, rejects those
  /// requests without a header that forces a CORS preflight.
  final bool uploadPreflightHeader;

  /// The headers [uploadPreflightHeader] sends. Defaults to
  /// `{'Apollo-Require-Preflight': 'true'}`; set your server's, such as
  /// `{'X-CSRF-Protection': '1'}`. A header the call already has is kept.
  final Map<String, String>? preflightHeaders;

  /// Request and response key names for every operation, for servers that
  /// do not use the spec's `query`, `variables`, `data`, `errors` and so on.
  /// An operation's own `keys` win.
  final GqlKeys? keys;

  /// HTTP method for every query, any [GqlMethod]. [GqlMethod.get] sends
  /// the query in the URL by default, so caches and CDNs can store it. A
  /// query's own `method` wins. When unset, the generator's `query_method`
  /// build option applies (default `post`).
  final GqlMethod? queryMethod;

  /// HTTP method for every mutation, any [GqlMethod]. A mutation's own
  /// `method` wins. When unset, the generator's `mutation_method` build
  /// option applies (default `post`).
  final GqlMethod? mutationMethod;

  /// Whether every query and mutation goes in the URL (`true`) or the body
  /// (`false`), whatever its method: `false` sends a body with `GET`, for
  /// example. An operation's own `inUrl` wins. When unset, the method
  /// decides: the URL for GET and HEAD, the body for the rest. Requests in
  /// the URL cannot send file uploads. On the web, browsers drop the body
  /// of GET and HEAD requests, so `false` with those only works off the
  /// web.
  final bool? inUrl;

  /// Content type of every query and mutation, such as
  /// [GqlContentType.multipart]; an operation's own `contentType` wins.
  /// When unset, requests are JSON, or multipart when they carry files.
  final String? contentType;

  /// A `CallAdapter` subclass, such as `ResultAdapter`, for every method
  /// whose return type is the adapter's adapted type, such as
  /// `Future<Result<User>>`. Other methods are generated as usual. A
  /// method's own `@UseCallAdapter` wins.
  final Type? callAdapter;

  /// Whether results are parsed with the `parseRunner` passed to the API
  /// factory, such as `Isolate.run`, for every operation. An operation's
  /// own `parseOnRunner` wins. Without a runner, results are parsed in
  /// place.
  final bool? parseOnRunner;
}

/// Base class for [Query] and [Mutation].
abstract class GraphQLOperation {
  const GraphQLOperation._(
    this.field, {
    this.name,
    this.document,
    this.file,
    this.keys,
    this.contentType,
    this.parseOnRunner,
    this.roots = false,
  });

  /// The root field to select, and to unwrap from `data`.
  ///
  /// With [document] or [file], this only picks the field to unwrap. It can
  /// be omitted when the document selects exactly one root field. `null`
  /// with [roots].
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

  /// Request and response key names for this operation. Overrides
  /// `@GraphQLApi(keys:)`; defaults to the spec's names.
  final GqlKeys? keys;

  /// Content type of the request, such as [GqlContentType.multipart] to
  /// send a request without files as multipart. Overrides
  /// `@GraphQLApi(contentType:)`; when unset, the request is JSON, or
  /// multipart when it carries files. Not used by subscriptions.
  final String? contentType;

  /// Whether this operation's result is parsed with the `parseRunner`
  /// passed to the API factory, such as `Isolate.run`. Overrides
  /// `@GraphQLApi(parseOnRunner:)`. Worth it for large results only: the
  /// JSON and the parsed models are copied between isolates.
  final bool? parseOnRunner;

  /// Whether the operation selects several root fields, one per field of
  /// the return model, and parses all of `data` into it. Set by
  /// `Query.roots` and `Mutation.roots`.
  final bool roots;
}

/// A GraphQL query.
///
/// `@Query('user')` generates the selection set from the method's return
/// type. Use [Query.document] or [Query.file] for a hand-written query.
class Query extends GraphQLOperation {
  /// Generates a query selecting the root [field].
  const Query(
    String super.field, {
    super.name,
    super.keys,
    this.method,
    this.inUrl,
    super.contentType,
    super.parseOnRunner,
  }) : super._();

  /// Generates a query whose root fields are the fields of the return
  /// model, and parses all of `data` into that model:
  ///
  /// ```dart
  /// @freezed
  /// abstract class HomeAndFlat with _$HomeAndFlat {
  ///   const factory HomeAndFlat({required Home home, Flat? flat}) =
  ///       _HomeAndFlat;
  ///   factory HomeAndFlat.fromJson(Map<String, dynamic> json) =>
  ///       _$HomeAndFlatFromJson(json);
  /// }
  ///
  /// @Query.roots()
  /// Future<HomeAndFlat> homeAndFlat(String q);
  /// // query HomeAndFlat($q: String!) {
  /// //   home(q: $q) { … }
  /// //   flat(q: $q) { … }
  /// // }
  /// ```
  ///
  /// A parameter without `@Arg(path:)` is passed to every root field;
  /// `@Arg(path: 'home')` passes it to `home` only, and longer paths reach
  /// nested fields. `@GqlAlias`, `@GqlArgs`, `@GqlInclude` and `@GqlSkipIf`
  /// on the model's fields apply to the root fields.
  const Query.roots({
    super.name,
    super.keys,
    this.method,
    this.inUrl,
    super.contentType,
    super.parseOnRunner,
  }) : super._(null, roots: true);

  /// Uses a hand-written [document].
  const Query.document(
    String document, {
    String? field,
    String? name,
    GqlKeys? keys,
    this.method,
    this.inUrl,
    String? contentType,
    bool? parseOnRunner,
  }) : super._(
         field,
         name: name,
         document: document,
         keys: keys,
         contentType: contentType,
         parseOnRunner: parseOnRunner,
       );

  /// Uses the document in [file] (relative to the package root).
  const Query.file(
    String file, {
    String? field,
    String? name,
    GqlKeys? keys,
    this.method,
    this.inUrl,
    String? contentType,
    bool? parseOnRunner,
  }) : super._(
         field,
         name: name,
         file: file,
         keys: keys,
         contentType: contentType,
         parseOnRunner: parseOnRunner,
       );

  /// HTTP method for this query, any [GqlMethod]. Overrides
  /// `@GraphQLApi(queryMethod:)` and the `query_method` build option
  /// (default [GqlMethod.post]).
  final GqlMethod? method;

  /// Whether this query goes in the URL or the body. Overrides
  /// `@GraphQLApi(inUrl:)`; see there.
  final bool? inUrl;
}

/// A GraphQL mutation. See [Query] for the options.
class Mutation extends GraphQLOperation {
  /// Generates a mutation selecting the root [field].
  const Mutation(
    String super.field, {
    super.name,
    super.keys,
    this.method,
    this.inUrl,
    super.contentType,
    super.parseOnRunner,
  }) : super._();

  /// Generates a mutation whose root fields are the fields of the return
  /// model, run in order by the server. See [Query.roots].
  const Mutation.roots({
    super.name,
    super.keys,
    this.method,
    this.inUrl,
    super.contentType,
    super.parseOnRunner,
  }) : super._(null, roots: true);

  /// Uses a hand-written [document].
  const Mutation.document(
    String document, {
    String? field,
    String? name,
    GqlKeys? keys,
    this.method,
    this.inUrl,
    String? contentType,
    bool? parseOnRunner,
  }) : super._(
         field,
         name: name,
         document: document,
         keys: keys,
         contentType: contentType,
         parseOnRunner: parseOnRunner,
       );

  /// Uses the document in [file] (relative to the package root).
  const Mutation.file(
    String file, {
    String? field,
    String? name,
    GqlKeys? keys,
    this.method,
    this.inUrl,
    String? contentType,
    bool? parseOnRunner,
  }) : super._(
         field,
         name: name,
         file: file,
         keys: keys,
         contentType: contentType,
         parseOnRunner: parseOnRunner,
       );

  /// HTTP method for this mutation, any [GqlMethod]. Overrides
  /// `@GraphQLApi(mutationMethod:)` and the `mutation_method` build option
  /// (default [GqlMethod.post]).
  final GqlMethod? method;

  /// Whether this mutation goes in the URL or the body. Overrides
  /// `@GraphQLApi(inUrl:)`; see there.
  final bool? inUrl;
}

/// A GraphQL subscription. The method must return a `Stream`.
///
/// Subscriptions use the `SubscriptionTransport` passed to the API's
/// factory, not Dio.
class Subscription extends GraphQLOperation {
  /// Generates a subscription selecting the root [field].
  const Subscription(
    String super.field, {
    super.name,
    super.keys,
    super.parseOnRunner,
  }) : super._();

  /// Uses a hand-written [document].
  const Subscription.document(
    String document, {
    String? field,
    String? name,
    GqlKeys? keys,
    bool? parseOnRunner,
  }) : super._(
         field,
         name: name,
         document: document,
         keys: keys,
         parseOnRunner: parseOnRunner,
       );

  /// Uses the document in [file] (relative to the package root).
  const Subscription.file(
    String file, {
    String? field,
    String? name,
    GqlKeys? keys,
    bool? parseOnRunner,
  }) : super._(
         field,
         name: name,
         file: file,
         keys: keys,
         parseOnRunner: parseOnRunner,
       );
}

/// Customizes how a method parameter becomes a GraphQL variable.
///
/// Parameters without another dio_graphql annotation are variables even
/// without `@Arg`. Use it to rename the variable or set its GraphQL type:
///
/// ```dart
/// Future<User> getUser(@Arg(type: 'ID') String id);
/// ```
///
/// With [path], the argument goes on a nested field instead of the root
/// field. The path uses response keys (JSON names), starting below the root:
///
/// ```dart
/// @Query('user')
/// Future<User> getUser(
///   @Arg(type: 'ID') String id,
///   @Arg(path: 'posts', name: 'first') int postLimit, // posts(first: $postLimit)
/// );
/// ```
class Arg {
  /// Creates an [Arg] annotation.
  const Arg({
    this.name,
    this.type,
    this.path,
    this.ignore = false,
    this.required,
  });

  /// Argument name. Defaults to the parameter name. Without [path] it is
  /// also the variable name; with [path] the variable is the parameter name.
  final String? name;

  /// GraphQL type, such as `ID` or `[ID]`. Defaults to a type inferred
  /// from the Dart type. Write it without `!`: it is added where the Dart
  /// type is non-nullable, so `@Arg(type: 'ID') String id` is `ID!` and
  /// `String? id` is `ID`. A `!` you write is kept, unless [required] says
  /// otherwise.
  final String? type;

  /// Dotted path of the nested field that takes this argument, such as
  /// `posts` or `posts.comments`.
  final String? path;

  /// Leaves this parameter out of the operation: it becomes no variable and
  /// no argument, and the generated method simply does not use it. Useful
  /// for parameters that only the caller needs, such as an interface
  /// signature the method must match.
  final bool ignore;

  /// Whether the variable is non-null (`!`) in the operation, whatever the
  /// Dart type says. Leave it `null` (the default) to follow the Dart type:
  /// `String` is `String!`, `String?` is `String`.
  ///
  /// Use it when the method's signature and the schema disagree, such as an
  /// interface that requires a parameter the server takes as optional:
  ///
  /// ```dart
  /// @Query('search')
  /// Future<List<User>> search(@Arg(required: false) String q); // $q: String
  /// ```
  ///
  /// It sets only the outer `!`: list items keep theirs, and it wins over a
  /// `!` written in [type]. With `required: true` on a nullable parameter,
  /// passing `null` leaves the variable out and the server rejects the
  /// request.
  final bool? required;
}

/// Static arguments for a model field.
///
/// Values may be `String`, `num`, `bool`, `null`, lists, maps, [GqlEnum] and
/// [GqlVar]:
///
/// ```dart
/// @GqlArgs({'first': 10, 'orderBy': GqlEnum('CREATED_DESC')})
/// required List<Post> posts,
/// ```
class GqlArgs {
  /// Creates a [GqlArgs] annotation.
  const GqlArgs(this.args);

  /// Argument names and values.
  final Map<String, Object?> args;
}

/// A GraphQL enum value in [GqlArgs], printed without quotes.
class GqlEnum {
  /// Creates a [GqlEnum].
  const GqlEnum(this.value);

  /// The enum value, such as `CREATED_DESC`.
  final String value;
}

/// A reference to an operation variable in [GqlArgs], such as
/// `GqlVar('first')` for `$first`. The variable must be a method parameter.
class GqlVar {
  /// Creates a [GqlVar].
  const GqlVar(this.name);

  /// Variable name without `$`.
  final String name;
}

/// Selects a different GraphQL field and aliases it to this field's JSON
/// key:
///
/// ```dart
/// @GqlAlias('avatar')
/// @GqlArgs({'size': 64})
/// String? smallAvatar, // smallAvatar: avatar(size: 64)
/// ```
class GqlAlias {
  /// Creates a [GqlAlias] annotation.
  const GqlAlias(this.field);

  /// The GraphQL field to select.
  final String field;
}

/// Leaves a model field out of generated selections. The field must be
/// nullable or have a default value.
class GqlIgnore {
  /// Creates a [GqlIgnore] annotation.
  const GqlIgnore();
}

/// Allows a recursive model field, such as `User? manager` inside `User`.
///
/// The model may repeat [maxDepth] more times below the first occurrence;
/// deeper levels leave the field out, so it must be nullable or have a
/// default value.
class GqlRecursion {
  /// Creates a [GqlRecursion] annotation.
  const GqlRecursion({this.maxDepth = 1});

  /// How many nested repeats to select.
  final int maxDepth;
}

/// Adds `@include(if: $variable)` to a model field. [variable] must be a
/// `bool` parameter of every method whose result contains the field.
class GqlInclude {
  /// Creates a [GqlInclude] annotation.
  const GqlInclude(this.variable);

  /// Variable name without `$`.
  final String variable;
}

/// Adds `@skip(if: $variable)` to a model field. See [GqlInclude].
class GqlSkipIf {
  /// Creates a [GqlSkipIf] annotation.
  const GqlSkipIf(this.variable);

  /// Variable name without `$`.
  final String variable;
}

/// Selects a model through a named fragment that is reused across
/// operations:
///
/// ```dart
/// @GqlFragment() // fragment UserFields on User { ... }
/// @freezed
/// abstract class User with _$User { ... }
/// ```
class GqlFragment {
  /// Creates a [GqlFragment] annotation.
  const GqlFragment({this.name, this.on});

  /// Fragment name. Defaults to `<ClassName>Fields`.
  final String? name;

  /// GraphQL type condition. Defaults to the class name.
  final String? on;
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
///
/// On a method, adds headers to that request. On the `@GraphQLApi` class,
/// adds them to every query and mutation; a method's value wins on the same
/// header name.
class StaticHeaders {
  /// Creates a [StaticHeaders] annotation.
  const StaticHeaders(this.value);

  /// Header names and values.
  final Map<String, dynamic> value;
}

/// Adds values to Dio's `RequestOptions.extra`, for your interceptors.
///
/// On a method, adds static values to that request. On the `@GraphQLApi`
/// class, adds them to every query and mutation; a method's value wins on
/// the same key. On a `Map<String, dynamic>` parameter, adds the parameter's
/// entries.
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
