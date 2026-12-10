## 1.6.3

* `@Query.roots()` and `@Mutation.roots()` select several root fields in
  one operation: one per field of the return model, which is parsed from
  all of `data`. A parameter goes to every root field unless
  `@Arg(path:)` names one.
* `GqlRawResult.unwrap`, `unwrapAsync`, `toResponse` and `toResponseAsync`
  take a `null` field to parse all of `data`; `GqlParseContext.field` is
  empty then.

## 1.6.2

* `@Arg(required: true | false)` sets whether the variable is non-null
  (`!`) in the operation, whatever the Dart type says. Leave it out to
  follow the Dart type, as before.

## 1.6.1

* `@Arg(ignore: true)` leaves a parameter out of the query or mutation.

## 1.6.0

* `GqlMethod` has every standard HTTP method: `put`, `patch`, `delete`,
  `head` and `options` join `post`, `get` and `query`. `get` and `head` put
  the query in the URL; the others send a body.
* No method restrictions: any method works for any operation, mutations
  over GET included. New `@Mutation(method:)` and
  `@GraphQLApi(mutationMethod:)`. POST stays the default everywhere.
* `inUrl` (on `@GraphQLApi`, `@Query`, `@Mutation` and
  `GqlRuntime.execute`) picks URL or body whatever the method, such as a
  body with GET (`inUrl: false`) or a POST in the URL (`inUrl: true`).
  When unset, GET and HEAD use the URL and the rest a body, as before.
  Only file uploads in the URL are refused, since they need a body. On
  the web, browsers drop GET and HEAD bodies.
* `GqlMethod.sendsBody`: whether a method uses a body by default.
* An exhaustive `switch` over `GqlMethod` in your code needs the new cases.

## 1.5.0

* Requests carry their key names as a plain `Map<String, String>` in
  `RequestOptions.extra` under `GqlExtra.keyNames` (`'gql.keyNames'`), so
  debug tools can read the body, custom keys included, without importing
  dio_graphql.
* `GqlKeys.toMap()` returns every key name as a map.

## 1.4.0

* `GqlMethod.query` sends queries with the HTTP `QUERY` method: the body
  goes as with POST (JSON, text or multipart, uploads included), under a
  safe, cacheable method. Queries only.
* `GqlMethod.httpName` gives the method's name on the wire.

## 1.3.1

* No changes; released with dio_graphql_generator 1.3.1.

## 1.3.0

* `@Arg(type:)` needs no `!`: it is added from the Dart type, at each list
  level, so `@Arg(type: 'ID') String id` is `ID!`, `String? id` is `ID`
  and `@Arg(type: '[ID]') List<String> ids` is `[ID!]!`. A `!` you write
  is kept, so existing code works as before.
* Call adapters: `CallAdapter<R, T>` turns a method's call (`R`, such as
  `Future<User>`) into what it returns (`T`, such as
  `Future<Result<User>>`), to wrap results, map errors or time calls in one
  place. Set one per method with `@UseCallAdapter(ResultAdapter)` or for
  every method that returns its adapted type with
  `@GraphQLApi(callAdapter:)`. Same API as retrofit's, so adapters port
  over by changing the import.
* `ParseErrorLogger`: add `ParseErrorLogger? errorLogger` to an API factory
  to hear about errors thrown while parsing results into models (a
  `fromJson` meeting a missing field or a wrong type), for logging and crash
  reports. It gets the error, the stack trace and a `GqlParseContext`: the
  operation name and type, the root field, the JSON that failed, and the
  response. The error is still rethrown. GraphQL and network errors are not
  logged there. `GqlRawResult.unwrap` and `toResponse` take `errorLogger:`.
* Parsing on a runner: add `GqlParseRunner? parseRunner` to an API factory
  and pass `Isolate.run`, Flutter's `compute` or any function of type
  `Future<R> Function<R>(FutureOr<R> Function() parse)`. Operations with
  `parseOnRunner: true` (on `@Query`, `@Mutation` or `@Subscription`, or on
  `@GraphQLApi` for all; the operation wins) parse their results with it.
  Off by default; without a runner, results are parsed in place. GraphQL
  errors are checked first. `GqlRawResult.unwrapAsync` and
  `toResponseAsync` take the runner.
