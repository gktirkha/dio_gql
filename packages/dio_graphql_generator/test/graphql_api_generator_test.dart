import 'package:dio_graphql_generator/dio_graphql_generator.dart';
import 'package:test/test.dart';

void main() {
  test('generator can be constructed', () {
    expect(GraphQLApiGenerator(), isNotNull);
  });
}
