# Roadmap

## v0.1: MVP

### API definition

- [x] `@GraphQLApi(baseUrl:)` on an abstract class, `factory X(Dio dio, {String? baseUrl}) = _X`
- [x] `@Query('rootField')`, `@Mutation('rootField')`
- [x] Operation name from method name (`getUser` → `GetUser`), overridable
- [x] `@Arg(name:, type:)` for root-field arguments
- [x] `@Header` / `@StaticHeaders` (renamed from `@Headers` to avoid clashing with Dio's `Headers`), `@Extra`, `@CancelRequest`, `@SendProgress`, `@ReceiveProgress`

### Query generation from models

- [x] `SelectionBuilder`: walk return type recursively (freezed factory params, json_serializable fields)
- [x] Respect `@JsonKey(name:)`, `includeFromJson: false`, `FieldRename`
- [x] Scalars/enums → leaves, classes → nested `{}`, unwrap `List<T>` and nullables
- [x] Return types: `Future<T>`, `Future<List<T>>`, `Future<GqlResponse<T>>`
- [x] Dart → GraphQL variable types, overridable via `type:`
- [x] Input objects via `toJson()`
- [x] Print documents with a built-in printer (no `package:gql` dependency)
- [x] Expose generated query as `static const` in `.g.dart`

### Runtime

- [x] POST `{query, variables, operationName}` through the user's Dio
- [x] Unwrap `data.<rootField>` → `fromJson`
- [x] `GraphQLException` with `List<GraphQLError>` (message, locations, path, extensions)
- [x] `Future<T>` throws; `GqlResponse<T>` keeps partial data
- [x] Operation metadata in `RequestOptions.extra` (`gql.operationName`, `gql.operationType`, `gql.hasUploads`)

### Escape hatch

- [x] `@Query.document('...')` / `@Query.file('lib/x.graphql')`, checked by a built-in parser (syntax, operation type, variables, root field)

### File uploads (GraphQL multipart request spec)

- [x] `GqlUpload` (`fromBytes`, `fromStream`, `fromPath`, `fromMultipartFile`), resendable via `FormData.clone()`, MIME type from file name
- [x] `GqlUpload` → `Upload` scalar (configurable), lists → `[Upload!]`
- [x] Uploads in json_serializable / freezed input classes without a converter (`GqlUpload` has `fromJson` / `toJson`)
- [x] Runtime extraction → `operations` / `map` / file parts; plain JSON when no files; dedupe same file
- [x] Automatic `Apollo-Require-Preflight` header (configurable)
- [x] Progress and cancellation

### Build-time errors

- [x] Recursive types without depth limit, unsupported types, missing `fromJson` / `toJson`

## v0.2: Full GraphQL coverage

### Field-level control

- [x] `@GqlArgs({...})` with `GqlEnum` / `GqlVar` values, `@Arg(path:, name:)` for nested arguments
- [x] `@GqlAlias('field')`: selects `jsonKey: field`
- [x] `@GqlIgnore()`
- [x] `@GqlRecursion(maxDepth:)` + global `recursion_depth` option (replaces the planned `@GqlSkip(depth:)` / `maxDepth`)
- [x] `@GqlInclude('var')` / `@GqlSkipIf('var')` → `@include` / `@skip` bound to method parameters

### Polymorphism and fragments

- [x] Freezed unions → `__typename` + inline fragments; works with any `unionKey` (aliased) and `unionValueCase` / `@FreezedUnionValue`
- [x] Interfaces: modelled as freezed unions over the implementing types
- [x] `@GqlFragment` → named reusable fragments

### Subscriptions

- [x] `@Subscription('rootField')` → `Stream<T>` / `Stream<GqlResponse<T>>`
- [x] `graphql-transport-ws` + legacy `subscriptions-transport-ws`
- [x] `connectionParams` auth hook (re-evaluated on reconnect)
- [x] Reconnect with backoff, ping/pong, auto-resubscribe, `maxRetries`, close-code aware
- [x] Pluggable `SubscriptionTransport`; build error for uploads, headers and cancel tokens in subscriptions

### Scalars and pagination

- [x] Custom scalar mapping in `build.yaml` (`scalars: {DateTime: DateTime}`); JSON converters keep working for fields
- [x] ~~`Connection<T>` / `Edge<T>` / `PageInfo`~~ removed in 1.0.0: page types are your own models
- [x] `Pager<T, K>` for any page shape: Relay, offset, custom cursors, page numbers
- [x] Generic page models (`Page<T>` with `genericArgumentFactories`)

### Dio integration

- [x] ~~`GqlErrorInterceptor`~~ removed in 1.0.0: the library adds nothing to Dio; the cookbook shows the few lines to handle GraphQL errors in your own interceptors

### Docs and tests

- [x] Cookbook: auth refresh on `extensions.code`, retry, logging, uploads, unions, pagination ([docs/cookbook.md](docs/cookbook.md))
- [x] Generator golden tests, migration guide from retrofit ([docs/migrating-from-retrofit.md](docs/migrating-from-retrofit.md))

## v1.1+: Your server's conventions

- [x] `GqlKeys`: request, response and multipart names (`query`, `variables`, `data`, `errors`, `operations`, `map`, file parts such as `$0`), and the error code key
- [x] GET for queries: `@GraphQLApi(queryMethod:)` / `@Query(method:)`
- [x] `@GraphQLApi(preflightHeaders:)` for servers with other CSRF headers
- [x] `JsonConverter` on method parameters

## Next: from retrofit

- [x] **Call adapters**: wrap a method's result in your own type, such as `Future<Result<User>>` or `Future<Either<Failure, User>>`, through an adapter class (like retrofit's `@UseCallAdapter`), per API or per method
- [x] **Parse error logger**: an optional `ParseErrorLogger` passed to the API factory (like retrofit's `errorLogger:`), called with the error, stack trace and a `GqlParseContext` (operation, field, the JSON that failed, response) when `fromJson` throws, before the error is rethrown
- [x] **Parsing on isolates**: an option to run `fromJson` off the main isolate for large responses (like retrofit's `Parser.FlutterCompute`), per API or per method, without making the runtime depend on Flutter
  - Opt-in: without the option, parsing stays as it is now, on the calling isolate. An isolate copies the data there and back, which costs more than it saves for small responses
  - Zero setup when turned on: freezed and json_serializable models (anything with `fromJson` / `toJson`, generic ones included) work as they are. The generator wraps the call it already makes in a closure, `Isolate.run(() => User.fromJson(json))`; unlike Flutter's `compute`, `Isolate.run` takes closures, so no named functions are needed
  - The closure is built in a generated static helper with only `json` in scope, so it never captures the API instance (its `Dio` cannot be sent to another isolate)
  - Any runner: one function type, `typedef GqlParseRunner = Future<R> Function<R>(FutureOr<R> Function() parse)`, passed to the API factory (not the annotation, so it can hold state)
    - `<R>`: generic per call, so one runner handles every result type (`User`, `List<User>`, `Page<User>`)
    - `parse`: a closure the generator builds around a static helper, such as `() => _parseUsers(json)`; the runner never sees JSON or model types
    - GraphQL errors are still checked in place, before parsing; only `fromJson` goes to the runner
    - `Isolate.run` fits as it is (its extra `debugName` is optional); everything else is a one-line adapter
    - Considered and left out: also passing the `GqlOperation`, so one runner could decide or log by operation. `Isolate.run` would then no longer fit, and the per-operation flag below covers choosing by operation
  - Nothing is hard-wired:
    ```dart
    UserApi(dio, parseRunner: Isolate.run);                                  // as it is
    UserApi(dio, parseRunner: <R>(parse) => compute((_) => parse(), null)); // Flutter
    UserApi(dio, parseRunner: <R>(parse) => workerManager.execute(parse));  // a pool
    UserApi(dio, parseRunner: <R>(parse) async =>                           // your rule
        kIsWeb ? await parse() : await Isolate.run(parse));
    ```
  - Which operations use it, like `contentType`: a default on `@GraphQLApi(parseOnRunner: true)`, overridden per operation on `@Query`, `@Mutation` and `@Subscription` (each event), in all three forms (`('field')`, `.document`, `.file`). The operation wins, so small calls stay in place while big ones go to the runner:
    ```dart
    @Query('users', parseOnRunner: true)
    Future<List<User>> users({int? first});

    @Query('me', parseOnRunner: false)
    Future<User> me();
    ```
  - The flag says an operation may go to the runner; the factory's `parseRunner` says how. No runner passed: parsing stays in place, without an error
- [x] **Your own parse functions, by annotation**: unlike retrofit, whose `FlutterCompute` requires fixed names (`deserializeUser`, `serializeUserList`), any top-level or static function can be used, under any name, by annotating it:
  ```dart
  @Deserializer(User)
  User readUser(Map<String, dynamic> json) => User.fromJson(json);

  @ListDeserializer(User)
  List<User> readUsers(List<Map<String, dynamic>> json) => json.map(User.fromJson).toList();

  @Serializer(User)
  Map<String, dynamic> writeUser(User user) => user.toJson();

  @ListSerializer(User)
  List<Map<String, dynamic>> writeUsers(List<User> users) => [for (final u in users) u.toJson()];
  ```
  - The generator finds them by annotation and uses them for that type's results (deserializers) and variables (serializers), on the isolate or in place
  - Optional, only an override: without them, it uses `fromJson` / `toJson` (and maps the single-item function over a list). Use them for models without `fromJson` (`fromMap`, dart_mappable, hand-written), for different parsing off the main isolate, or for a faster list function
  - Build errors for two functions annotated for the same type, and for a signature that does not match the type

## Deferred

Schema validation, APQ, batching, dedup, caching, presigned uploads, mock adapter, DevTools.
