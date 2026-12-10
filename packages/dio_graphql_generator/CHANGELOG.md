## 1.6.3

* Requires dio_graphql 1.6.3.
* Supports `@Query.roots()` and `@Mutation.roots()`: one root field per
  field of the return model, with parameters on every root field unless
  `@Arg(path:)` picks one. The build fails for a list, scalar, fragment,
  union or field-less return type.

## 1.6.2

* Requires dio_graphql 1.6.2.
* Supports `@Arg(required:)`: it sets the variable's outer `!`, over the
  Dart type and a `!` written in `type:`. List items keep theirs.

## 1.6.1

* Requires dio_graphql 1.6.1.
* Supports `@Arg(ignore: true)`: the parameter becomes no variable or
  argument.

## 1.6.0

* Requires dio_graphql 1.6.0.
* Allows `build` 4 (`>=4.0.4 <6.0.0`), so it resolves next to
  generators that still pin `build ^4`, such as injectable_generator.
* Any `GqlMethod` for any query or mutation, via `@Query(method:)`,
  `@Mutation(method:)`, `@GraphQLApi(queryMethod:)` and
  `@GraphQLApi(mutationMethod:)`. POST stays the default.
* Supports `inUrl` on `@GraphQLApi`, `@Query` and `@Mutation`.
* Build options: `query_method` accepts every method name; new
  `mutation_method` and `in_url` set the defaults. Annotations override
  them.
* File uploads in a request that goes in the URL fail the build, with
  `inUrl: false` as the fix.

## 1.5.0

* Requires dio_graphql 1.5.0.

## 1.4.0

* Requires dio_graphql 1.4.0.
* Supports `GqlMethod.query` in `@GraphQLApi(queryMethod:)` and
  `@Query(method:)`.
* New `query_method` build option (`post`, `get` or `query`): the default
  HTTP method for queries when neither annotation sets one.

## 1.3.1

* Requires dio_graphql 1.3.1.

## 1.3.0

* Generated APIs no longer report `unused_element_parameter` when the
  factory leaves out `errorLogger:` or `parseRunner:`.
* Adds `!` to `@Arg(type:)` where the Dart type is non-nullable, at each
  list level; a written `!` is kept.
* Generates call adapters: a method with `@UseCallAdapter` (or matching
  `@GraphQLApi(callAdapter:)`) gets a private `_<name>Call` method that
  makes the request for the adapter's call type, and returns
  `Adapter<...>().adapt(() => _<name>Call(...))`. The adapter's type
  arguments come from matching the method's return type against its adapted
  type, so adapters with several type parameters work too.
* Build errors for an adapter that does not fit the method's return type,
  is not a `CallAdapter`, is abstract, needs constructor arguments, or has a
  type parameter its adapted type does not use.
* Every generated API takes `errorLogger:` (add `ParseErrorLogger?
  errorLogger` to your factory to use it) and passes it, with the operation
  name and type, to each result it parses, subscriptions included.
* Every generated API takes `parseRunner:`. Operations with
  `parseOnRunner: true` get a static `_parse<Name>` method, so the closure
  sent to the runner holds nothing but the JSON, and call
  `unwrapAsync` / `toResponseAsync` (`asyncMap` for subscriptions).
* Finds `@Deserializer`, `@ListDeserializer`, `@Serializer` and
  `@ListSerializer` functions in the API's library and its imports
  (prefixed ones included) and calls them in place of `fromJson` /
  `toJson`. Models with a `@Deserializer` need no `fromJson`. Build errors
  for two functions for one type and for signatures that do not fit.
* Requires dio_graphql 1.3.0.

## 1.2.2

* Reads `@StaticHeaders` and `@Extra` on the `@GraphQLApi` class and merges
  them into each query and mutation, with the method's values winning.
  Before, they were silently ignored there.
* Requires dio_graphql 1.2.2.

## 1.2.1

* Passes `contentType:` from `@GraphQLApi` or the operation (which wins) to
  queries and mutations. File uploads with a non-multipart content type fail
  the build.
* Passes `GqlKeys.fileSuffix` to each call.
* Rewritten README: setup, generated code, options and build-time checks.
* Requires dio_graphql 1.2.1.

## 1.2.0

* Passes the multipart names of `GqlKeys` (`operations`, `map`,
  `filePrefix`) and `errorCode` to each call.
* Passes `@GraphQLApi(preflightHeaders:)` to uploads and GET queries.
* A `JsonConverter` annotation on a parameter converts its value, and the
  variable's GraphQL type follows the converter's JSON type.
* The published package leaves out tests and development files.
* Requires dio_graphql 1.2.0.

## 1.1.0

* Passes `GqlKeys` from `@GraphQLApi(keys:)` or an operation's `keys:` to
  each call; an operation's keys win, and spec names are left out.
* Sends queries with GET from `@GraphQLApi(queryMethod:)` or a query's
  `method:`; a query's own method wins. GET with a file upload fails the
  build.
* Requires dio_graphql 1.1.0.

## 1.0.0

* Support generic models such as `Page<T>` (json_serializable or freezed
  `genericArgumentFactories`): `fromJson` and `toJson` get a converter per
  type argument.
* **Breaking:** `Connection<T>` is no longer special. Relay connections are
  your own generic models; the query selects exactly their fields.
* Recursion limits tell generic models apart by type arguments, so
  `Connection<Article>` holding a `Connection<Author>` is not recursive.
* Requires dio_graphql 1.0.0.

## 0.0.2

* Add an example.

## 0.0.1

* Initial package skeleton.
