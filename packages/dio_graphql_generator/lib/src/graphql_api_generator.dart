import 'package:build/build.dart';
import 'package:dio_graphql/dio_graphql.dart';
import 'package:source_gen/source_gen.dart';

/// Generates implementations for classes annotated with [GraphQLApi].
class GraphQLApiGenerator extends GeneratorForAnnotation<GraphQLApi> {
  @override
  String generateForAnnotatedElement(
    covariant Object element,
    ConstantReader annotation,
    BuildStep buildStep,
  ) {
    // TODO(v0.1): SelectionBuilder + method implementations.
    return '';
  }
}
