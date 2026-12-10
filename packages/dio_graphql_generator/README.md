# dio_graphql_generator

The `build_runner` generator for
[dio_graphql](https://pub.dev/packages/dio_graphql): typed GraphQL APIs for
Dio, in the style of retrofit.

It reads classes annotated with `@GraphQLApi` and writes, for each method,
the GraphQL document built from the return type and the Dio call that sends
it. The annotations and the runtime live in dio_graphql; see its README for
the full guide.

## Setup

```yaml
dependencies:
  dio: ^5.11.1
  dio_graphql: ^1.6.3
  json_annotation: ^4.12.0

dev_dependencies:
  build_runner: ^2.17.1
  dio_graphql_generator: ^1.6.3
  json_serializable: ^6.15.2
```

Add `part 'your_api.g.dart';` to the file with the API, then run:

```bash
dart run build_runner build   # or: watch
```

## What it generates

For this API:

```dart
@GraphQLApi(baseUrl: 'https://api.example.com/graphql')
abstract class PostApi {
  factory PostApi(Dio dio, {String? baseUrl}) = _PostApi;

  @Query('posts')
  Future<List<Post>> posts({int? first});
}
```

`_PostApi` gets:

- a `static const postsDocument` with the query, so you can read or log it:

  ```graphql
  query Posts($first: Int) {
    posts(first: $first) {
      id
      title
    }
  }
  ```

- a `posts` method that builds the variables (leaving out `null`
  optionals), sends them through your `Dio` and parses the result with
  `Post.fromJson`.

## Options

Set options in your package's `build.yaml`. All are optional:

```yaml
targets:
  $default:
    builders:
      dio_graphql_generator:dio_graphql:
        options:
          # GraphQL scalar for GqlUpload variables. Default: Upload.
          upload_scalar: Upload
          # Dart type name → GraphQL scalar, for variables and leaf fields.
          # Overrides the built-in String / Int / Float / Boolean mapping.
          scalars:
            DateTime: DateTime
            Map: JSON
          # Default depth for recursive fields without @GqlRecursion.
          # Default: 0 (a recursive model without it is a build error).
          recursion_depth: 0
          # Default HTTP method for queries and for mutations: post, get,
          # query (HTTP QUERY), put, patch, delete, head or options.
          # @GraphQLApi(queryMethod: / mutationMethod:) and an operation's
          # own method override them. Default: post. Subscriptions use
          # their transport.
          query_method: post
          mutation_method: post
          # true: every request in the URL; false: every request in the
          # body (a body with GET, for example). Unset: GET and HEAD use
          # the URL, the rest a body. @GraphQLApi(inUrl:) and an
          # operation's inUrl override it.
          # in_url: false
```

## Build-time checks

Mistakes fail the build with a message that points at the code, instead of
failing at runtime:

- recursive models without `@GqlRecursion` (or `recursion_depth`), and models
  without `fromJson` or a `@Deserializer`
- variables whose GraphQL type cannot be inferred: add `@Arg(type: '...')`
- `@GqlInclude`, `@GqlSkipIf` and `GqlVar` variables with no matching method
  parameter, and `@Arg(path:)` pointing at a missing field
- subscriptions that do not return a `Stream`, or that send uploads,
  headers or cancel tokens
- GET queries or non-multipart content types with file uploads
- call adapters that do not fit the method's return type, are not a
  `CallAdapter`, or need constructor arguments
- generic models whose `fromJson` / `toJson` converters do not match their
  type arguments
- two `@Deserializer` (or `@ListDeserializer`, `@Serializer`,
  `@ListSerializer`) functions for one type, or one whose signature does not
  fit
- hand-written documents with syntax errors, the wrong operation type,
  undeclared variables or an unknown root field
- `@Query.roots` / `@Mutation.roots` methods that return a list, scalar,
  fragment, union or model without fields

## Links

- [dio_graphql](https://pub.dev/packages/dio_graphql): annotations, runtime
  and the full guide
- [Cookbook](https://github.com/gktirkha/dio_gql/blob/master/docs/cookbook.md)
- [Example package](https://github.com/gktirkha/dio_gql/tree/master/example)
