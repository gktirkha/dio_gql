# dio_graphql

Typed GraphQL APIs for [Dio](https://pub.dev/packages/dio), in the style of
retrofit. Write your models and an annotated API class; the generator writes
the GraphQL documents and the Dio calls.

```dart
@GraphQLApi(baseUrl: 'https://api.example.com/graphql')
abstract class UserApi {
  factory UserApi(Dio dio, {String? baseUrl}) = _UserApi;

  @Query('user')
  Future<User> getUser(@Arg(type: 'ID!') String id); // query built from User
}
```

## Packages

| Package | pub.dev | What it is |
|---|---|---|
| [dio_graphql](packages/dio_graphql) | [![pub](https://img.shields.io/pub/v/dio_graphql.svg)](https://pub.dev/packages/dio_graphql) | Annotations and runtime. Start here: its README is the full guide. |
| [dio_graphql_generator](packages/dio_graphql_generator) | [![pub](https://img.shields.io/pub/v/dio_graphql_generator.svg)](https://pub.dev/packages/dio_graphql_generator) | The `build_runner` generator. |

## Docs

- [Cookbook](docs/cookbook.md): auth refresh, retry, logging, uploads,
  unions, pagination, subscriptions, server conventions
- [Migrating from retrofit](docs/migrating-from-retrofit.md)
- [Example package](example): a full API with tests against a fake server
- [Roadmap](ROADMAP.md)

## Development

The repo is a [Dart pub workspace](https://dart.dev/tools/pub/workspaces)
managed with [melos](https://melos.invertase.dev). The scripts live under the
`melos:` key of the root `pubspec.yaml`.

```bash
dart pub global activate melos   # once
melos bootstrap                  # resolve every package
melos run check                  # generate, format:check, analyze, test
melos run generate               # build_runner where it is used
```

Releasing:

```bash
melos run release:dry            # checks and pub publish --dry-run
melos run release                # tag <package>-v<version>, push, publish
```

`release` publishes every package whose pubspec version is not on pub.dev
yet, dio_graphql first. See [tool/release.dart](tool/release.dart).

## License

[MIT](LICENSE)
