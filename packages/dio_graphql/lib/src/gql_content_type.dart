/// Content types for GraphQL requests, for `contentType:` on
/// `@GraphQLApi`, `@Query` and `@Mutation`.
///
/// These are plain strings, so any other type can be passed as well. When
/// none is set, requests are JSON, or multipart when they carry files.
///
/// ```dart
/// @Mutation('createPost', contentType: GqlContentType.multipart)
/// ```
abstract final class GqlContentType {
  /// `application/json`: the request as a JSON body. The default.
  static const json = 'application/json';

  /// `multipart/form-data`: the request as a GraphQL multipart request,
  /// with or without files. The default for requests with files.
  static const multipart = 'multipart/form-data';

  /// `text/plain`: the request as a JSON body, labelled as plain text.
  static const text = 'text/plain';

  /// Whether [contentType] is a multipart type.
  static bool isMultipart(String contentType) =>
      contentType.trim().toLowerCase().startsWith('multipart/');

  /// Whether browsers send [contentType] without a CORS preflight, so CSRF
  /// protection needs a preflight header: multipart, `text/plain` and
  /// `application/x-www-form-urlencoded`.
  static bool isSimple(String contentType) {
    final type = contentType.split(';').first.trim().toLowerCase();
    return isMultipart(type) ||
        type == 'text/plain' ||
        type == 'application/x-www-form-urlencoded';
  }
}
