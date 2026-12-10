# dio_graphql

Typed GraphQL APIs for [Dio](https://pub.dev/packages/dio), in the style of
retrofit.

You write your models and an annotated API class.
[dio_graphql_generator](https://pub.dev/packages/dio_graphql_generator)
writes the GraphQL documents and the Dio calls. You never write a query:
the model you return is the selection set.

- Works with your own `Dio`: your interceptors, timeouts and adapters all apply.
- Uses your json_serializable or freezed models as they are.
- Covers queries, mutations, subscriptions, file uploads, unions, fragments
  and pagination.
- Adapts to your server: key names, content type, HTTP method, CSRF headers.

## Quick start

### 1. Install

```yaml
dependencies:
  dio: ^5.11.1
  dio_graphql: ^1.6.3
  freezed_annotation: ^3.1.0
  json_annotation: ^4.12.0

dev_dependencies:
  build_runner: ^2.17.1
  dio_graphql_generator: ^1.6.3
  freezed: ^4.0.3
  json_serializable: ^6.15.2
```

Plain json_serializable models work too; then leave out the freezed packages.

### 2. Write a model and an API

```dart
import 'package:dio/dio.dart';
import 'package:dio_graphql/dio_graphql.dart';
import 'package:freezed_annotation/freezed_annotation.dart';

part 'user_api.freezed.dart';
part 'user_api.g.dart';

@freezed
abstract class User with _$User {
  const factory User({
    required String id,
    required String name,
    @JsonKey(name: 'avatar_url') String? avatarUrl,
  }) = _User;

  factory User.fromJson(Map<String, dynamic> json) => _$UserFromJson(json);
}

@GraphQLApi(baseUrl: 'https://api.example.com/graphql')
abstract class UserApi {
  factory UserApi(Dio dio, {String? baseUrl}) = _UserApi;

  @Query('user')
  Future<User> getUser(@Arg(type: 'ID') String id);

  @Query('users')
  Future<List<User>> users({int? first});

  @Mutation('renameUser')
  Future<User> renameUser(@Arg(type: 'ID') String id, String name);
}
```

### 3. Generate

```bash
dart run build_runner build
```

`getUser` now sends this query, built from `User`:

```graphql
query GetUser($id: ID!) {
  user(id: $id) {
    id
    name
    avatar_url
  }
}
```

### 4. Call it

```dart
final api = UserApi(Dio());

try {
  final user = await api.getUser('42');
  print(user.name);
} on GraphQLException catch (e) {
  print(e.errors.map((err) => err.code ?? err.message));
}
```

## Results and errors

The return type decides what you get back:

| Return type | On GraphQL errors |
|---|---|
| `Future<User>` | throws `GraphQLException` |
| `Future<User?>` | throws `GraphQLException`; `null` when the field is `null` |
| `Future<GqlResponse<User>>` | does not throw: keeps `data`, `errors` and `extensions` |
| `Future<void>` | throws `GraphQLException`, ignores the data |

To log results that fail to parse into your models, such as a `fromJson`
meeting a missing field, add a `ParseErrorLogger` to the factory:

```dart
abstract class UserApi {
  factory UserApi(Dio dio, {String? baseUrl, ParseErrorLogger? errorLogger}) =
      _UserApi;
}

class ReportParseErrors implements ParseErrorLogger {
  @override
  void logError(Object error, StackTrace stackTrace, GqlParseContext context) =>
      crashReporter.record(error, stackTrace,
          reason: '${context.operationName}.${context.field}: ${context.json}');
}

final api = UserApi(dio, errorLogger: ReportParseErrors());
```

The error is still thrown; the logger only hears about it. Network and HTTP
failures stay `DioException`. When a server answers with a
GraphQL error body and HTTP 400, you still get a `GraphQLException`, with
the `DioException` attached.

Each `GraphQLError` has `message`, `locations`, `path`, `extensions` and
`code` (from `extensions.code`, such as `UNAUTHENTICATED`).

## Variables and arguments

Method parameters become variables, with inferred GraphQL types:

| Dart | GraphQL |
|---|---|
| `String`, `int?`, `double`, `bool` | `String!`, `Int`, `Float!`, `Boolean!` |
| `List<Role>` | `[Role!]!` |
| an enum or an input class | its name, such as `Role!` or `UserInput!` |
| `GqlUpload` | `Upload!` |

```dart
@Query('posts')
Future<List<Post>> posts(
  @Arg(type: 'ID') String authorId, {    // ID!: the ! comes from the Dart type
  @Arg(name: 'first') int? limit,         // posts(first: $first)
  @Arg(path: 'comments', name: 'first') int? commentLimit, // comments(first: $commentLimit)
  @EpochConverter() DateTime? since,      // a JsonConverter converts the value
  @Arg(ignore: true) bool? fromCache,     // not part of the query at all
  @Arg(required: false) required String sort, // $sort: String: required in Dart, optional in the query
});
```

Optional parameters left `null` are not sent. `@Arg(ignore: true)` keeps a
parameter out of the operation, for parameters only your code uses.
`@Arg(required: true | false)` sets the variable's `!` when the Dart
signature and the schema disagree, such as an interface that requires a
parameter the server takes as optional; without it, the Dart type decides.
Map custom scalars with the generator's `scalars` option.

## Shaping the query

The selection set comes from the model. `@JsonKey(name:)`,
`includeFromJson: false` and `FieldRename` are respected, and nested classes
and lists become nested selections. Annotations on fields change the rest:

```dart
@freezed
abstract class User with _$User {
  const factory User({
    required String id,
    @GqlArgs({'size': 64}) @GqlAlias('avatar') String? smallAvatar, // smallAvatar: avatar(size: 64)
    @GqlInclude('withPosts') List<Post>? posts,                     // posts @include(if: $withPosts)
    @GqlIgnore() String? localNote,                                 // not selected
    @GqlRecursion(maxDepth: 2) User? manager,                       // recursive, two levels deep
  }) = _User;
  ...
}
```

- **Unions and interfaces:** a freezed union becomes `__typename` and one
  inline fragment per case.
- **Named fragments:** `@GqlFragment(on: 'User')` on a model selects it as a
  reusable `...UserFields` fragment.
- **Several root fields:** `@Query.roots()` (or `@Mutation.roots()`) selects
  one root field per field of the return model and parses all of `data`
  into it, so one request fetches them all. See
  [Several root fields](#several-root-fields).
- **Hand-written documents:** `@Query.document('query { ... }')` or
  `@Query.file('lib/graphql/search.graphql')`, checked at build time. The
  return type still parses the response.

## Several root fields

GraphQL can fetch several root fields in one operation. Make a model whose
fields are the root fields, and use `@Query.roots()`:

```dart
@freezed
abstract class HomeAndFlat with _$HomeAndFlat {
  const factory HomeAndFlat({required Home home, Flat? flat}) = _HomeAndFlat;
  factory HomeAndFlat.fromJson(Map<String, dynamic> json) =>
      _$HomeAndFlatFromJson(json);
}

@Query.roots()
Future<HomeAndFlat> homeAndFlat(String q);
```

```graphql
query HomeAndFlat($q: String!) {
  home(q: $q) { ... }
  flat(q: $q) { ... }
}
```

- A parameter without `@Arg(path:)` goes to every root field, as `q` does
  here. `@Arg(path: 'home')` sends it to `home` only; longer paths reach
  nested fields.
- `@GqlAlias`, `@GqlArgs`, `@GqlInclude` and `@GqlSkipIf` on the model's
  fields work on the root fields, so the same field can be selected twice:
  `@GqlAlias('user') @GqlArgs({'id': '1'}) User first`.
- The return type must be a model class: not a list, scalar,
  `@GqlFragment` or union. `GqlResponse<HomeAndFlat>` keeps partial data
  and errors, as usual.
- `@Mutation.roots()` runs the root fields one after another, as the spec
  says for mutations. Subscriptions allow one root field only.

## File uploads

```dart
@Mutation('uploadAvatar')
Future<User> uploadAvatar(
  @Arg(type: 'ID') String userId,
  GqlUpload file, {
  @SendProgress() ProgressCallback? onProgress,
});

await api.uploadAvatar('42', await GqlUpload.fromPath('avatar.png'));
```

Create uploads with `GqlUpload.fromBytes`, `fromStream`, `fromPath` or
`fromMultipartFile`, and pass them as a parameter, in a list or inside an
input class. Requests with files follow the
[GraphQL multipart request spec](https://github.com/jaydenseric/graphql-multipart-request-spec)
and carry Apollo's CSRF header (`Apollo-Require-Preflight`), or your
server's.

## Call adapters

Return your own type, such as `Result<User>` instead of throwing, with a
`CallAdapter`. It gets the call and returns what the method returns:

```dart
class ResultAdapter<T> extends CallAdapter<Future<T>, Future<Result<T>>> {
  @override
  Future<Result<T>> adapt(Future<T> Function() call) async {
    try {
      return Ok(await call());
    } on GraphQLException catch (e) {
      return Failure(e);
    }
  }
}

@Query('user')
@UseCallAdapter(ResultAdapter)
Future<Result<User>> user(@Arg(type: 'ID') String id); // query built from User
```

`@GraphQLApi(callAdapter: ResultAdapter)` adapts every method that returns
`Future<Result<...>>` and leaves the others as they are. Subscriptions take
adapters from `Stream<T>`. It is the same API as retrofit's.

## Parsing

Results are parsed with your models' `fromJson`. Two things can change that.

**On another isolate.** Large results can be parsed off the main isolate,
so they do not drop frames. Pass any runner to the factory, such as
`Isolate.run`, and mark the operations worth it:

```dart
abstract class UserApi {
  factory UserApi(Dio dio, {GqlParseRunner? parseRunner}) = _UserApi;

  @Query('users', parseOnRunner: true)
  Future<List<User>> users({int? first});
}

final api = UserApi(dio, parseRunner: Isolate.run);
// Flutter's compute, a pool, or your own rule work too:
// parseRunner: <R>(parse) => compute((_) => parse(), null)
```

`@GraphQLApi(parseOnRunner: true)` sets it for every operation, and an
operation's own value wins. Without a runner, results are parsed in place.
GraphQL errors are checked before the runner is called. Your models need no
changes: the generator puts the `fromJson` call in a static method, so
nothing that cannot be sent to an isolate goes with it.

**Your own functions.** For models without `fromJson` (`fromMap`,
dart_mappable, hand-written), or to parse differently, annotate any
top-level or static function in the API's library or one it imports:

```dart
@Deserializer(User)
User readUser(Map<String, dynamic> json) => UserMapper.fromMap(json);

@ListDeserializer(User) // optional: for List<User> results
List<User> readUsers(List<Map<String, dynamic>> json) => ...;

@Serializer(UserInput) // variables, in place of toJson
Map<String, dynamic> writeUser(UserInput user) => user.toMap();

@ListSerializer(UserInput)
List<Map<String, dynamic>> writeUsers(List<UserInput> users) => ...;
```

Names are up to you. Two functions for one type, or a signature that does
not fit, fail the build.

## Subscriptions

```dart
@GraphQLApi()
abstract class ChatApi {
  factory ChatApi(
    Dio dio, {
    String? baseUrl,
    SubscriptionTransport? subscriptionTransport,
  }) = _ChatApi;

  @Subscription('messageAdded')
  Stream<Message> messageAdded(@Arg(type: 'ID') String roomId);
}

final api = ChatApi(
  dio,
  subscriptionTransport: WebSocketTransport(
    Uri.parse('wss://api.example.com/graphql'),
    connectionParams: () => {'Authorization': 'Bearer $token'},
  ),
);
```

`WebSocketTransport` speaks `graphql-transport-ws` or the legacy
`subscriptions-transport-ws`, and reconnects and resubscribes on its own.

## Pagination

Page types are your own models, so any shape works: Relay connections,
offset pages, custom cursors, and generic models such as `Page<T>`. `Pager`
loads pages one after another:

```dart
final pager = Pager<User, String>((after) async {
  final page = await api.users(first: 20, after: after);
  final info = page.pageInfo;
  return (
    [for (final e in page.edges) e.node],
    info.hasNextPage ? info.endCursor : null,
  );
});

await pager.loadNext();
print(pager.items);
```

## Your server's conventions

Everything defaults to the GraphQL specs, and everything can be changed for
a whole API or for one operation:

```dart
@GraphQLApi(
  keys: GqlKeys(data: 'result', errors: 'problems'), // body key names
  contentType: GqlContentType.multipart,             // request content type
  queryMethod: GqlMethod.get,                        // queries over GET
  preflightHeaders: {'X-CSRF-Protection': '1'},      // CSRF header for uploads and GET
)
```

- **`GqlKeys`** renames `query`, `operationName`, `variables`, `data`,
  `errors` and `extensions`, the multipart `operations` and `map` fields,
  file part names (`filePrefix`, `fileSuffix`) and the error code key.
- **`GqlContentType`**: `json` (the default), `multipart` (the default with
  files, and also usable without them), `text`, or any other string.
- **`GqlMethod.get`** sends queries in the URL, for HTTP caches.
  **`GqlMethod.query`** uses the HTTP `QUERY` method: cacheable like GET,
  with the request in the body like POST. `put`, `patch`, `delete`, `head`
  and `options` are there too, for queries and mutations alike; POST is the
  default. `inUrl` sends the request in the URL or the body whatever the
  method (a body with GET, for example, though browsers drop it on the
  web). Set the defaults for every API with
  the generator's `query_method`, `mutation_method` and `in_url` build
  options.

## Dio integration

dio_graphql adds nothing to your Dio. Each request carries its operation
name and type, whether it has uploads, and its `GqlKeys` in
`RequestOptions.extra` (see `GqlExtra`), so your interceptors can log, retry
or refresh tokens per operation. The key names are also there as a plain
`Map<String, String>` under `'gql.keyNames'`, for debug tools that do not
import dio_graphql.

`GqlInterceptor` is an abstract interceptor that reads those for you:

```dart
class AuthInterceptor extends GqlInterceptor {
  AuthInterceptor(this.dio, this.tokens);
  final Dio dio;
  final TokenStore tokens;

  @override
  void onOperation(RequestOptions options, GqlOperation operation) {
    options.headers['Authorization'] = 'Bearer ${tokens.access}';
  }

  @override
  Future<Response<dynamic>?> onResult(GqlResult result) async {
    if (!result.hasErrorCode(const ['UNAUTHENTICATED']) ||
        result.operation.retries > 0) {
      return null;
    }
    await tokens.refresh();
    return retry(dio, result.options); // sends it again, uploads included
  }
}
```

`GqlResult` has the response or Dio error, and the body's `data`, `errors`
and `extensions` read with the operation's `GqlKeys`. Requests that are not
GraphQL pass through untouched.

Per call there are `@Header`, `@StaticHeaders`, `@Extra`, `@CancelRequest`,
`@SendProgress` and `@ReceiveProgress`. `@StaticHeaders` and `@Extra` also
go on the API class, for every query and mutation. The endpoint is the factory's
`baseUrl`, then `@GraphQLApi(baseUrl:)`, then `dio.options.baseUrl`.

## Learn more

- [Cookbook](https://github.com/gktirkha/dio_gql/blob/master/docs/cookbook.md):
  interceptors and auth refresh, retry, logging, uploads, unions,
  pagination, subscriptions and server conventions.
- [Migrating from retrofit](https://github.com/gktirkha/dio_gql/blob/master/docs/migrating-from-retrofit.md)
- [Example package](https://github.com/gktirkha/dio_gql/tree/master/example),
  tested against a fake server.
- [Roadmap](https://github.com/gktirkha/dio_gql/blob/master/ROADMAP.md)
