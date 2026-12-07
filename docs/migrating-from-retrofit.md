# Migrating from retrofit

`dio_graphql` follows retrofit's shape, so most of what you know carries over.

| retrofit | dio_graphql |
|---|---|
| `@RestApi(baseUrl: ...)` | `@GraphQLApi(baseUrl: ...)` |
| `factory Api(Dio dio, {String? baseUrl}) = _Api;` | same (add `SubscriptionTransport? subscriptionTransport` for subscriptions) |
| `@GET('/users/{id}')` | `@Query('user')`, the root field |
| `@POST` / `@PUT` / `@DELETE` | `@Mutation('createUser')` … |
| `@Path`, `@Query`, `@Body` parameters | plain parameters become GraphQL variables; use `@Arg(name:, type:)` to adjust |
| `@Headers({...})` | `@StaticHeaders({...})` (no clash with Dio's `Headers`, so no `hide Headers`) |
| `@Header('X')`, `@Extra`, `@CancelRequest`, `@SendProgress`, `@ReceiveProgress` | same |
| `@MultiPart` + `@Part` | `GqlUpload` parameters or input-class fields |
| `HttpResponse<T>` | `GqlResponse<T>` (data, errors, extensions, response) |
| `DioException` on 4xx/5xx | `GraphQLException` for GraphQL errors; `DioException` for transport errors |
| `CallAdapter`, `@UseCallAdapter`, `@RestApi(callAdapter:)` | same, with `@GraphQLApi(callAdapter:)`; adapters port over by changing the import |
| `ParseErrorLogger` with `errorLogger:` on the factory | same, but `logError(error, stackTrace, context)` gets a `GqlParseContext` (operation, field, the JSON that failed, response) instead of `RequestOptions`, so it also works for subscriptions |
| `Parser.FlutterCompute` with `deserializeUser` / `serializeUserList` | `parseRunner:` on the factory (`Isolate.run`, `compute` or your own) with `parseOnRunner: true` per API or operation; models need no functions. For your own functions, annotate them with `@Deserializer(User)` and friends, under any name |
| — | `Stream<T>` with `@Subscription` |

## What's different

- **No URLs or verbs.** Every operation is a POST to one endpoint.
- **No hand-written queries.** The return type's model is the selection set.
  Keep a model per screen if you need different fields.
- **Errors come with HTTP 200.** Interceptors see them in `onResponse`, not
  `onError`; the [cookbook](cookbook.md#auth-refresh-on-unauthenticated) shows
  token refresh and how to route them to `onError` yourself.
- **ID arguments** need `@Arg(type: 'ID')`, because a Dart `String` maps to
  `String`. The `!` comes from the Dart type: `String id` is `ID!`,
  `String? id` is `ID`.

## Example

```dart
// retrofit
@GET('/users/{id}')
Future<User> getUser(@Path('id') String id);

// dio_graphql
@Query('user')
Future<User> getUser(@Arg(type: 'ID') String id);
```
