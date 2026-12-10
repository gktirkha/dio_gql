// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'user_api.dart';

// **************************************************************************
// GraphQLApiGenerator
// **************************************************************************

// ignore_for_file: no_leading_underscores_for_local_identifiers, unused_element_parameter
class _UserApi implements UserApi {
  _UserApi(this._dio, {this.baseUrl, this.errorLogger, this.parseRunner}) {
    baseUrl ??= 'https://api.example.com/graphql';
  }

  final Dio _dio;

  /// GraphQL endpoint; `null` uses `dio.options.baseUrl`.
  String? baseUrl;

  /// Told about errors thrown while parsing results; they are still rethrown.
  ParseErrorLogger? errorLogger;

  /// Parses results of operations with `parseOnRunner: true`, such as `Isolate.run`.
  GqlParseRunner? parseRunner;

  /// GraphQL document sent by [getUser].
  static const String getUserDocument = r'''query GetUser($id: ID!) {
  user(id: $id) {
    id
    name
    email
    avatar_url
    role
    posts {
      id
      title
      created_at
      tags
    }
  }
}''';

  /// GraphQL document sent by [findUser].
  static const String findUserDocument = r'''query FindUser($id: ID!) {
  user(id: $id) {
    id
    name
    email
    avatar_url
    role
    posts {
      id
      title
      created_at
      tags
    }
  }
}''';

  /// GraphQL document sent by [listUsers].
  static const String listUsersDocument =
      r'''query ListUsers($first: Int, $roles: [Role!]) {
  users(first: $first, roles: $roles) {
    id
    name
    email
    avatar_url
    role
    posts {
      id
      title
      created_at
      tags
    }
  }
}''';

  /// GraphQL document sent by [getUserResponse].
  static const String getUserResponseDocument =
      r'''query UserWithErrors($id: ID!) {
  user(id: $id) {
    id
    name
    email
    avatar_url
    role
    posts {
      id
      title
      created_at
      tags
    }
  }
}''';

  /// GraphQL document sent by [updateUser].
  static const String updateUserDocument =
      r'''mutation UpdateUser($id: ID!, $input: UpdateUserInput!) {
  updateUser(id: $id, input: $input) {
    id
    name
    email
    avatar_url
    role
    posts {
      id
      title
      created_at
      tags
    }
  }
}''';

  /// GraphQL document sent by [deleteUser].
  static const String deleteUserDocument = r'''mutation DeleteUser($id: ID!) {
  deleteUser(id: $id)
}''';

  /// GraphQL document sent by [deletePost].
  static const String deletePostDocument = r'''mutation DeletePost($id: ID!) {
  deletePost(id: $id)
}''';

  /// GraphQL document sent by [createPost].
  static const String createPostDocument =
      r'''mutation CreatePost($input: CreatePostInput!) {
  createPost(input: $input) {
    id
    title
    created_at
    tags
  }
}''';

  /// GraphQL document sent by [uploadAvatar].
  static const String uploadAvatarDocument =
      r'''mutation UploadAvatar($userId: ID!, $file: Upload!) {
  uploadAvatar(userId: $userId, file: $file) {
    id
    name
    email
    avatar_url
    role
    posts {
      id
      title
      created_at
      tags
    }
  }
}''';

  /// GraphQL document sent by [dashboard].
  static const String dashboardDocument =
      r'''query Dashboard($id: ID!, $first: Int) {
  user(id: $id) {
    id
    name
    email
    avatar_url
    role
    posts {
      id
      title
      created_at
      tags
    }
  }
  users(first: $first) {
    id
    name
    email
    avatar_url
    role
    posts {
      id
      title
      created_at
      tags
    }
  }
}''';

  /// GraphQL document sent by [renameAndDeletePost].
  static const String renameAndDeletePostDocument = r'''mutation RenameAndDeletePost($userId: ID!, $input: UpdateUserInput!, $postId: ID!) {
  updateUser(id: $userId, input: $input) {
    id
    name
    email
    avatar_url
    role
    posts {
      id
      title
      created_at
      tags
    }
  }
  deletePost(id: $postId)
}''';

  /// GraphQL document sent by [me].
  static const String meDocument = r'''query Me {
  me: viewer { id name role }
}''';

