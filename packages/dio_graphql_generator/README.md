# dio_graphql_generator

`build_runner` code generator for [dio_graphql](https://github.com/gktirkha/dio_gql/tree/master/packages/dio_graphql).

```yaml
dependencies:
  dio_graphql: ^0.0.1

dev_dependencies:
  build_runner: any
  dio_graphql_generator: ^0.0.1
```

## Options

```yaml
# build.yaml
targets:
  $default:
    builders:
      dio_graphql_generator:dio_graphql:
        options:
          upload_scalar: Upload # GraphQL scalar used for GqlUpload variables
          scalars: # Dart type name → GraphQL scalar, for variables and leaves
            DateTime: DateTime
            Map: JSON
          recursion_depth: 0 # default @GqlRecursion depth for recursive fields
```

Problems are reported at build time, for example:

- recursive models without `@GqlRecursion`, or models without `fromJson`
- variables whose GraphQL type cannot be inferred
- `@GqlInclude` / `GqlVar` variables with no matching method parameter
- `@Arg(path:)` pointing at a missing field
- subscriptions that do not return a `Stream`, or that send uploads or headers
- hand-written documents with syntax errors, the wrong operation type or
  undeclared variables
