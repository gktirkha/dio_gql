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
Builder dioGraphqlBuilder(BuilderOptions options) =>
    SharedPartBuilder([GraphQLApiGenerator(options)], 'dio_graphql');
