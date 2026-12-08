/// Names of the keys in GraphQL request and response bodies, and in
/// multipart (file upload) requests.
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
    this.operations = 'operations',
    this.map = 'map',
    this.filePrefix = '',
    this.fileSuffix = '',
    this.errorCode = 'code',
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

  /// Multipart field holding the JSON request body. Spec: `operations`.
  final String operations;

  /// Multipart field mapping file parts to variable paths. Spec: `map`.
  final String map;

  /// Key of an error's code, read from the error's `extensions` and then
  /// from the error itself. Convention: `code` (`extensions.code`).
  final String errorCode;

  /// Prefix of multipart file part names, which are [filePrefix], an index
  /// and [fileSuffix]: `0`, `1`, … by default (spec), `$0`, `$1`, … with
  /// `filePrefix: r'$'`.
  final String filePrefix;

  /// Suffix of multipart file part names: `file_0_upload`, … with
  /// `filePrefix: 'file_', fileSuffix: '_upload'`. See [filePrefix].
  final String fileSuffix;

  /// Every key name as a plain map, such as `{'query': 'query', ...}`, for
  /// tools that read requests without importing dio_graphql.
  Map<String, String> toMap() => {
    'query': query,
    'operationName': operationName,
    'variables': variables,
    'data': data,
    'errors': errors,
    'extensions': extensions,
    'operations': operations,
    'map': map,
    'errorCode': errorCode,
    'filePrefix': filePrefix,
    'fileSuffix': fileSuffix,
  };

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
