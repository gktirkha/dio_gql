# dio_graphql example

A typed GraphQL API from freezed models: queries, a mutation with headers,
errors kept as data, and a file upload. The queries are generated from the
models by
[dio_graphql_generator](https://pub.dev/packages/dio_graphql_generator).

The full, tested version is the
[example package](https://github.com/gktirkha/dio_gql/tree/master/example).

## pubspec.yaml

```yaml
dependencies:
  dio: ^5.11.1
  dio_graphql: ^1.2.1
  freezed_annotation: ^3.1.0
  json_annotation: ^4.12.0

dev_dependencies:
  build_runner: ^2.17.1
  dio_graphql_generator: ^1.2.1
  freezed: ^4.0.3
  json_serializable: ^6.15.2
```

## Models

```dart
// lib/models.dart
import 'package:freezed_annotation/freezed_annotation.dart';

part 'models.freezed.dart';
part 'models.g.dart';

enum Role {
  @JsonValue('ADMIN')
  admin,
  @JsonValue('MEMBER')
  member,
}

@freezed
abstract class User with _$User {
  const factory User({
    required String id,
    required String name,
    String? email,
    @JsonKey(name: 'avatar_url') String? avatarUrl,
    required Role role,
  }) = _User;

  factory User.fromJson(Map<String, dynamic> json) => _$UserFromJson(json);
}

@freezed
abstract class UpdateUserInput with _$UpdateUserInput {
  const factory UpdateUserInput({String? name, Role? role}) = _UpdateUserInput;

  factory UpdateUserInput.fromJson(Map<String, dynamic> json) =>
      _$UpdateUserInputFromJson(json);
}
```

## API

```dart
// lib/user_api.dart
import 'package:dio/dio.dart';
import 'package:dio_graphql/dio_graphql.dart';

import 'models.dart';

part 'user_api.g.dart';

@GraphQLApi(baseUrl: 'https://api.example.com/graphql')
abstract class UserApi {
  factory UserApi(Dio dio, {String? baseUrl}) = _UserApi;

  @Query('user')
  Future<User> getUser(@Arg(type: 'ID!') String id);

  @Query('users')
  Future<List<User>> listUsers({int? first, List<Role>? roles});

  @Query('user', name: 'UserWithErrors')
  Future<GqlResponse<User>> getUserResponse(@Arg(type: 'ID!') String id);

  @Mutation('updateUser')
  Future<User> updateUser(
    @Arg(type: 'ID!') String id,
    UpdateUserInput input, {
    @Header('X-Trace-Id') String? traceId,
  });

  @Mutation('uploadAvatar')
  Future<User> uploadAvatar(@Arg(type: 'ID!') String userId, GqlUpload file);
}
```

Generate the code:

```bash
dart run build_runner build
```

`getUser` sends this query, built from `User`:

```graphql
query GetUser($id: ID!) {
  user(id: $id) {
    id
    name
    email
    avatar_url
    role
  }
}
```

## Usage

```dart
import 'package:dio/dio.dart';
import 'package:dio_graphql/dio_graphql.dart';

import 'models.dart';
import 'user_api.dart';

Future<void> main() async {
  // Your own Dio, with your own interceptors.
  final dio = Dio(BaseOptions(headers: {'Authorization': 'Bearer token'}));
  final api = UserApi(dio);

  // Throws GraphQLException if the response has errors.
  try {
    final user = await api.getUser('42');
    print('${user.name} (${user.role})');
  } on GraphQLException catch (e) {
    print('Failed: ${e.errors.map((err) => err.code ?? err.message)}');
  }

  // Keeps errors and partial data instead of throwing.
  final response = await api.getUserResponse('42');
  if (response.hasErrors) print(response.errors);
  print(response.data?.name);

  // Variables: null optional arguments are left out.
  final admins = await api.listUsers(first: 10, roles: [Role.admin]);
  print(admins.length);

  await api.updateUser(
    '42',
    const UpdateUserInput(name: 'Ada'),
    traceId: 'trace-1',
  );

  // Sent as a GraphQL multipart request.
  await api.uploadAvatar(
    '42',
    GqlUpload.fromBytes([0x89, 0x50, 0x4e, 0x47], filename: 'avatar.png'),
  );
}
```

## More

- Subscriptions, unions, fragments, pagination with `Pager`, hand-written
  documents and server conventions: the
  [cookbook](https://github.com/gktirkha/dio_gql/blob/master/docs/cookbook.md).
- Every feature, briefly: the
  [dio_graphql README](https://pub.dev/packages/dio_graphql).
