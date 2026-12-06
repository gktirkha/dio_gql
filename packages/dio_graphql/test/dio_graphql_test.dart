import 'package:dio_graphql/dio_graphql.dart';
import 'package:test/test.dart';

void main() {
  test('GraphQLApi keeps baseUrl', () {
    const api = GraphQLApi(baseUrl: 'https://example.com/graphql');
    expect(api.baseUrl, 'https://example.com/graphql');
  });
}
