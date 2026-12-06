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
- [x] ~~`Connection<T>` / `Edge<T>` / `PageInfo`~~ removed in 0.0.3: page types are your own models
- [x] `Pager<T, K>` for any page shape: Relay, offset, custom cursors, page numbers
- [x] Generic page models (`Page<T>` with `genericArgumentFactories`)

### Dio integration

- [x] `GqlErrorInterceptor` so GraphQL errors flow through interceptors' `onError` (replaces the planned `ErrorMode.dioException`: an interceptor the user adds, so the library still never configures Dio)

### Docs and tests

- [x] Cookbook: auth refresh on `extensions.code`, retry, logging, uploads, unions, pagination ([docs/cookbook.md](docs/cookbook.md))
- [x] Generator golden tests, migration guide from retrofit ([docs/migrating-from-retrofit.md](docs/migrating-from-retrofit.md))

## Deferred (post v0.2)

Schema validation, APQ, GET queries, batching, dedup, caching, presigned uploads, mock adapter, DevTools.
