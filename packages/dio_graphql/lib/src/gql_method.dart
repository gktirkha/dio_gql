/// The HTTP method for a GraphQL query.
///
/// The GraphQL over HTTP spec allows queries over `GET`, with the document,
/// operation name and variables in the URL. Caches and CDNs can then store
/// the response. Mutations and subscriptions always use `POST`.
enum GqlMethod {
  /// A JSON (or multipart) body. Works for every operation.
  post,

  /// URL parameters and no body. Queries without file uploads only.
  get,

  /// HTTP `QUERY`: a safe, idempotent request with a body, like `GET` for
  /// caches but with the request in the body like `POST`, so long
  /// documents and file uploads fit. Queries only. From the IETF draft
  /// "The HTTP QUERY Method"; use it once your server and every proxy in
  /// between accept it.
  query;

  /// The method's name on the wire: `POST`, `GET` or `QUERY`.
  String get httpName => name.toUpperCase();
}
