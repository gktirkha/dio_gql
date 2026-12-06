# dio_graphql

Retrofit-style typed GraphQL client for [Dio](https://pub.dev/packages/dio).

Write your json_serializable / freezed models, annotate an abstract class,
and `dio_graphql_generator` writes the GraphQL operation **and** the Dio call.
You don't write queries: the model is the selection set.

```dart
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
  Future<User> getUser(@Arg(type: 'ID!') String id);

  @Mutation('uploadAvatar')
  Future<User> uploadAvatar(@Arg(type: 'ID!') String userId, GqlUpload file);
}
```

`getUser` sends:

```graphql
query GetUser($id: ID!) {
  user(id: $id) {
    id
    name
    avatar_url
  }
}
```

## Setup

```yaml
dependencies:
  dio: ^5.11.0
  dio_graphql: ^1.2.1

dev_dependencies:
  build_runner: any
  dio_graphql_generator: ^1.2.1
```

```bash
dart run build_runner build
```

## Features

- **Your Dio instance.** Interceptors, timeouts and adapters all apply.
  Endpoint: factory `baseUrl` → `@GraphQLApi(baseUrl:)` → `dio.options.baseUrl`.
- **Queries from models:** freezed factory parameters or json_serializable
  fields, `@JsonKey(name:)`, `includeFromJson: false`, `FieldRename`, nested
  classes and lists.
- **Unions and interfaces** from freezed unions (`__typename` + inline
  fragments), and **named fragments** with `@GqlFragment`.
- **Field control:** `@GqlArgs`, `@GqlAlias`, `@GqlIgnore`,
  `@GqlRecursion`, `@GqlInclude` / `@GqlSkipIf`, and nested arguments with
  `@Arg(path:)`.
- **Variables from parameters.** GraphQL types are inferred
  (`String` → `String!`, `int?` → `Int`, `List<Role>` → `[Role!]!`, input
  classes → their name); custom scalars via the `scalars` builder option, or
  `@Arg(type: 'ID!')`. A `JsonConverter` on a parameter converts its value.
- **Results:** `Future<T>` throws `GraphQLException`; `Future<GqlResponse<T>>`
  keeps errors and partial data; `Future<void>` only checks for errors.
- **Subscriptions:** `@Subscription` → `Stream<T>` over `WebSocketTransport`
  (`graphql-transport-ws` or legacy), with reconnect and `connectionParams`.
- **Pagination with your own models:** Relay connections, offset pages or
  any other shape, generic ones such as `Connection<T>` included, and
  `Pager<T, K>` to load pages by cursor, offset or page number.
- **File uploads** with `GqlUpload`, as a parameter or inside input classes,
  sent with the GraphQL multipart request spec, with Apollo's CSRF header or
  your server's (`preflightHeaders`).
- **Hand-written documents** when you need them: `@Query.document('...')` or
  `@Query.file('lib/graphql/search.graphql')`.
- **Any server's key names:** `GqlKeys` renames `query`, `variables`,
  `data`, `errors`, the multipart `operations` / `map` fields, file part
  names and the error code key, per API or per operation.
- **Content type:** JSON by default and multipart with files; pick another
  per API or operation with `GqlContentType` (multipart without files,
  `text/plain`, or any string).
- **GET for queries:** `queryMethod: GqlMethod.get` on the API or
  `method: GqlMethod.get` on a query puts it in the URL, for HTTP caching.
- **Your Dio, your interceptors:** nothing is added to Dio.
  `RequestOptions.extra` carries `GqlExtra.operationName`,
  `GqlExtra.operationType` and `GqlExtra.hasUploads`, and
  `GqlRuntime.asJsonMap` / `GqlRawResult.parseErrors` help read GraphQL
  errors in your own interceptors.
- `@Header`, `@StaticHeaders`, `@Extra`, `@CancelRequest`, `@SendProgress`,
  `@ReceiveProgress`.

Guides: [cookbook](https://github.com/gktirkha/dio_gql/blob/master/docs/cookbook.md),
[migrating from retrofit](https://github.com/gktirkha/dio_gql/blob/master/docs/migrating-from-retrofit.md).

See the [example](https://github.com/gktirkha/dio_gql/tree/master/example) and the [ROADMAP](https://github.com/gktirkha/dio_gql/blob/master/ROADMAP.md).
