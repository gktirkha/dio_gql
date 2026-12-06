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
