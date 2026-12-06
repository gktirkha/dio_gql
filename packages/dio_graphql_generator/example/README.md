# dio_graphql_generator example

What the generator writes for one annotated API: the input, the command,
and the generated code. See [dio_graphql](https://pub.dev/packages/dio_graphql)
for the annotations, and the
[example package](https://github.com/gktirkha/dio_gql/tree/master/example)
for a full, tested project.

## Setup

```yaml
# pubspec.yaml
dependencies:
  dio: ^5.11.1
  dio_graphql: ^1.2.1
  json_annotation: ^4.12.0

dev_dependencies:
  build_runner: ^2.17.1
  dio_graphql_generator: ^1.2.1
  json_serializable: ^6.15.2
```

Optional builder options:

```yaml
# build.yaml
targets:
  $default:
    builders:
      dio_graphql_generator:dio_graphql:
        options:
          scalars:
            DateTime: DateTime
```

## Input

```dart
// lib/post_api.dart
import 'package:dio/dio.dart';
import 'package:dio_graphql/dio_graphql.dart';
import 'package:json_annotation/json_annotation.dart';

part 'post_api.g.dart';

@JsonSerializable(fieldRename: FieldRename.snake)
class Post {
  Post({required this.id, required this.title, this.createdAt});

  factory Post.fromJson(Map<String, dynamic> json) => _$PostFromJson(json);

  final String id;
  final String title;
  final DateTime? createdAt;
}

@GraphQLApi(baseUrl: 'https://api.example.com/graphql')
abstract class PostApi {
  factory PostApi(Dio dio, {String? baseUrl}) = _PostApi;

  @Query('posts')
  Future<List<Post>> posts({int? first, DateTime? since});
}
```

```bash
dart run build_runner build
```

## Output

`post_api.g.dart` gets the json_serializable code and this class:

```dart
// ignore_for_file: no_leading_underscores_for_local_identifiers
class _PostApi implements PostApi {
  _PostApi(this._dio, {this.baseUrl}) {
    baseUrl ??= 'https://api.example.com/graphql';
  }

  final Dio _dio;

  /// GraphQL endpoint; `null` uses `dio.options.baseUrl`.
  String? baseUrl;

  /// GraphQL document sent by [posts].
  static const String postsDocument =
      r'''query Posts($first: Int, $since: DateTime) {
  posts(first: $first, since: $since) {
    id
    title
    created_at
  }
}''';

  @override
  Future<List<Post>> posts({int? first, DateTime? since}) async {
    final _variables = <String, dynamic>{
      'first': ?first,
      if (since != null) 'since': since.toIso8601String(),
    };
    final _result = await GqlRuntime.execute(
      _dio,
      baseUrl: baseUrl,
      document: postsDocument,
      operationName: 'Posts',
      operationType: 'query',
      variables: _variables,
    );
    return _result.unwrap(
      'posts',
      (json) => (json as List)
          .map((v0) => Post.fromJson(v0 as Map<String, dynamic>))
          .toList(),
      nullable: false,
    );
  }
}
```

The selection comes from `Post`'s JSON keys, variable types from the Dart
parameter types, and `DateTime` maps to the `DateTime` scalar through the
`scalars` option.

Mistakes fail the build with a message pointing at the code, for example a
recursive model without `@GqlRecursion` or a model without `fromJson`.