* `@Deserializer(Type)`, `@ListDeserializer(Type)`, `@Serializer(Type)` and
  `@ListSerializer(Type)`: annotate any top-level or static function to
  parse results or send variables of that type in place of `fromJson` /
  `toJson`, for models without them or to parse differently.

## 1.2.2

* `@StaticHeaders` and `@Extra` also work on the `@GraphQLApi` class: their
  values go on every query and mutation, and a method's value wins on the
  same key.
* `GqlInterceptor`: an abstract Dio interceptor for dio_graphql requests.
  `onOperation` runs before each request with its `GqlOperation` (type,
  name, uploads, keys, retries); `onResult` runs on each response or Dio
  error with a `GqlResult` whose `data`, `errors` and `extensions` are read
  with the operation's `GqlKeys`, and can answer with another response;
  `retry` resends a request, uploads included. Other requests pass through.
* Requests carry their `GqlKeys` in `RequestOptions.extra[GqlExtra.keys]`.

## 1.2.1

* `contentType:` on `@GraphQLApi`, `@Query` and `@Mutation` picks the
  request's content type, with `GqlContentType.json`, `.multipart` and
  `.text` or any other string. Multipart works without files too. When
  unset, requests are JSON, or multipart with files, as before.
  `GqlRuntime.execute` takes `contentType:`, and multipart and `text/plain`
  requests carry the preflight headers.
* `GqlKeys.fileSuffix` adds a suffix to multipart file part names, after
  `filePrefix` and the index: `file_0_upload` with
  `GqlKeys(filePrefix: 'file_', fileSuffix: '_upload')`.
* Rewritten README: a quick start and every feature with an example.

## 1.2.0

* `GqlKeys.operations`, `GqlKeys.map` and `GqlKeys.filePrefix` name the
  multipart upload fields and file parts (`operations`, `map`, `0`, `1`, …
  by default), so file parts can be `$0`, `$1`, … for example.
  `buildMultipartBody` takes `keys:`.
* `@GraphQLApi(preflightHeaders: {...})` sets the CSRF headers sent with
  uploads and GET requests, for servers that do not use Apollo's
  `Apollo-Require-Preflight`. `GqlRuntime.execute` takes `preflightHeaders:`.
* `GqlKeys.errorCode` says where `GraphQLError.code` is read in an error's
  `extensions` (`code` by default); without one there, the error's own
  `code` is used. `GraphQLError` takes `code:`, and
  `GraphQLError.fromJson` / `GqlRawResult.parseErrors` take `keys:`.
* The published package leaves out tests and development files.

## 1.1.0

* `GqlKeys` names the request keys (`query`, `operationName`, `variables`)
  and response keys (`data`, `errors`, `extensions`) for servers that use
  other names: `@GraphQLApi(keys: ...)` for an API, `keys:` on `@Query`,
  `@Mutation` and `@Subscription` for one operation, and `GqlRequest.keys`
  for subscription transports.
* Queries over GET: `@GraphQLApi(queryMethod: GqlMethod.get)` for an API or
  `@Query(..., method: GqlMethod.get)` for one query sends the query in the
  URL, for HTTP caches and CDNs. Mutations and uploads stay POST; GET
  requests get `Apollo-Require-Preflight` like uploads do.

## 1.0.0

* **Breaking:** `Pager<T>` is now `Pager<T, K>` and works with any page
  shape. Its function gets the key of the page to load (a cursor, offset or
  page number; `null` for the first page) and returns the items and the next
  key, or `null` on the last page.
* **Breaking:** removed `Connection`, `Edge` and `PageInfo`. Page types are
  now your own models, with the server's field names; the
  [cookbook](https://github.com/gktirkha/dio_gql/blob/master/docs/cookbook.md#pagination)
  has Relay models to copy. A Relay pager becomes
  `Pager<User, String>((after) async { final p = await api.users(after: after); return (p.nodes, p.nextCursor); })`.
* **Breaking:** removed `GqlErrorInterceptor`. dio_graphql adds nothing to
  your Dio; handle GraphQL errors in your own interceptors, as the
  [cookbook](https://github.com/gktirkha/dio_gql/blob/master/docs/cookbook.md#auth-refresh-on-unauthenticated)
  shows.
* `Pager.nextKey`; `reset()` now drops a page that is still loading.

## 0.0.2

* Add an example.

## 0.0.1

* Initial package skeleton.
