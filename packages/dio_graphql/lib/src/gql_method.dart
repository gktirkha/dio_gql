/// The HTTP method for a GraphQL query or mutation.
///
/// Any method works for any operation; dio_graphql does not judge. By
/// default [get] and [head] put the request in the URL (the GraphQL over
/// HTTP spec allows queries over `GET`, so caches and CDNs can store the
/// response) and every other method sends a body, like [post]. `inUrl`
/// overrides that, for example to send a body with `GET` (not on the web,
/// where browsers drop it). Subscriptions use their `SubscriptionTransport`,
/// not HTTP methods.
enum GqlMethod {
  /// A JSON (or multipart) body. Works for every operation.
  post,

  /// URL parameters and no body, unless `inUrl: false`.
  get,

  /// HTTP `QUERY`: a safe, idempotent request with a body, like `GET` for
  /// caches but with the request in the body like `POST`, so long
  /// documents and file uploads fit. From the IETF draft
  /// "The HTTP QUERY Method"; use it once your server and every proxy in
  /// between accept it.
  query,

  /// HTTP `PUT`, with a body like [post].
  put,

  /// HTTP `PATCH`, with a body like [post].
  patch,

  /// HTTP `DELETE`, with a body like [post].
  delete,

  /// HTTP `HEAD`: URL parameters like [get]. The response has no body, so
  /// decoding fails unless an interceptor resolves it.
  head,

  /// HTTP `OPTIONS`, with a body like [post].
  options;

  /// The method's name on the wire, such as `POST`, `GET` or `QUERY`.
  String get httpName => name.toUpperCase();

  /// Whether the request has a body by default. [get] and [head] put the
  /// request in the URL instead; `inUrl` overrides this.
  bool get sendsBody => this != get && this != head;
}
