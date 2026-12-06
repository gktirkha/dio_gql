/// Marks an abstract class as a GraphQL API definition.
///
/// `dio_graphql_generator` generates the implementation.
class GraphQLApi {
  /// Creates a [GraphQLApi] annotation.
  const GraphQLApi({this.baseUrl});

  /// The GraphQL endpoint. Can be overridden in the generated factory.
  final String? baseUrl;
}
