/// Names of the keys in GraphQL request and response bodies.
///
/// The defaults follow the GraphQL over HTTP spec. Change them for servers
/// that use other names, per API with `@GraphQLApi(keys: ...)`, per instance
/// with the API factory's `keys:` parameter, and for subscriptions with
/// `WebSocketTransport(keys: ...)`:
///
/// ```dart
/// @GraphQLApi(keys: GqlKeys(data: 'result', errors: 'problems'))
/// abstract class UserApi { ... }
/// ```
class GqlKeys {
  /// Creates [GqlKeys]; every key defaults to the spec's name.
  const GqlKeys({
    this.query = 'query',
    this.operationName = 'operationName',
    this.variables = 'variables',
    this.data = 'data',
    this.errors = 'errors',
    this.extensions = 'extensions',
  });

  /// Request key holding the document. Spec: `query`.
  final String query;

  /// Request key holding the operation name. Spec: `operationName`.
  final String operationName;

  /// Request key holding the variables. Spec: `variables`. Multipart uploads
  /// use it in the `map` paths too, such as `variables.file`.
  final String variables;

  /// Response key holding the result. Spec: `data`.
  final String data;

  /// Response key holding the error list. Spec: `errors`.
  final String errors;

  /// Response key holding server extensions. Spec: `extensions`.
  final String extensions;

  /// The request body for one operation.
  Map<String, dynamic> request({
    required String document,
    String? operationName,
    required Map<String, dynamic> variables,
  }) => {
    query: document,
    this.operationName: ?operationName,
    this.variables: variables,
  };
}