  /// GraphQL document sent by [search].
  static const String searchDocument =
      r'''# Hand-written query in a .graphql file.
query Search($term: String!) {
  users(search: $term) {
    ...UserFields
  }
  total: userCount(search: $term)
}

fragment UserFields on User {
  id
  name
  role
}''';

  @override
  Future<User> getUser(String id) async {
    final _variables = <String, dynamic>{'id': id};
    final _result = await GqlRuntime.execute(
      _dio,
      baseUrl: baseUrl,
      document: getUserDocument,
      operationName: 'GetUser',
      operationType: 'query',
      variables: _variables,
    );
    return _result.unwrap(
      'user',
      (json) => User.fromJson(json as Map<String, dynamic>),
      nullable: false,
      errorLogger: errorLogger,
      operationName: 'GetUser',
      operationType: 'query',
    );
  }

  @override
  Future<User?> findUser(String id) async {
    final _variables = <String, dynamic>{'id': id};
    final _result = await GqlRuntime.execute(
      _dio,
      baseUrl: baseUrl,
      document: findUserDocument,
      operationName: 'FindUser',
      operationType: 'query',
      variables: _variables,
    );
    return _result.unwrap(
      'user',
      (json) =>
          json == null ? null : User.fromJson(json as Map<String, dynamic>),
      nullable: true,
      errorLogger: errorLogger,
      operationName: 'FindUser',
      operationType: 'query',
    );
  }

  @override
  Future<List<User>> listUsers({int? first, List<Role>? roles}) async {
    final _variables = <String, dynamic>{
      'first': ?first,
      if (roles != null)
        'roles': roles
            .map(
              (v0) => switch (v0) {
                Role.admin => 'ADMIN',
                Role.member => 'MEMBER',
              },
            )
            .toList(),
    };
    final _result = await GqlRuntime.execute(
      _dio,
      baseUrl: baseUrl,
      document: listUsersDocument,
      operationName: 'ListUsers',
      operationType: 'query',
      variables: _variables,
    );
    return _result.unwrap(
      'users',
      (json) => (json as List)
          .map((v0) => User.fromJson(v0 as Map<String, dynamic>))
          .toList(),
      nullable: false,
      errorLogger: errorLogger,
      operationName: 'ListUsers',
      operationType: 'query',
    );
  }

  @override
  Future<GqlResponse<User>> getUserResponse(String id) async {
    final _variables = <String, dynamic>{'id': id};
    final _result = await GqlRuntime.execute(
      _dio,
      baseUrl: baseUrl,
      document: getUserResponseDocument,
      operationName: 'UserWithErrors',
      operationType: 'query',
      variables: _variables,
    );
    return _result.toResponse(
      'user',
      (json) => User.fromJson(json as Map<String, dynamic>),
      errorLogger: errorLogger,
      operationName: 'UserWithErrors',
      operationType: 'query',
    );
  }

  @override
  Future<User> updateUser(
    String id,
    UpdateUserInput input, {
    String? traceId,
    CancelToken? cancelToken,
  }) async {
    final _variables = <String, dynamic>{'id': id, 'input': input.toJson()};
    final _headers = <String, dynamic>{
      'X-Client': 'example',
      'X-Trace-Id': ?traceId,
    };
    final _extra = <String, Object?>{'auth': true};
    final _result = await GqlRuntime.execute(
      _dio,
      baseUrl: baseUrl,
      document: updateUserDocument,
      operationName: 'UpdateUser',
      operationType: 'mutation',
      variables: _variables,
      headers: _headers,
      extra: _extra,
      cancelToken: cancelToken,
    );
    return _result.unwrap(
      'updateUser',
      (json) => User.fromJson(json as Map<String, dynamic>),
      nullable: false,
      errorLogger: errorLogger,
      operationName: 'UpdateUser',
      operationType: 'mutation',
    );
  }

  @override
  Future<void> deleteUser(String id) async {
    final _variables = <String, dynamic>{'id': id};
    final _result = await GqlRuntime.execute(
      _dio,
      baseUrl: baseUrl,
      document: deleteUserDocument,
      operationName: 'DeleteUser',
      operationType: 'mutation',
      variables: _variables,
    );
    _result.ensureNoErrors();
  }

