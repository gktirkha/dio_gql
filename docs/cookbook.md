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

## Auth refresh on `UNAUTHENTICATED`

GraphQL servers usually report expired tokens as an error with HTTP 200, so a
plain Dio interceptor watching for 401 never fires. Add `GqlErrorInterceptor`
**first**, and GraphQL errors go through `onError` like HTTP errors do:

```dart
dio.interceptors.addAll([
  GqlErrorInterceptor(),
  QueuedInterceptorsWrapper(
    onRequest: (options, handler) {
      options.headers['Authorization'] = 'Bearer ${tokens.access}';
      handler.next(options);
    },
    onError: (e, handler) async {
      final gql = e.error;
      final expired = gql is GraphQLException &&
          gql.errors.any((err) => err.code == 'UNAUTHENTICATED');
      if (!expired) return handler.next(e);
      await tokens.refresh();
      final retry = e.requestOptions
        ..headers['Authorization'] = 'Bearer ${tokens.access}';
      handler.resolve(await dio.fetch(retry));
    },
  ),
]);
```

`GqlErrorInterceptor(shouldReject: (r) => r.data == null)` only rejects when
there is no data at all, keeping partial results flowing.

## Retry

Any Dio retry interceptor works. Requests with file uploads can be resent
because `GqlUpload` files are cloned for each send. To retry on a GraphQL
error code, combine `GqlErrorInterceptor` with the retry interceptor's
condition, for example `e.error is GraphQLException`.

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

The generated documents are also available as constants on the generated
class (`_Api.getUserDocument`), handy for debugging.

## File uploads

```dart
@Mutation('uploadAvatar')
Future<User> uploadAvatar(
  @Arg(type: 'ID!') String userId,
  GqlUpload file, {
  @SendProgress() ProgressCallback? onProgress,
});

await api.uploadAvatar('u1', await GqlUpload.fromPath(path));
```

Uploads also work as fields of freezed / json_serializable input classes,
including lists. The scalar defaults to `Upload`; change it with the
`upload_scalar` builder option.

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

```dart
@Query('articles')
Future<Connection<Article>> articles({int? first, String? after});

final pager = Pager<Article>((after) => api.articles(first: 20, after: after));
await pager.loadNext();       // first page
pager.items;                  // everything loaded so far
await for (final a in pager.all()) { ... } // walk every page
```

`Connection<T>` also works as a model field.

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
  @Arg(type: 'ID!') String id, {
  bool withPosts = false,
  @Arg(path: 'posts', name: 'first') int? postLimit, // posts(first: $postLimit)
});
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
