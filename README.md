# dio_graphql

Retrofit-style typed GraphQL client for [Dio](https://pub.dev/packages/dio).
Write models, annotate an API class, and get generated GraphQL operations and Dio calls.

## Packages

| Package | Description |
|---|---|
| [`dio_graphql`](https://github.com/gktirkha/dio_gql/tree/master/packages/dio_graphql) | Runtime and annotations |
| [`dio_graphql_generator`](https://github.com/gktirkha/dio_gql/tree/master/packages/dio_graphql_generator) | `build_runner` code generator |

## Development

This repo is a [Dart pub workspace](https://dart.dev/tools/pub/workspaces)
managed with [melos](https://melos.invertase.dev). Scripts live under the
`melos:` key in the root `pubspec.yaml`.

```bash
dart pub global activate melos   # once
melos bootstrap                  # resolve all packages
melos run check                  # format:check + analyze + test
melos run generate               # build_runner where used
```

See [ROADMAP.md](https://github.com/gktirkha/dio_gql/blob/master/ROADMAP.md) for planned features.
