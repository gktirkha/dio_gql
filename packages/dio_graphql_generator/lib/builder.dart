/// build_runner entry point for dio_graphql_generator.
library;

import 'package:build/build.dart';
import 'package:source_gen/source_gen.dart';

import 'src/graphql_api_generator.dart';

/// Creates the dio_graphql builder. Referenced from `build.yaml`.
Builder dioGraphqlBuilder(BuilderOptions options) =>
    SharedPartBuilder([GraphQLApiGenerator()], 'dio_graphql');
