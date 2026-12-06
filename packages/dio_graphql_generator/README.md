# dio_graphql_generator

`build_runner` code generator for [dio_graphql](../dio_graphql).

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
```

Problems are reported at build time: recursive models, models without
`fromJson`, variables whose GraphQL type cannot be inferred, and hand-written
documents with syntax errors, the wrong operation type or undeclared variables.
