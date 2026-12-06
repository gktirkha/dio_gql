# Roadmap

## v0.1: MVP

### API definition
- [ ] `@GraphQLApi(baseUrl:)` on an abstract class, `factory X(Dio dio, {String? baseUrl}) = _X`
- [ ] `@Query('rootField')`, `@Mutation('rootField')`
- [ ] Operation name from method name (`getUser` → `GetUser`), overridable
- [ ] `@Arg(name:, type:)` for root-field arguments
- [ ] `@Header` / `@Headers`, `@Extra`, `@CancelRequest`, `@SendProgress`, `@ReceiveProgress`

### Query generation from models
- [ ] `SelectionBuilder`: walk return type recursively (freezed factory params, json_serializable fields)
- [ ] Respect `@JsonKey(name:)`, `includeFromJson: false`, `FieldRename`
- [ ] Scalars/enums → leaves, classes → nested `{}`, unwrap `List<T>` and nullables
- [ ] Return types: `Future<T>`, `Future<List<T>>`, `Future<GqlResponse<T>>`
- [ ] Dart → GraphQL variable types, overridable via `type:`
- [ ] Input objects via `toJson()`
- [ ] Print documents via `package:gql` AST
- [ ] Expose generated query as `static const` in `.g.dart`

### Runtime
- [ ] POST `{query, variables, operationName}` through the user's Dio
- [ ] Unwrap `data.<rootField>` → `fromJson`
- [ ] `GraphQLException` with `List<GraphQLError>` (message, locations, path, extensions)
- [ ] `Future<T>` throws; `GqlResponse<T>` keeps partial data
- [ ] Operation metadata in `RequestOptions.extra` (`gql.operationName`, `gql.operationType`, `gql.hasUploads`)

### Escape hatch
- [ ] `@Query(document: '...')` / `@Query.file('x.graphql')`

### File uploads (GraphQL multipart request spec)
- [ ] `GqlUpload` (`fromBytes`, `fromStream`, `fromPath` behind conditional import), replayable, MIME detection
- [ ] `GqlUpload` → `Upload` scalar (configurable), lists → `[Upload!]`
- [ ] `@UploadConverter` passthrough for input classes
- [ ] Runtime extraction → `operations` / `map` / file parts; plain JSON when no files; dedupe same file
- [ ] Automatic `Apollo-Require-Preflight` header (configurable)
- [ ] Progress and cancellation

### Build-time errors
- [ ] Recursive types without depth limit, unsupported types, missing `fromJson` / `toJson`

## v0.2: Full GraphQL coverage

### Field-level control
- [ ] `@GqlArgs({...})`, `@Arg(path:, name:)`, `@GqlAlias`, `@GqlIgnore`, `@GqlSkip(depth:)` + global `maxDepth`
- [ ] `@include` / `@skip` directives bound to variables

### Polymorphism and fragments
- [ ] Freezed unions (`unionKey: '__typename'`) → inline fragments, auto `__typename`
- [ ] Interfaces: shared fields + per-type fragments
- [ ] `@GqlFragment` → named reusable fragments

### Subscriptions
- [ ] `@Subscription('rootField')` → `Stream<T>`
- [ ] `graphql-transport-ws` + legacy `subscriptions-transport-ws`
- [ ] `connectionParams` auth hook (re-evaluated on reconnect)
- [ ] Reconnect with backoff, keep-alive, auto-resubscribe
- [ ] Pluggable `SubscriptionTransport`; build error for uploads in subscriptions

### Scalars and pagination
- [ ] Custom scalar mapping in `build.yaml` + converters
- [ ] `Connection<T>` / `Edge<T>` / `PageInfo` + `Pager` helper

### Dio integration
- [ ] `ErrorMode.dioException` so GraphQL errors flow through interceptors' `onError`

### Docs and tests
- [ ] Cookbook: auth refresh on `extensions.code`, retry, logging, uploads, unions, pagination
- [ ] `SelectionBuilder` golden tests, migration guide from retrofit

## Deferred (post v0.2)
Schema validation, APQ, GET queries, batching, dedup, caching, presigned uploads, mock adapter, DevTools.
