/// build_runner entry point for dio_graphql_generator.
library;

import 'package:build/build.dart';
import 'package:source_gen/source_gen.dart';

import 'src/graphql_api_generator.dart';

/// Creates the dio_graphql builder. Referenced from `build.yaml`.
///
/// Options (in the user's `build.yaml`):
/// - `upload_scalar`: GraphQL scalar for `GqlUpload` variables (default
///   `Upload`).
/// - `scalars`: Dart type name → GraphQL scalar name.
/// - `recursion_depth`: default depth for recursive fields (default `0`).
/// - `query_method`, `mutation_method`: default HTTP method for queries and
///   for mutations, any `GqlMethod` name (default `post`).
/// - `in_url`: `true` sends requests in the URL, `false` in the body;
///   unset lets the method decide (URL for GET and HEAD).
Builder dioGraphqlBuilder(BuilderOptions options) =>
    SharedPartBuilder([GraphQLApiGenerator(options)], 'dio_graphql');