  @override
  Future<bool> deletePost(String id) async {
    final _variables = <String, dynamic>{'id': id};
    final _result = await GqlRuntime.execute(
      _dio,
      baseUrl: baseUrl,
      document: deletePostDocument,
      operationName: 'DeletePost',
      operationType: 'mutation',
      variables: _variables,
    );
    return _result.unwrap(
      'deletePost',
      (json) => json as bool,
      nullable: false,
      errorLogger: errorLogger,
      operationName: 'DeletePost',
      operationType: 'mutation',
    );
  }

  @override
  Future<Post> createPost(
    CreatePostInput input, {
    ProgressCallback? onProgress,
  }) async {
    final _variables = <String, dynamic>{'input': input.toJson()};
    final _result = await GqlRuntime.execute(
      _dio,
      baseUrl: baseUrl,
      document: createPostDocument,
      operationName: 'CreatePost',
      operationType: 'mutation',
      variables: _variables,
      onSendProgress: onProgress,
    );
    return _result.unwrap(
      'createPost',
      (json) => Post.fromJson(json as Map<String, dynamic>),
      nullable: false,
      errorLogger: errorLogger,
      operationName: 'CreatePost',
      operationType: 'mutation',
    );
  }

  @override
  Future<User> uploadAvatar(String userId, GqlUpload file) async {
    final _variables = <String, dynamic>{'userId': userId, 'file': file};
    final _result = await GqlRuntime.execute(
      _dio,
      baseUrl: baseUrl,
      document: uploadAvatarDocument,
      operationName: 'UploadAvatar',
      operationType: 'mutation',
      variables: _variables,
    );
    return _result.unwrap(
      'uploadAvatar',
      (json) => User.fromJson(json as Map<String, dynamic>),
      nullable: false,
      errorLogger: errorLogger,
      operationName: 'UploadAvatar',
      operationType: 'mutation',
    );
  }

  @override
  Future<Dashboard> dashboard(String id, {int? first}) async {
    final _variables = <String, dynamic>{'id': id, 'first': ?first};
    final _result = await GqlRuntime.execute(
      _dio,
      baseUrl: baseUrl,
      document: dashboardDocument,
      operationName: 'Dashboard',
      operationType: 'query',
      variables: _variables,
    );
    return _result.unwrap(
      null,
      (json) => Dashboard.fromJson(json as Map<String, dynamic>),
      nullable: false,
      errorLogger: errorLogger,
      operationName: 'Dashboard',
      operationType: 'query',
    );
  }

  @override
  Future<RenameAndDelete> renameAndDeletePost(
    String userId,
    UpdateUserInput input,
    String postId,
  ) async {
    final _variables = <String, dynamic>{
      'userId': userId,
      'input': input.toJson(),
      'postId': postId,
    };
    final _result = await GqlRuntime.execute(
      _dio,
      baseUrl: baseUrl,
      document: renameAndDeletePostDocument,
      operationName: 'RenameAndDeletePost',
      operationType: 'mutation',
      variables: _variables,
    );
    return _result.unwrap(
      null,
      (json) => RenameAndDelete.fromJson(json as Map<String, dynamic>),
      nullable: false,
      errorLogger: errorLogger,
      operationName: 'RenameAndDeletePost',
      operationType: 'mutation',
    );
  }

  @override
  Future<User> me() async {
    final _variables = <String, dynamic>{};
    final _result = await GqlRuntime.execute(
      _dio,
      baseUrl: baseUrl,
      document: meDocument,
      operationName: 'Me',
      operationType: 'query',
      variables: _variables,
    );
    return _result.unwrap(
      'me',
      (json) => User.fromJson(json as Map<String, dynamic>),
      nullable: false,
      errorLogger: errorLogger,
      operationName: 'Me',
      operationType: 'query',
    );
  }

  @override
  Future<List<User>> search(String term) async {
    final _variables = <String, dynamic>{'term': term};
    final _result = await GqlRuntime.execute(
      _dio,
      baseUrl: baseUrl,
      document: searchDocument,
      operationName: 'Search',
      operationType: 'query',
      variables: _variables,
    );
    return _result.unwrap(
      'users',
      (json) => (json as List)
          .map((v0) => User.fromJson(v0 as Map<String, dynamic>))
          .toList(),
      nullable: false,
      errorLogger: errorLogger,
      operationName: 'Search',
      operationType: 'query',
    );
  }
}
