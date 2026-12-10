import 'package:dio/dio.dart';
import 'package:dio_graphql/dio_graphql.dart';

import 'models.dart';

part 'user_api.g.dart';

@GraphQLApi(baseUrl: 'https://api.example.com/graphql')
abstract class UserApi {
  factory UserApi(Dio dio, {String? baseUrl}) = _UserApi;

  @Query('user')
  Future<User> getUser(@Arg(type: 'ID') String id);

  @Query('user')
  Future<User?> findUser(@Arg(type: 'ID') String id);

  @Query('users')
  Future<List<User>> listUsers({int? first, List<Role>? roles});

  @Query('user', name: 'UserWithErrors')
  Future<GqlResponse<User>> getUserResponse(@Arg(type: 'ID') String id);

  @Mutation('updateUser')
  @StaticHeaders({'X-Client': 'example'})
  @Extra({'auth': true})
  Future<User> updateUser(
    @Arg(type: 'ID') String id,
    UpdateUserInput input, {
    @Header('X-Trace-Id') String? traceId,
    @CancelRequest() CancelToken? cancelToken,
  });

  @Mutation('deleteUser')
  Future<void> deleteUser(@Arg(type: 'ID') String id);

  @Mutation('deletePost')
  Future<bool> deletePost(@Arg(type: 'ID') String id);

  @Mutation('createPost')
  Future<Post> createPost(
    CreatePostInput input, {
    @SendProgress() ProgressCallback? onProgress,
  });

  @Mutation('uploadAvatar')
  Future<User> uploadAvatar(@Arg(type: 'ID') String userId, GqlUpload file);

  /// Two root fields in one request: `user(id:)` and `users(first:)`.
  /// `@Arg(path:)` picks the root field; a parameter without one goes to
  /// every root field.
  @Query.roots()
  Future<Dashboard> dashboard(
    @Arg(path: 'user', type: 'ID') String id, {
    @Arg(path: 'users') int? first,
  });

  /// Two mutations in one request: `updateUser` then `deletePost`. Both
  /// take an `id`, so `@Arg(path:, name: 'id')` gives each its own
  /// variable.
  @Mutation.roots()
  Future<RenameAndDelete> renameAndDeletePost(
    @Arg(path: 'updateUser', name: 'id', type: 'ID') String userId,
    @Arg(path: 'updateUser') UpdateUserInput input,
    @Arg(path: 'deletePost', name: 'id', type: 'ID') String postId,
  );

  @Query.document(r'''
    query Me {
      me: viewer { id name role }
    }
  ''')
  Future<User> me();

  @Query.file('lib/graphql/search.graphql', field: 'users')
  Future<List<User>> search(String term);
}
