import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:dio_graphql/dio_graphql.dart';
import 'package:dio_graphql_example/models.dart';
import 'package:dio_graphql_example/user_api.dart';
import 'package:test/test.dart';

import 'fake_adapter.dart';

const _userJson = {
  'id': '1',
  'name': 'Ada',
  'email': null,
  'avatar_url': 'https://img/1.png',
  'role': 'ADMIN',
  'posts': [
    {
      'id': 'p1',
      'title': 'Hello',
      'created_at': '2026-01-02T03:04:05.000Z',
      'tags': ['a'],
    },
  ],
};

void main() {
  late FakeAdapter adapter;
  late Dio dio;
  late UserApi api;

  setUp(() {
    adapter = FakeAdapter({
      'data': {'user': _userJson},
    });
    dio = Dio()..httpClientAdapter = adapter;
    api = UserApi(dio);
  });

  Map<String, dynamic> sentJson() =>
      jsonDecode(adapter.bodies.single) as Map<String, dynamic>;

  test('query generated from freezed + json_serializable models', () async {
    final user = await api.getUser('1');

    final body = sentJson();
    expect(body['operationName'], 'GetUser');
    expect(body['variables'], {'id': '1'});
    expect(body['query'], '''
query GetUser(\$id: ID!) {
  user(id: \$id) {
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
}''');
    expect(
      adapter.requests.single.uri.toString(),
      'https://api.example.com/graphql',
    );

    expect(user.name, 'Ada');
    expect(user.role, Role.admin);
    expect(user.avatarUrl, 'https://img/1.png');
    expect(user.posts.single.createdAt, DateTime.utc(2026, 1, 2, 3, 4, 5));
  });

  test('@Query.roots fetches several root fields in one request', () async {
    adapter.body = {
      'data': {
        'user': _userJson,
        'users': [_userJson],
      },
    };
    final dashboard = await api.dashboard('1', first: 5);

    expect(dashboard.user.name, 'Ada');
    expect(dashboard.users.single.posts.single.id, 'p1');
    final body = sentJson();
    expect(body['operationName'], 'Dashboard');
    expect(body['variables'], {'id': '1', 'first': 5});
    final query = body['query'] as String;
    expect(query, startsWith(r'query Dashboard($id: ID!, $first: Int) {'));
    expect(query, contains(r'  user(id: $id) {'));
    expect(query, contains(r'  users(first: $first) {'));
  });

  test('@Mutation.roots runs several mutations in one request', () async {
    adapter.body = {
      'data': {'updateUser': _userJson, 'deletePost': true},
    };
    final result = await api.renameAndDeletePost(
      '1',
      const UpdateUserInput(name: 'Bea', role: Role.member),
      'p1',
    );

    expect(result.updateUser.name, 'Ada');
    expect(result.deletePost, isTrue);
    final body = sentJson();
    expect(body['operationName'], 'RenameAndDeletePost');
    expect(body['variables'], {
      'userId': '1',
      'input': {'name': 'Bea', 'role': 'MEMBER'},
      'postId': 'p1',
    });
    final query = body['query'] as String;
    expect(
      query,
      startsWith(
        r'mutation RenameAndDeletePost($userId: ID!, '
        r'$input: UpdateUserInput!, $postId: ID!) {',
      ),
    );
    expect(query, contains(r'  updateUser(id: $userId, input: $input) {'));
    expect(query, contains('  deletePost(id: \$postId)\n}'));
  });

  test('factory baseUrl overrides annotation baseUrl', () async {
    await UserApi(dio, baseUrl: 'https://other/gql').getUser('1');
    expect(adapter.requests.single.uri.toString(), 'https://other/gql');
  });

  test('nullable result returns null', () async {
    adapter.body = {
      'data': {'user': null},
    };
    expect(await api.findUser('x'), isNull);
  });

  test('non-nullable result with errors throws GraphQLException', () async {
    adapter.body = {
      'data': {'user': null},
      'errors': [
        {
          'message': 'Not found',
          'extensions': {'code': 'NOT_FOUND'},
        },
      ],
    };
    await expectLater(
      api.getUser('x'),
      throwsA(
        isA<GraphQLException>().having(
          (e) => e.errors.single.code,
          'code',
          'NOT_FOUND',
        ),
      ),
    );
  });

  test('GqlResponse keeps partial data and errors', () async {
    adapter.body = {
      'data': {'user': _userJson},
      'errors': [
        {'message': 'posts unavailable'},
      ],
    };
    final r = await api.getUserResponse('1');
    expect(r.data?.name, 'Ada');
    expect(r.errors.single.message, 'posts unavailable');
    expect(sentJson()['operationName'], 'UserWithErrors');
  });

  test('lists, optional variables and enum serialization', () async {
    adapter.body = {
      'data': {
        'users': [_userJson, _userJson],
      },
    };
    final users = await api.listUsers(roles: [Role.member]);
    expect(users, hasLength(2));
    expect(sentJson()['variables'], {
      'roles': ['MEMBER'],
    });
    expect(
      sentJson()['query'],
      startsWith(r'query ListUsers($first: Int, $roles: [Role!]) {'),
    );
  });

  test('mutation with input, headers, extra and cancel token', () async {
    adapter.body = {
      'data': {'updateUser': _userJson},
    };
    dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (o, h) {
          expect(o.extra['auth'], true);
          expect(o.extra[GqlExtra.operationType], 'mutation');
          h.next(o);
        },
      ),
    );
    await api.updateUser(
      '1',
      const UpdateUserInput(name: 'Bea', role: Role.member),
      traceId: 't-1',
      cancelToken: CancelToken(),
    );
    final req = adapter.requests.single;
    expect(req.headers['X-Client'], 'example');
    expect(req.headers['X-Trace-Id'], 't-1');
    expect(sentJson()['variables'], {
      'id': '1',
      'input': {'name': 'Bea', 'role': 'MEMBER'},
    });
  });

  test('void and scalar mutations', () async {
    adapter.body = {
      'data': {'deleteUser': true},
    };
    await api.deleteUser('1');
    expect(sentJson()['query'], contains('deleteUser(id: \$id)\n}'));

    adapter.body = {
      'data': {'deletePost': true},
    };
    expect(await api.deletePost('p1'), isTrue);
  });

  test('upload inside a freezed input class goes multipart', () async {
    adapter.body = {
      'data': {'createPost': (_userJson['posts']! as List).first},
    };
    final cover = GqlUpload.fromBytes([1, 2], filename: 'cover.png');
    final post = await api.createPost(
      CreatePostInput(
        title: 'Hi',
        cover: cover,
        images: [
          GqlUpload.fromBytes([3], filename: 'a.jpg'),
        ],
      ),
    );
    expect(post.title, 'Hello');

    final req = adapter.requests.single;
    expect(req.contentType, startsWith('multipart/form-data'));
    expect(req.headers['Apollo-Require-Preflight'], 'true');
    final body = adapter.bodies.single;
    final map = RegExp(r'name="map"\r\n\r\n(.*?)\r\n').firstMatch(body)!;
    expect(jsonDecode(map.group(1)!), {
      '0': ['variables.input.images.0'],
      '1': ['variables.input.cover'],
    });
    expect(body, contains('filename="cover.png"'));
    expect(sentJson, throwsA(anything), reason: 'body is multipart, not JSON');
  });

  test('upload as a direct variable uses the Upload scalar', () async {
    adapter.body = {
      'data': {'uploadAvatar': _userJson},
    };
    await api.uploadAvatar('1', GqlUpload.fromBytes([1], filename: 'me.png'));
    expect(
      adapter.bodies.single,
      contains(r'mutation UploadAvatar($userId: ID!, $file: Upload!)'),
    );
  });

  test('hand-written document unwraps the aliased root field', () async {
    adapter.body = {
      'data': {'me': _userJson},
    };
    final me = await api.me();
    expect(me.id, '1');
    expect(sentJson()['operationName'], 'Me');
  });

  test('.graphql file with fragments and two root fields', () async {
    adapter.body = {
      'data': {
        'users': [_userJson],
        'total': 1,
      },
    };
    final users = await api.search('ada');
    expect(users.single.name, 'Ada');
    final body = sentJson();
    expect(body['operationName'], 'Search');
    expect(body['query'], contains('fragment UserFields on User'));
    expect(body['variables'], {'term': 'ada'});
  });
}
