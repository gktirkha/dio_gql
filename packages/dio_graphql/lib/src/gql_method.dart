/// The HTTP method for a GraphQL query.
///
/// The GraphQL over HTTP spec allows queries over `GET`, with the document,
/// operation name and variables in the URL. Caches and CDNs can then store
/// the response. Mutations, subscriptions and file uploads always use `POST`.
enum GqlMethod {
  /// A JSON (or multipart) body. Works for every operation.
  post,

  /// URL parameters and no body. Queries without file uploads only.
  get,
}
