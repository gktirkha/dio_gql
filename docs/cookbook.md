# Cookbook

Recipes for common tasks with `dio_graphql`. Every example assumes an API
class like:

```dart
@GraphQLApi()
abstract class Api {
  factory Api(
    Dio dio, {
    String? baseUrl,
    SubscriptionTransport? subscriptionTransport,
  }) = _Api;
}
```

## Servers with other key names

The GraphQL over HTTP spec names the request keys `query`, `operationName`
and `variables`, and the response keys `data`, `errors` and `extensions`. If
your server uses other names, say so with `GqlKeys`, for the whole API or
for one operation (an operation's keys win):

```dart
@GraphQLApi(keys: GqlKeys(data: 'result', errors: 'problems'))
abstract class UserApi {
  factory UserApi(Dio dio, {String? baseUrl}) = _UserApi;

  @Query('user')                                     // result / problems
  Future<User> user(@Arg(type: 'ID') String id);

  @Mutation('upload', keys: GqlKeys(variables: 'input'))
  Future<FileInfo> upload(GqlUpload file);           // only this one differs
}
```

Only the names you change are passed on; everything else stays as the spec
says. Multipart uploads use the variables key in their `map` paths, and
subscriptions send and read their payloads with the same keys.

Uploads follow the
[multipart request spec](https://github.com/jaydenseric/graphql-multipart-request-spec):
an `operations` field with the request, a `map` field linking file parts to
variables, and file parts named `0`, `1`, … Rename those too:

```dart
@GraphQLApi(keys: GqlKeys(operations: 'ops', map: 'files', filePrefix: r'$'))
// fields `ops` and `files`; file parts `$0`, `$1`, …

@GraphQLApi(keys: GqlKeys(filePrefix: 'file_', fileSuffix: '_upload'))
// file parts `file_0_upload`, `file_1_upload`, …
```

`GraphQLError.code` reads `extensions.code`, then `code` on the error
itself. If your server puts it elsewhere in `extensions`, set
`GqlKeys(errorCode: 'type')`.

## Content type

Requests are JSON, or multipart when they carry files. Pick another
content type per API or per operation with the `GqlContentType` constants,
or any other string:

```dart
@GraphQLApi(contentType: GqlContentType.multipart) // every query and mutation
abstract class ShopApi {
  @Mutation('checkout', contentType: GqlContentType.json) // this one: JSON
  Future<Order> checkout(CheckoutInput input);
}
```

- `GqlContentType.json` (`application/json`): the default.
- `GqlContentType.multipart` (`multipart/form-data`): a GraphQL multipart
  request, even without files (`map` is then `{}`). The default with files.
- `GqlContentType.text` (`text/plain`): the JSON request labelled as text.
- Any other string, such as `'application/graphql+json'`: the JSON request
  with that type.

Files need a multipart type; anything else fails the build. Multipart and
`text/plain` requests carry the [preflight headers](#file-uploads), since
browsers send them without a CORS preflight. Check that your server accepts
the type: graphql-yoga, for example, answers `text/plain` with 415.
Subscriptions and GET queries have no body and ignore the content type.

## HTTP methods and where the request goes

Queries are POSTed by default. To let HTTP caches and CDNs store them, send
them with GET instead: the document, operation name and JSON-encoded
variables go in the URL. Set it for every query of an API, or per query (a
query's own `method` wins):

```dart
@GraphQLApi(queryMethod: GqlMethod.get)
abstract class ProductApi {
  factory ProductApi(Dio dio, {String? baseUrl}) = _ProductApi;

  @Query('products')                                 // GET
  Future<List<Product>> products({int? first});

  @Query('search', method: GqlMethod.post)           // long input, POST
  Future<List<Product>> search(String text);

  @Mutation('addProduct')                            // POST
  Future<Product> addProduct(ProductInput input);
}
```

A GET request in the URL cannot carry a `GqlUpload`; that fails the
build. GET requests carry the preflight
headers, like uploads do (see [File uploads](#file-uploads)). Long documents can exceed
URL limits, so prefer GET for small, cacheable queries.

`GqlMethod.query` sends the HTTP `QUERY` method (an IETF draft): safe and
cacheable like GET, with the request in the body like POST, so long
documents, any content type and file uploads all work. Use it once your
server and every proxy in between accept it.

Every standard method is available, for queries and mutations alike;
dio_graphql does not judge what your server expects. POST is the default.

| `GqlMethod` | Request by default |
|---|---|
| `post` (default), `put`, `patch`, `delete`, `query`, `options` | body |
| `get`, `head` | URL |

A `HEAD` response has no body, so it only decodes if an interceptor
resolves it. Mutations pick their method the same way as queries:

```dart
@GraphQLApi(mutationMethod: GqlMethod.put)
abstract class CartApi {
  factory CartApi(Dio dio, {String? baseUrl}) = _CartApi;

  @Mutation('addItem')                               // PUT
  Future<Cart> addItem(String sku);

  @Mutation('removeItem', method: GqlMethod.delete)  // DELETE
  Future<Cart> removeItem(String sku);
}
```

### URL or body: `inUrl`

Some servers want a body with GET, or query parameters with POST. `inUrl`
decides, whatever the method: `true` puts the document, operation name and
variables in the URL, `false` sends a body. Unset, the method decides as in
the table. File uploads need a body, so an upload in the URL fails the
build.

```dart
@GraphQLApi(queryMethod: GqlMethod.get, inUrl: false)   // GET with a body
abstract class LegacyApi {
  factory LegacyApi(Dio dio, {String? baseUrl}) = _LegacyApi;

  @Query('products')                                     // GET, body
  Future<List<Product>> products();

  @Query('ping', inUrl: true)                            // GET, URL
  Future<bool> ping();
}
```

**On the web**, browsers decide what goes out, not Dio:

- A `GET` or `HEAD` request never carries a body: `XMLHttpRequest`, which
  Dio uses on the web, drops it, so `inUrl: false` with GET reaches the
  server empty. Use POST (or another method) for a body on the web.
- Methods other than `GET`, `HEAD` and `POST` (`PUT`, `PATCH`, `DELETE`,
  `QUERY`, `OPTIONS`) need a CORS preflight, so a server on another origin
  must list them in `Access-Control-Allow-Methods`.
- Most GraphQL servers (Apollo, graphql-yoga) only accept GET and POST;
  route other methods to them yourself, as the demo server does.

### Defaults in `build.yaml`

To change the defaults for every API in a package, set `query_method`,
`mutation_method` and `in_url` in `build.yaml`. `@GraphQLApi(queryMethod:)`
/ `(mutationMethod:)` / `(inUrl:)` and an operation's own `method` and
`inUrl` still win:

```yaml
targets:
  $default:
    builders:
      dio_graphql_generator:
        options:
          query_method: get       # any GqlMethod name; default post
          mutation_method: put    # any GqlMethod name; default post
          in_url: false           # unset: GET and HEAD use the URL
```

## Interceptors for GraphQL: `GqlInterceptor`

`GqlInterceptor` is an abstract Dio interceptor for dio_graphql requests.
Extend it and override what you need; requests that are not GraphQL pass
through it untouched.

- `onOperation(options, operation)` runs before each request. `operation`
  is a `GqlOperation`: its `type`, `name`, `hasUploads`, the `keys` it uses,
  and how many times it was `retries`-ed.
- `onResult(result)` runs on each result, a response or a Dio error. A
  `GqlResult` has the `response` or `error`, `statusCode`, and the body's
  `data`, `errors` and `extensions`, read with the operation's `GqlKeys`.
  Return `null` to pass it on, or a `Response` to answer with instead.
  Throw a `DioException` to fail the request.
- `retry(dio, options)` sends the request again, uploads included, and
  counts it in `operation.retries`.

### Auth refresh on `UNAUTHENTICATED`

GraphQL servers usually report expired tokens as an error with HTTP 200, so
a Dio interceptor watching `onError` for 401 never fires. `onResult` sees
both:

```dart
class AuthInterceptor extends GqlInterceptor {
  AuthInterceptor(this.dio, this.tokens);

  final Dio dio;
  final TokenStore tokens; // yours
  Future<void>? _refreshing;

  @override
  void onOperation(RequestOptions options, GqlOperation operation) {
    if (options.extra['noAuth'] == true) return;
    options.headers['Authorization'] = 'Bearer ${tokens.access}';
  }

  @override
  Future<Response<dynamic>?> onResult(GqlResult result) async {
    final expired = result.statusCode == 401 ||
        result.hasErrorCode(const ['UNAUTHENTICATED']);
    if (!expired || result.operation.retries > 0) return null; // retry once
    // One refresh for all the requests that find the token expired.
    await (_refreshing ??=
        tokens.refresh().whenComplete(() => _refreshing = null));
    return retry(dio, result.options);
  }
}

dio.interceptors.add(AuthInterceptor(dio, tokens));
```

- Refresh through another `Dio`, so the refresh call does not loop back.
- Skip auth for some operations with `@Extra({'noAuth': true})` on a method,
  or on the API class for all of them.
- If the retry fails too, its error goes on: the API method throws
  `GraphQLException` or `DioException` as usual.

### GraphQL errors in `onError`

To have existing error interceptors see GraphQL errors, fail those
responses:

```dart
class GraphQLErrorsAsDioErrors extends GqlInterceptor {
  @override
  Response<dynamic>? onResult(GqlResult result) {
    if (result.error == null && result.errors.isNotEmpty) {
      throw DioException(
        requestOptions: result.options,
        response: result.response,
      );
    }
    return null;
  }
}
```

Interceptors added after it see the error in `onError`. Either way, the API
method still reports the errors as usual: it throws `GraphQLException`
(with the `DioException` in `dioException`), or returns them in a
`GqlResponse`.

## Results instead of exceptions: call adapters

A `CallAdapter<R, T>` wraps each call of a method. `R` is what the method
would return without it, `T` what it returns:

```dart
sealed class Result<T> {}
class Ok<T> extends Result<T> { Ok(this.value); final T value; }
class Failure<T> extends Result<T> { Failure(this.error); final Object error; }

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

@GraphQLApi(callAdapter: ResultAdapter) // every Future<Result<...>> method
abstract class Api {
  factory Api(Dio dio, {String? baseUrl}) = _Api;

  @Query('user')
  Future<Result<User>> user(@Arg(type: 'ID') String id);

  @Query('me')
  Future<User> me(); // not a Result: generated as usual
}
```

- The generator finds the type arguments by matching the return type with
  the adapted type (`Future<Result<User>>` gives `T = User`) and builds the
  query from `User`. Adapters can have several type parameters, such as
  `Future<Either<L, R>>`.
- `@UseCallAdapter(OtherAdapter)` on a method wins over the API's.
- Adapters also wrap `Future<GqlResponse<T>>`, `Future<void>` and, for
  subscriptions, `Stream<T>`.
- The adapter is created for each call, so it needs an unnamed constructor
  without required parameters. Mismatches are build errors.

Other uses: map errors to your own types, time or log calls, or add a
timeout around `call()`.

## Logging parse errors

When the server's data does not fit your model, `fromJson` throws, often a
`TypeError` far from the query that caused it. A `ParseErrorLogger` sees
each one with its context, then the error is rethrown as before:

```dart
abstract class Api {
  factory Api(Dio dio, {String? baseUrl, ParseErrorLogger? errorLogger}) =
      _Api;
}

class LogParseErrors implements ParseErrorLogger {
  @override
  void logError(Object error, StackTrace stackTrace, GqlParseContext context) {
    log(
      'Could not parse ${context.operationType} ${context.operationName}, '
      'field ${context.field}: $error\n${context.json}',
      stackTrace: stackTrace,
    );
  }
}

final api = Api(dio, errorLogger: LogParseErrors());
```

`GqlParseContext` has the `operationName`, the `operationType`, the root
`field`, the `json` that failed, and the `response` and `options` (`null`
for subscription events). GraphQL errors and network errors are not parse
errors, so they are not logged here: use a `GqlInterceptor` for those.

## Parsing large results on an isolate

Parsing a big page on the main isolate can drop frames. Give the API a
`GqlParseRunner` and mark the operations that return a lot:

```dart
abstract class Api {
  factory Api(Dio dio, {GqlParseRunner? parseRunner}) = _Api;

  @Query('users', parseOnRunner: true)
  Future<Connection<User>> users({int? first, String? after});

  @Query('me') // small: stays in place
  Future<User> me();
}
```

A runner is any `Future<R> Function<R>(FutureOr<R> Function() parse)`:

```dart
Api(dio, parseRunner: Isolate.run);                                  // Dart
Api(dio, parseRunner: <R>(parse) => compute((_) => parse(), null)); // Flutter
Api(dio, parseRunner: <R>(parse) async =>                           // web too
    kIsWeb ? await parse() : await Isolate.run(parse));
```

`@GraphQLApi(parseOnRunner: true)` turns it on for every operation, and
`parseOnRunner: false` on an operation opts out. Subscriptions parse each
event on the runner. The data is copied to the isolate and back, so it is
worth it for large results only. `errorLogger` still sees parse errors.

## Models without `fromJson`

Annotate a function, with any name, to parse or send a type:

```dart
@Deserializer(GeoPoint)
GeoPoint readGeoPoint(Map<String, dynamic> json) =>
    GeoPoint((json['lat'] as num).toDouble(), (json['lng'] as num).toDouble());

@Serializer(GeoPoint)
Map<String, dynamic> writeGeoPoint(GeoPoint p) => {'lat': p.lat, 'lng': p.lng};

abstract final class GeoParsers {
  @ListDeserializer(GeoPoint) // static methods work too
  static List<GeoPoint> readRoute(List<Map<String, dynamic>> json) =>
      [for (final j in json) readGeoPoint(j)];
}
```

The generator finds them in the API's library and the libraries it imports,
and uses them in place of `fromJson` / `toJson`: lists map the single
function unless there is a list one. The selection set still comes from the
class's fields. It also works for types that do have `fromJson`, to parse
them differently.

## Retry

Any Dio retry interceptor works. Requests with file uploads can be resent
because `GqlUpload` files are cloned for each send. To retry on a GraphQL
error code, reject those responses as above and use the retry interceptor's
condition on `e.response`.

## Logging by operation

Every request carries the operation in `RequestOptions.extra`:

```dart
dio.interceptors.add(InterceptorsWrapper(
  onRequest: (o, h) {
    final name = o.extra[GqlExtra.operationName];
    final type = o.extra[GqlExtra.operationType];
    if (name != null) log('→ $type $name ${o.data is Map ? (o.data as Map)['variables'] : '(multipart)'}');
    h.next(o);
  },
));
```

Every `extra` key is a plain string (`'gql.operationName'`,
`'gql.operationType'`, `'gql.hasUploads'`, `'gql.retries'`), and
`'gql.keyNames'` holds the request's key names as a `Map<String, String>`
(`GqlKeys.toMap()`). Debug tools and other packages can read a request,
custom keys included, without depending on dio_graphql.

The generated documents are also available as constants on the generated
class (`_Api.getUserDocument`), handy for debugging.

## File uploads

```dart
@Mutation('uploadAvatar')
Future<User> uploadAvatar(
  @Arg(type: 'ID') String userId,
  GqlUpload file, {
  @SendProgress() ProgressCallback? onProgress,
});

await api.uploadAvatar('u1', await GqlUpload.fromPath(path));
```

Uploads also work as fields of freezed / json_serializable input classes,
including lists. The scalar defaults to `Upload`; change it with the
`upload_scalar` builder option.

Uploads and GET requests carry `Apollo-Require-Preflight: true`, which
Apollo Server's CSRF protection needs. Send your server's header instead,
or none:

```dart
@GraphQLApi(preflightHeaders: {'X-CSRF-Protection': '1'})
@GraphQLApi(uploadPreflightHeader: false)
```

A header you pass to the call yourself is never overwritten.

## Unions and interfaces

Model them as a freezed union. The generator adds `__typename` and one inline
fragment per constructor:

```dart
@Freezed(unionKey: '__typename')
sealed class SearchResult with _$SearchResult {
  @FreezedUnionValue('User')
  const factory SearchResult.user({required String id, required String name}) = UserResult;
  @FreezedUnionValue('Article')
  const factory SearchResult.article({required String id, required String title}) = ArticleResult;
  factory SearchResult.fromJson(Map<String, dynamic> json) => _$SearchResultFromJson(json);
}
```

Without `unionKey`, freezed reads `runtimeType`; the generator then selects
`runtimeType: __typename`, and constructor names (with `unionValueCase`) must
match the GraphQL type names.

## Pagination

Paging is two things: the arguments you send and the shape you get back.
dio_graphql has no built-in page types: the generator builds the query from
whatever model you return, so any shape works, with your field names.
`Pager<T, K>` then loads pages one after another: its function gets the key
of the page to load (`null` for the first) and returns the page's items and
the next key, or `null` on the last page.

Make page models generic (`genericArgumentFactories: true`) to reuse them for
every item type; the generator passes the item converter to `fromJson`.

### Relay connections

```dart
@freezed
abstract class PageInfo with _$PageInfo {
  const factory PageInfo({required bool hasNextPage, String? endCursor}) = _PageInfo;
  factory PageInfo.fromJson(Map<String, dynamic> json) => _$PageInfoFromJson(json);
}

@Freezed(genericArgumentFactories: true)
abstract class Edge<T> with _$Edge<T> {
  const factory Edge({required String cursor, required T node}) = _Edge<T>;
  factory Edge.fromJson(Map<String, dynamic> json, T Function(Object? json) fromJsonT) =>
      _$EdgeFromJson(json, fromJsonT);
}

@Freezed(genericArgumentFactories: true)
abstract class Connection<T> with _$Connection<T> {
  const Connection._();
  const factory Connection({required List<Edge<T>> edges, required PageInfo pageInfo}) =
      _Connection<T>;
  factory Connection.fromJson(Map<String, dynamic> json, T Function(Object? json) fromJsonT) =>
      _$ConnectionFromJson(json, fromJsonT);

  List<T> get nodes => [for (final e in edges) e.node];
  String? get nextCursor => pageInfo.hasNextPage ? pageInfo.endCursor : null;
}

@Query('articles')
Future<Connection<Article>> articles({int? first, String? after});
// articles(first: $first, after: $after) {
//   edges { cursor node { ... } } pageInfo { hasNextPage endCursor }
// }

final pager = Pager<Article, String>((after) async {
  final page = await api.articles(first: 20, after: after);
  return (page.nodes, page.nextCursor);
});
await pager.loadNext();       // first page
pager.items;                  // everything loaded so far
await for (final a in pager.all()) { ... } // walk every page
```

Other names (`items` instead of `edges`, a cursor on the item) are just other
field names in your models. The same `Connection<T>` also works as a field
inside another model.

### Offset pages

```dart
@Freezed(genericArgumentFactories: true)
abstract class OffsetPage<T> with _$OffsetPage<T> {
  const factory OffsetPage({required int totalCount, required List<T> results}) = _OffsetPage<T>;
  factory OffsetPage.fromJson(Map<String, dynamic> json, T Function(Object? json) fromJsonT) =>
      _$OffsetPageFromJson(json, fromJsonT);
}

@Query('usersPage')
Future<OffsetPage<User>> usersPage({int? limit, int? offset});
// usersPage(limit: $limit, offset: $offset) { totalCount results { ... } }

final pager = Pager<User, int>((offset) async {
  final page = await api.usersPage(limit: 20, offset: offset ?? 0);
  final end = (offset ?? 0) + page.results.length;
  return (page.results, end < page.totalCount ? end : null);
});
```

## Arguments on nested fields

```dart
@freezed
abstract class User with _$User {
  const factory User({
    required String id,
    @GqlArgs({'size': 64}) @GqlAlias('avatar') String? smallAvatar, // smallAvatar: avatar(size: 64)
    @GqlInclude('withPosts') List<Post>? posts,                     // posts @include(if: $withPosts)
  }) = _User;
  ...
}

@Query('user')
Future<User> user(
  @Arg(type: 'ID') String id, {
  bool withPosts = false,
  @Arg(path: 'posts', name: 'first') int? postLimit, // posts(first: $postLimit)
});
```

## Converting parameters

Parameters are converted the way json_serializable converts fields:
`DateTime` to an ISO 8601 string, `Duration` to microseconds, enums by
`@JsonValue`, classes by `toJson()`. For another format, put a
`JsonConverter` on the parameter, as you would on a model field. The
variable's GraphQL type then follows the converter's JSON type:

```dart
class EpochConverter implements JsonConverter<DateTime, int> {
  const EpochConverter();
  @override
  DateTime fromJson(int json) => DateTime.fromMillisecondsSinceEpoch(json);
  @override
  int toJson(DateTime value) => value.millisecondsSinceEpoch;
}

@Query('posts')
Future<List<Post>> posts(@EpochConverter() DateTime since); // $since: Int!
```

## Subscriptions

```dart
final api = Api(
  dio,
  subscriptionTransport: WebSocketTransport(
    Uri.parse('wss://api.example.com/graphql'),
    connectionParams: () async => {'Authorization': 'Bearer ${await tokens.access}'},
  ),
);

final sub = api.commentAdded('article-1').listen(print);
// ...
await sub.cancel(); // stops it on the server
```

Use `protocol: GqlWsProtocol.subscriptionsTransportWs` for servers that still
speak the legacy protocol. Implement `SubscriptionTransport` yourself for
other transports (SSE, a custom socket).
