import 'package:build/build.dart';
import 'package:build_test/build_test.dart';
import 'package:dio_graphql_generator/builder.dart';
import 'package:dio_graphql_generator/src/graphql_api_generator.dart';
import 'package:test/test.dart';

const _header = '''
import 'package:dio/dio.dart';
import 'package:dio_graphql/dio_graphql.dart';

part 'api.g.dart';
''';

const _models = '''
class Tag {
  Tag(this.name);
  factory Tag.fromJson(Map<String, dynamic> json) => Tag(json['name'] as String);
  final String name;
}

class Item {
  Item(this.id, this.tags, this.parent);
  factory Item.fromJson(Map<String, dynamic> json) => throw UnimplementedError();
  final String id;
  final List<Tag> tags;
  final Item? parent;
}
''';

/// Runs the builder on [api] and returns the generated part, or the errors.
Future<({String? output, List<String> errors})> generate(
  String api, {
  Map<String, Object> config = const {},
  String prefix = '',
}) async {
  final errors = <String>[];
  final readerWriter = TestReaderWriter(rootPackage: 'a');
  await readerWriter.testing.loadIsolateSources();
  final result = await testBuilder(
    dioGraphqlBuilder(BuilderOptions(config)),
    {'a|lib/api.dart': '$prefix$_header\n$_models\n$api'},
    rootPackage: 'a',
    readerWriter: readerWriter,
    flattenOutput: true,
    onLog: (log) {
      if (log.level.value >= 1000) errors.add(log.message);
    },
  );
  final id = AssetId('a', 'lib/api.dio_graphql.g.part');
  final output = result.outputs.contains(id)
      ? result.readerWriter.testing.readString(id)
      : null;
  return (output: output, errors: errors);
}

void main() {
  callAdapterTests();
  parseRunnerTests();
  parseFunctionTests();
  argTypeTests();
  test(
    'generates selection from plain json_serializable-style classes',
    () async {
      final r = await generate('''
@GraphQLApi()
abstract class Api {
  factory Api(Dio dio, {String? baseUrl}) = _Api;

  @Query('tags')
  Future<List<Tag>> tags({int? first});
}
''');
      expect(r.errors, isEmpty);
      expect(
        r.output,
        contains(r'''
query Tags($first: Int) {
  tags(first: $first) {
    name
  }
}'''),
      );
      expect(r.output, contains("'first': ?first"));
    },
  );

  test('upload_scalar option renames the Upload type', () async {
    final r = await generate(
      '''
@GraphQLApi()
abstract class Api {
  factory Api(Dio dio) = _Api;

  @Mutation('upload')
  Future<bool> upload(GqlUpload file);
}
''',
      config: {'upload_scalar': 'File'},
    );
    expect(r.errors, isEmpty);
    expect(r.output, contains(r'mutation Upload($file: File!)'));
  });

  group('v0.2 selections', () {
    test('field args, alias, ignore, include and nested path args', () async {
      final r = await generate('''
class Post {
  Post();
  factory Post.fromJson(Map<String, dynamic> json) => Post();
  final String id = '';
}

class Profile {
  Profile();
  factory Profile.fromJson(Map<String, dynamic> json) => Profile();
  final String id = '';
  @GqlAlias('avatar')
  @GqlArgs({'size': 64, 'format': GqlEnum('WEBP'), 'tags': ['a'], 'q': GqlVar('q')})
  final String? smallAvatar = null;
  @GqlIgnore()
  final bool? selected = null;
  @GqlInclude('withPosts')
  final List<Post>? posts = null;
}

@GraphQLApi()
abstract class Api {
  factory Api(Dio dio) = _Api;

  @Query('profile')
  Future<Profile> profile(
    @Arg(type: 'ID!') String id,
    String q,
    bool withPosts,
    @Arg(path: 'posts', name: 'first') int postLimit,
  );
}
''');
      expect(r.errors, isEmpty);
      expect(
        r.output,
        contains(r'''
query Profile($id: ID!, $q: String!, $withPosts: Boolean!, $postLimit: Int!) {
  profile(id: $id) {
    id
    smallAvatar: avatar(size: 64, format: WEBP, tags: ["a"], q: $q)
    posts(first: $postLimit) @include(if: $withPosts) {
      id
    }
  }
}'''),
      );
    });

    test('named fragments inside own generic Relay models', () async {
      final r = await generate('''
@GqlFragment(name: 'UserParts', on: 'User')
class Person {
  Person();
  factory Person.fromJson(Map<String, dynamic> json) => Person();
  final String id = '';
}

class PageInfo {
  PageInfo(this.hasNextPage, this.endCursor);
  factory PageInfo.fromJson(Map<String, dynamic> json) =>
      throw UnimplementedError();
  final bool hasNextPage;
  final String? endCursor;
}

class Edge<T> {
  Edge(this.cursor, this.node);
  factory Edge.fromJson(
    Map<String, dynamic> json,
    T Function(Object? json) fromJsonT,
  ) => throw UnimplementedError();
  final String cursor;
  final T node;
}

class Connection<T> {
  Connection(this.edges, this.pageInfo);
  factory Connection.fromJson(
    Map<String, dynamic> json,
    T Function(Object? json) fromJsonT,
  ) => throw UnimplementedError();
  final List<Edge<T>> edges;
  final PageInfo pageInfo;
}

@GraphQLApi()
abstract class Api {
  factory Api(Dio dio) = _Api;

  @Query('people')
  Future<Connection<Person>> people({int? first, String? after});
}
''');
      expect(r.errors, isEmpty);
      expect(
        r.output,
        contains(r'''
query People($first: Int, $after: String) {
  people(first: $first, after: $after) {
    edges {
      cursor
      node {
        ...UserParts
      }
    }
    pageInfo {
      hasNextPage
      endCursor
    }
  }
}

fragment UserParts on User {
  id
}'''),
      );
      expect(
        r.output!.replaceAll(RegExp(r'\s+'), ' '),
        contains(
          'Connection<Person>.fromJson( json as Map<String, dynamic>, '
          '(v0) => Person.fromJson(v0 as Map<String, dynamic>), )',
        ),
      );
    });

    test('GqlRecursion limits recursive models', () async {
      final r = await generate('''
class Node {
  Node();
  factory Node.fromJson(Map<String, dynamic> json) => Node();
  final String id = '';
  @GqlRecursion(maxDepth: 1)
  final Node? parent = null;
}

@GraphQLApi()
abstract class Api {
  factory Api(Dio dio) = _Api;
  @Query('node')
  Future<Node> node();
}
''');
      expect(r.errors, isEmpty);
      expect(
        r.output,
        contains('''
  node {
    id
    parent {
      id
    }
  }'''),
      );
    });

    test('custom scalars option maps variable types', () async {
      final r = await generate(
        '''
@GraphQLApi()
abstract class Api {
  factory Api(Dio dio) = _Api;
  @Query('tags')
  Future<List<Tag>> tags(DateTime since, Map<String, dynamic>? filter);
}
''',
        config: {
          'scalars': {'DateTime': 'DateTime', 'Map': 'JSON'},
        },
      );
      expect(r.errors, isEmpty);
      expect(
        r.output,
        contains(r'query Tags($since: DateTime!, $filter: JSON)'),
      );
      expect(r.output, contains("'since': since.toIso8601String()"));
    });

    test('subscriptions return mapped streams', () async {
      final r = await generate('''
@GraphQLApi()
abstract class Api {
  factory Api(Dio dio, {SubscriptionTransport? subscriptionTransport}) = _Api;
  @Subscription('tagAdded')
  Stream<Tag> tagAdded(String room);
}
''');
      expect(r.errors, isEmpty);
      expect(r.output, contains(r'subscription TagAdded($room: String!)'));
      expect(
        r.output,
        contains('SubscriptionTransport? subscriptionTransport;'),
      );
      expect(r.output, contains('return GqlRuntime.subscribe('));
      expect(
        r.output,
        isNot(contains('Stream<Tag> tagAdded(String room) async')),
      );
    });
  });

  group('null-aware map entries', () {
    const api = '''
@GraphQLApi()
abstract class Api {
  factory Api(Dio dio, {String? baseUrl}) = _Api;

  @Query('tags')
  Future<List<Tag>> tags({
    int? first,
    @Arg(type: 'DateTime') DateTime? since,
    @Header('X-Trace') String? trace,
  });
}
''';

    test('Dart 3.10 and newer use null-aware entries', () async {
      final r = await generate(api);
      expect(r.errors, isEmpty);
      final out = r.output!;
      expect(out, contains("'first': ?first,"));
      expect(out, contains("'X-Trace': ?trace"));
      // A converted value cannot be null-aware.
      expect(
        out,
        contains("if (since != null) 'since': since.toIso8601String()"),
      );
      expect(
        out,
        contains(
          '// ignore_for_file: no_leading_underscores_for_local_identifiers, '
          'unused_element_parameter\n',
        ),
      );
      expect(out, isNot(contains('use_null_aware_elements')));
    });

    test('older language versions keep if entries', () async {
      final r = await generate(api, prefix: '// @dart=3.9\n');
      expect(r.errors, isEmpty);
      final out = r.output!;
      expect(out, contains("if (first != null) 'first': first,"));
      expect(out, contains("if (trace != null) 'X-Trace': trace"));
      expect(out, isNot(contains('?first')));
      expect(
        out,
        contains(
          '// ignore_for_file: no_leading_underscores_for_local_identifiers, '
          'unused_element_parameter, use_null_aware_elements',
        ),
      );
    });
  });

  group('generic models', () {
    const page = '''
class Page<T> {
  Page(this.totalCount, this.results);
  factory Page.fromJson(
    Map<String, dynamic> json,
    T Function(Object? json) fromJsonT,
  ) => throw UnimplementedError();
  final int totalCount;
  final List<T> results;
}

class Range<T> {
  Range(this.from, this.to);
  factory Range.fromJson(Map<String, dynamic> json) =>
      throw UnimplementedError();
  final T from;
  final T to;
  Map<String, dynamic> toJson(Object? Function(T value) toJsonT) =>
      throw UnimplementedError();
}
''';

    test('fromJson gets a converter per type argument', () async {
      final r = await generate('''
$page
@GraphQLApi()
abstract class Api {
  factory Api(Dio dio, {String? baseUrl}) = _Api;

  @Query('tags')
  Future<Page<Tag>> tags({int? limit, int? offset});

  @Query('counts')
  Future<Page<int>?> counts();
}
''');
      expect(r.errors, isEmpty);
      final out = r.output!;
      expect(
        out,
        contains(r'''
query Tags($limit: Int, $offset: Int) {
  tags(limit: $limit, offset: $offset) {
    totalCount
    results {
      name
    }
  }
}'''),
      );
      // Collapse the formatter's line breaks.
      final flat = out.replaceAll(RegExp(r'\s+'), ' ');
      expect(
        flat,
        contains(
          'Page<Tag>.fromJson( json as Map<String, dynamic>, '
          '(v0) => Tag.fromJson(v0 as Map<String, dynamic>), )',
        ),
      );
      expect(
        flat,
        contains(
          'Page<int>.fromJson( json as Map<String, dynamic>, '
          '(v0) => (v0 as num).toInt(), )',
        ),
      );
    });

    test('toJson gets a converter per type argument', () async {
      final r = await generate('''
$page
@GraphQLApi()
abstract class Api {
  factory Api(Dio dio, {String? baseUrl}) = _Api;

  @Query('tags')
  Future<List<Tag>> tags(@Arg(type: 'DateRange!') Range<DateTime> range);
}
''');
      expect(r.errors, isEmpty);
      expect(
        r.output,
        contains("'range': range.toJson((v0) => v0.toIso8601String())"),
      );
    });

    test(
      'a generic model with other type arguments is not recursion',
      () async {
        const models = '''
class Box<T> {
  Box(this.items);
  factory Box.fromJson(
    Map<String, dynamic> json,
    T Function(Object? json) fromJsonT,
  ) => throw UnimplementedError();
  final List<T> items;
}

class Shelf {
  Shelf(this.id, this.tags);
  factory Shelf.fromJson(Map<String, dynamic> json) =>
      throw UnimplementedError();
  final String id;
  final Box<Tag> tags;
}

class Loop {
  Loop(this.id, this.next);
  factory Loop.fromJson(Map<String, dynamic> json) =>
      throw UnimplementedError();
  final String id;
  final Box<Loop> next;
}
''';
        final ok = await generate('''
$models
@GraphQLApi()
abstract class Api {
  factory Api(Dio dio, {String? baseUrl}) = _Api;

  @Query('shelves')
  Future<Box<Shelf>> shelves();
}
''');
        expect(ok.errors, isEmpty);
        expect(
          ok.output,
          contains('''
  shelves {
    items {
      id
      tags {
        items {
          name
        }
      }
    }
  }'''),
        );

        final loop = await generate('''
$models
@GraphQLApi()
abstract class Api {
  factory Api(Dio dio, {String? baseUrl}) = _Api;

  @Query('loops')
  Future<Box<Loop>> loops();
}
''');
        expect(loop.errors.join(), contains('Recursive model'));
      },
    );

    test('fromJson converters must match the type arguments', () async {
      final r = await generate('''
class Pair<A> {
  Pair(this.a);
  factory Pair.fromJson(
    Map<String, dynamic> json,
    A Function(Object? json) fromJsonA,
    A Function(Object? json) fromJsonB,
  ) => throw UnimplementedError();
  final A a;
}

@GraphQLApi()
abstract class Api {
  factory Api(Dio dio, {String? baseUrl}) = _Api;

  @Query('pair')
  Future<Pair<Tag>> pair();
}
''');
      expect(r.errors.join(), contains('takes 2 converter(s)'));
    });
  });

  group('keys', () {
    test('API keys apply to every operation; an operation overrides', () async {
      final r = await generate('''
@GraphQLApi(keys: GqlKeys(data: 'result', errors: 'problems'))
abstract class Api {
  factory Api(Dio dio, {String? baseUrl, SubscriptionTransport? subscriptionTransport}) = _Api;

  @Query('tags')
  Future<List<Tag>> tags();

  @Mutation('tag', keys: GqlKeys(variables: 'input'))
  Future<Tag> tag(String name);

  @Subscription('tagAdded')
  Stream<Tag> tagAdded();
}
''');
      expect(r.errors, isEmpty);
      final out = r.output!;
      // tags and tagAdded use the API keys; tag uses its own.
      expect(
        "keys: const GqlKeys(data: 'result', errors: 'problems'),"
            .allMatches(out)
            .length,
        2,
      );
      expect(out, contains("keys: const GqlKeys(variables: 'input'),"));
    });

    test('the error code key is passed on', () async {
      final r = await generate('''
@GraphQLApi(keys: GqlKeys(errorCode: 'type'))
abstract class Api {
  factory Api(Dio dio, {String? baseUrl}) = _Api;

  @Query('tags')
  Future<List<Tag>> tags();
}
''');
      expect(r.errors, isEmpty);
      expect(r.output, contains("keys: const GqlKeys(errorCode: 'type'),"));
    });

    test('multipart names are passed on', () async {
      final r = await generate('''
@GraphQLApi(keys: GqlKeys(map: 'files', filePrefix: r'\$', fileSuffix: '_f'))
abstract class Api {
  factory Api(Dio dio, {String? baseUrl}) = _Api;

  @Mutation('scan')
  Future<Tag> scan(GqlUpload file);
}
''');
      expect(r.errors, isEmpty);
      expect(
        r.output,
        contains(
          r"keys: const GqlKeys(map: 'files', filePrefix: '\$', fileSuffix: '_f'),",
        ),
      );
    });

    test('spec keys are left out', () async {
      final r = await generate('''
@GraphQLApi(keys: GqlKeys())
abstract class Api {
  factory Api(Dio dio, {String? baseUrl}) = _Api;

  @Query('tags', keys: GqlKeys(data: 'data'))
  Future<List<Tag>> tags();
}
''');
      expect(r.errors, isEmpty);
      expect(r.output, isNot(contains('keys:')));
    });
  });

  test('passes errorLogger and the operation to each parse', () async {
    final r = await generate('''
@GraphQLApi()
abstract class Api {
  factory Api(Dio dio, {String? baseUrl, ParseErrorLogger? errorLogger}) =
      _Api;

  @Query('tags')
  Future<List<Tag>> tags();

  @Mutation('tag')
  Future<GqlResponse<Tag>> tag(String name);
}
''');
    expect(r.errors, isEmpty);
    final out = r.output!;
    expect(out, contains('ParseErrorLogger? errorLogger;'));
    expect(out, contains('this.errorLogger'));
    expect(
      out,
      contains(
        'errorLogger: errorLogger,\n'
        "      operationName: 'Tags',\n"
        "      operationType: 'query',",
      ),
    );
    expect(
      out,
      contains(
        'errorLogger: errorLogger,\n'
        "      operationName: 'Tag',\n"
        "      operationType: 'mutation',",
      ),
    );
  });

  group('class-level @StaticHeaders and @Extra', () {
    test('apply to every method; the method wins on a key', () async {
      final r = await generate('''
@GraphQLApi()
@StaticHeaders({'X-Client': 'app', 'X-Mode': 'api'})
@Extra({'name': 'Hello', 'auth': true})
abstract class Api {
  factory Api(Dio dio, {String? baseUrl}) = _Api;

  @Query('tags')
  Future<List<Tag>> tags();

  @Query('tag')
  @StaticHeaders({'X-Mode': 'tag'})
  @Extra({'auth': false})
  Future<Tag> tag(@Arg(type: 'ID!') String id);
}
''');
      expect(r.errors, isEmpty);
      final out = r.output!;
      expect(
        out,
        contains("<String, dynamic>{'X-Client': 'app', 'X-Mode': 'api'}"),
      );
      expect(
        out,
        contains("<String, dynamic>{'X-Client': 'app', 'X-Mode': 'tag'}"),
      );
      expect(out, contains("<String, Object?>{'name': 'Hello', 'auth': true}"));
      expect(
        out,
        contains("<String, Object?>{'name': 'Hello', 'auth': false}"),
      );
    });
  });

  group('preflight headers', () {
    test(
      'custom headers are passed on; Apollo\'s default is left out',
      () async {
        final custom = await generate('''
@GraphQLApi(preflightHeaders: {'X-CSRF-Protection': '1'})
abstract class Api {
  factory Api(Dio dio, {String? baseUrl}) = _Api;

  @Mutation('scan')
  Future<Tag> scan(GqlUpload file);
}
''');
        expect(custom.errors, isEmpty);
        expect(
          custom.output,
          contains("preflightHeaders: const {'X-CSRF-Protection': '1'},"),
        );

        final apollo = await generate('''
@GraphQLApi(preflightHeaders: {'Apollo-Require-Preflight': 'true'})
abstract class Api {
  factory Api(Dio dio, {String? baseUrl}) = _Api;

  @Mutation('scan')
  Future<Tag> scan(GqlUpload file);
}
''');
        expect(apollo.output, isNot(contains('preflightHeaders')));
      },
    );
  });

  group('parameter converters', () {
    const converter = '''
class EpochConverter implements JsonConverter<DateTime, int> {
  const EpochConverter();
  @override
  DateTime fromJson(int json) => DateTime.fromMillisecondsSinceEpoch(json);
  @override
  int toJson(DateTime value) => value.millisecondsSinceEpoch;
}

const epoch = EpochConverter();
''';

    test('a JsonConverter sets the value and the variable type', () async {
      final r = await generate('''
$converter
@GraphQLApi()
abstract class Api {
  factory Api(Dio dio, {String? baseUrl}) = _Api;

  @Query('tags')
  Future<List<Tag>> tags(@EpochConverter() DateTime since, {@epoch DateTime? until});
}
''', prefix: "import 'package:json_annotation/json_annotation.dart';\n");
      expect(r.errors, isEmpty);
      final out = r.output!;
      expect(out, contains(r'query Tags($since: Int!, $until: Int)'));
      expect(out, contains("'since': const EpochConverter().toJson(since),"));
      expect(out, contains('epoch.toJson(until)'));
      expect(out, isNot(contains('toIso8601String')));
    });
  });

  group('content type', () {
    test(
      'API type applies to HTTP operations; an operation overrides',
      () async {
        final r = await generate('''
@GraphQLApi(contentType: GqlContentType.multipart)
abstract class Api {
  factory Api(Dio dio, {String? baseUrl, SubscriptionTransport? subscriptionTransport}) = _Api;

  @Query('tags')
  Future<List<Tag>> tags();

  @Mutation('tag', contentType: GqlContentType.text)
  Future<Tag> tag(String name);

  @Subscription('tagAdded')
  Stream<Tag> tagAdded();
}
''');
        expect(r.errors, isEmpty);
        final out = r.output!;
        expect("contentType: 'multipart/form-data',".allMatches(out).length, 1);
        expect(out, contains("contentType: 'text/plain',"));
      },
    );

    test('left out when unset', () async {
      final r = await generate('''
@GraphQLApi()
abstract class Api {
  factory Api(Dio dio, {String? baseUrl}) = _Api;

  @Mutation('scan')
  Future<Tag> scan(GqlUpload file);
}
''');
      expect(r.errors, isEmpty);
      expect(r.output, isNot(contains('contentType:')));
    });

    test('uploads with a non-multipart type fail the build', () async {
      final r = await generate('''
@GraphQLApi()
abstract class Api {
  factory Api(Dio dio, {String? baseUrl}) = _Api;

  @Mutation('scan', contentType: GqlContentType.json)
  Future<Tag> scan(GqlUpload file);
}
''');
      expect(
        r.errors.join('\n'),
        contains('File uploads need a multipart content type'),
      );
    });
  });

  group('method', () {
    test('API queryMethod applies to queries; a query overrides', () async {
      final r = await generate('''
@GraphQLApi(queryMethod: GqlMethod.get)
abstract class Api {
  factory Api(Dio dio, {String? baseUrl}) = _Api;

  @Query('tags')
  Future<List<Tag>> tags();

  @Query('tag', method: GqlMethod.post)
  Future<Tag> tag(String name);

  @Mutation('addTag')
  Future<Tag> addTag(String name);
}
''');
      expect(r.errors, isEmpty);
      // Only `tags`: `tag` overrides, and mutations always POST.
      expect('method: GqlMethod.get,'.allMatches(r.output!).length, 1);
    });

    test('a query can use GET on its own', () async {
      final r = await generate('''
@GraphQLApi()
abstract class Api {
  factory Api(Dio dio, {String? baseUrl}) = _Api;

  @Query.document('query Tags { tags { name } }', method: GqlMethod.get)
  Future<List<Tag>> tags();
}
''');
      expect(r.errors, isEmpty);
      expect(r.output, contains('method: GqlMethod.get,'));
    });

    test('POST is left out', () async {
      final r = await generate('''
@GraphQLApi(queryMethod: GqlMethod.post)
abstract class Api {
  factory Api(Dio dio, {String? baseUrl}) = _Api;

  @Query('tags')
  Future<List<Tag>> tags();
}
''');
      expect(r.errors, isEmpty);
      expect(r.output, isNot(contains('method:')));
    });

    test('GET with an upload fails the build', () async {
      final r = await generate('''
@GraphQLApi(queryMethod: GqlMethod.get)
abstract class Api {
  factory Api(Dio dio, {String? baseUrl}) = _Api;

  @Query('scan')
  Future<Tag> scan(GqlUpload file);
}
''');
      expect(
        r.errors.join('\n'),
        contains('File uploads need a body, but this GET request'),
      );
    });

    test('QUERY is emitted and allows uploads', () async {
      final r = await generate('''
@GraphQLApi(queryMethod: GqlMethod.query)
abstract class Api {
  factory Api(Dio dio, {String? baseUrl}) = _Api;

  @Query('scan')
  Future<Tag> scan(GqlUpload file);

  @Mutation('addTag')
  Future<Tag> addTag(String name);
}
''');
      expect(r.errors, isEmpty);
      expect('method: GqlMethod.query,'.allMatches(r.output!).length, 1);
    });

    test(
      'query_method build option is the default; annotations override',
      () async {
        const api = '''
@GraphQLApi()
abstract class Api {
  factory Api(Dio dio, {String? baseUrl}) = _Api;

  @Query('tags')
  Future<List<Tag>> tags();

  @Query('tag', method: GqlMethod.post)
  Future<Tag> tag(String name);

  @Mutation('addTag')
  Future<Tag> addTag(String name);
}
''';
        final r = await generate(api, config: {'query_method': 'query'});
        expect(r.errors, isEmpty);
        expect(r.output, isNot(contains('GqlMethod.post')));
        expect('method: GqlMethod.query,'.allMatches(r.output!).length, 1);

        final overridden = await generate(
          api.replaceFirst(
            '@GraphQLApi()',
            '@GraphQLApi(queryMethod: GqlMethod.get)',
          ),
          config: {'query_method': 'query'},
        );
        expect(overridden.output, isNot(contains('GqlMethod.query')));
        expect(
          'method: GqlMethod.get,'.allMatches(overridden.output!).length,
          1,
        );
      },
    );

    test('mutations: own method, then API, then build option', () async {
      const api = '''
@GraphQLApi(mutationMethod: GqlMethod.put)
abstract class Api {
  factory Api(Dio dio, {String? baseUrl}) = _Api;

  @Mutation('addTag')
  Future<Tag> addTag(String name);

  @Mutation('removeTag', method: GqlMethod.delete)
  Future<Tag> removeTag(String name);

  @Query('tags')
  Future<List<Tag>> tags();
}
''';
      final r = await generate(api, config: {'mutation_method': 'patch'});
      expect(r.errors, isEmpty);
      expect('method: GqlMethod.put,'.allMatches(r.output!).length, 1);
      expect('method: GqlMethod.delete,'.allMatches(r.output!).length, 1);
      expect(r.output, isNot(contains('GqlMethod.patch')));

      final fromOption = await generate(
        api.replaceFirst('(mutationMethod: GqlMethod.put)', '()'),
        config: {'mutation_method': 'patch'},
      );
      expect(fromOption.errors, isEmpty);
      expect(
        'method: GqlMethod.patch,'.allMatches(fromOption.output!).length,
        1,
      );
    });

    test('a mutation can use QUERY', () async {
      final r = await generate(
        '''
@GraphQLApi()
abstract class Api {
  factory Api(Dio dio, {String? baseUrl}) = _Api;

  @Mutation('addTag', method: GqlMethod.query)
  Future<Tag> addTag(String name);
}
''',
        config: {'mutation_method': 'put'},
      );
      expect(r.errors, isEmpty);
      expect(r.output, contains('method: GqlMethod.query,'));
      expect(
        GraphQLApiGenerator(const BuilderOptions({'mutation_method': 'query'}))
            .mutationMethod,
        'query',
      );
    });

    test('a mutation can use any method, GET included', () async {
      final r = await generate('''
@GraphQLApi()
abstract class Api {
  factory Api(Dio dio, {String? baseUrl}) = _Api;

  @Mutation('addTag', method: GqlMethod.get)
  Future<Tag> addTag(String name);
}
''');
      expect(r.errors, isEmpty);
      expect(r.output, contains('method: GqlMethod.get,'));
      expect(r.output, isNot(contains('inUrl:')));
    });

    test('inUrl: operation, then API, then build option', () async {
      const api = '''
@GraphQLApi(inUrl: false)
abstract class Api {
  factory Api(Dio dio, {String? baseUrl}) = _Api;

  @Query('scan', method: GqlMethod.get)
  Future<Tag> scan(GqlUpload file);

  @Query('tags', inUrl: true)
  Future<List<Tag>> tags();

  @Mutation('addTag')
  Future<Tag> addTag(String name);
}
''';
      final r = await generate(api, config: {'in_url': true});
      expect(r.errors, isEmpty);
      // `scan` and `addTag` follow the API; `tags` sets its own.
      expect('inUrl: false,'.allMatches(r.output!).length, 2);
      expect('inUrl: true,'.allMatches(r.output!).length, 1);

      final fromOption = await generate(
        api
            .replaceFirst('@GraphQLApi(inUrl: false)', '@GraphQLApi()')
            .replaceFirst('GqlUpload file', 'String name'),
        config: {'in_url': true},
      );
      expect(fromOption.errors, isEmpty);
      expect('inUrl: true,'.allMatches(fromOption.output!).length, 3);
    });

    test('an upload in the URL fails the build', () async {
      final r = await generate('''
@GraphQLApi()
abstract class Api {
  factory Api(Dio dio, {String? baseUrl}) = _Api;

  @Mutation('scan', inUrl: true)
  Future<Tag> scan(GqlUpload file);
}
''');
      expect(r.errors.join('\n'), contains('File uploads need a body'));
    });

    test('HEAD with an upload fails the build', () async {
      final r = await generate('''
@GraphQLApi()
abstract class Api {
  factory Api(Dio dio, {String? baseUrl}) = _Api;

  @Query('scan', method: GqlMethod.head)
  Future<Tag> scan(GqlUpload file);
}
''');
      expect(
        r.errors.join('\n'),
        contains('File uploads need a body, but this HEAD request'),
      );
    });

    test('mutation_method build option is validated', () {
      expect(
        () => GraphQLApiGenerator(
          const BuilderOptions({'mutation_method': 'fetch'}),
        ),
        throwsArgumentError,
      );
      expect(
        GraphQLApiGenerator(const BuilderOptions({'mutation_method': 'get'}))
            .mutationMethod,
        'get',
      );
      expect(
        GraphQLApiGenerator(const BuilderOptions({'mutation_method': 'DELETE'}))
            .mutationMethod,
        'delete',
      );
      expect(
        GraphQLApiGenerator(const BuilderOptions({'query_method': 'options'}))
            .queryMethod,
        'options',
      );
    });

    test('query_method build option is validated', () {
      expect(
        () => GraphQLApiGenerator(
          const BuilderOptions({'query_method': 'fetch'}),
        ),
        throwsArgumentError,
      );
      expect(
        GraphQLApiGenerator(const BuilderOptions({'query_method': 'GET'}))
            .queryMethod,
        'get',
      );
    });
  });

  group('build errors', () {
    Future<void> expectError(String api, String message) async {
      final r = await generate(api);
      expect(r.errors.join('\n'), contains(message));
    }

    test(
      'recursive model',
      () => expectError('''
@GraphQLApi()
abstract class Api {
  factory Api(Dio dio) = _Api;
  @Query('item')
  Future<Item> item();
}
''', 'Recursive model: item → Item → parent → Item'),
    );

    test(
      'model without fromJson',
      () => expectError('''
class NoJson { final String id = ''; }
@GraphQLApi()
abstract class Api {
  factory Api(Dio dio) = _Api;
  @Query('x')
  Future<NoJson> x();
}
''', '`NoJson` has no `fromJson` constructor'),
    );

    test(
      'Stream return type',
      () => expectError('''
@GraphQLApi()
abstract class Api {
  factory Api(Dio dio) = _Api;
  @Query('tags')
  Stream<Tag> tags();
}
''', 'Return type must be a Future'),
    );

    test(
      'variable type that cannot be inferred',
      () => expectError('''
@GraphQLApi()
abstract class Api {
  factory Api(Dio dio) = _Api;
  @Query('tags')
  Future<List<Tag>> tags(DateTime since);
}
''', "Cannot infer a GraphQL type for `DateTime`. Add @Arg(type: '...')"),
    );

    test(
      'missing annotation',
      () => expectError('''
@GraphQLApi()
abstract class Api {
  factory Api(Dio dio) = _Api;
  Future<List<Tag>> tags();
}
''', 'need @Query, @Mutation or @Subscription'),
    );

    test(
      'document type mismatch',
      () => expectError('''
@GraphQLApi()
abstract class Api {
  factory Api(Dio dio) = _Api;
  @Query.document('mutation M { tags { name } }')
  Future<List<Tag>> tags();
}
''', 'The document is a mutation'),
    );

    test(
      'undeclared document variable',
      () => expectError('''
@GraphQLApi()
abstract class Api {
  factory Api(Dio dio) = _Api;
  @Query.document('query Q { tags { name } }')
  Future<List<Tag>> tags(String q);
}
''', r'does not declare variable `$q`'),
    );

    test(
      'invalid document syntax',
      () => expectError('''
@GraphQLApi()
abstract class Api {
  factory Api(Dio dio) = _Api;
  @Query.document('query Q { tags { name }')
  Future<List<Tag>> tags();
}
''', 'Invalid GraphQL document'),
    );

    test(
      'ambiguous root field',
      () => expectError('''
@GraphQLApi()
abstract class Api {
  factory Api(Dio dio) = _Api;
  @Query.document('query Q { a { name } b { name } }')
  Future<Tag> tags();
}
''', 'Pass `field:`'),
    );
    test(
      'subscription must return a Stream',
      () => expectError('''
@GraphQLApi()
abstract class Api {
  factory Api(Dio dio) = _Api;
  @Subscription('tags')
  Future<Tag> tags();
}
''', '@Subscription methods must return a Stream'),
    );

    test(
      'subscription cannot use headers',
      () => expectError('''
@GraphQLApi()
abstract class Api {
  factory Api(Dio dio) = _Api;
  @Subscription('tags')
  Stream<Tag> tags(@Header('X') String x);
}
''', 'Subscriptions do not use Dio'),
    );

    test(
      'subscription cannot send uploads',
      () => expectError('''
@GraphQLApi()
abstract class Api {
  factory Api(Dio dio) = _Api;
  @Subscription('tags')
  Stream<Tag> tags(List<GqlUpload> files);
}
''', 'Subscriptions cannot send file uploads'),
    );

    test(
      'directive variable without parameter',
      () => expectError('''
class Box {
  Box();
  factory Box.fromJson(Map<String, dynamic> json) => Box();
  @GqlInclude('withTags')
  final List<Tag>? tags = null;
}
@GraphQLApi()
abstract class Api {
  factory Api(Dio dio) = _Api;
  @Query('box')
  Future<Box> box();
}
''', r'uses the variable `$withTags`'),
    );

    test(
      'ignored field must be nullable',
      () => expectError('''
class Box {
  Box(this.id);
  factory Box.fromJson(Map<String, dynamic> json) => Box('');
  @GqlIgnore()
  final String id;
}
@GraphQLApi()
abstract class Api {
  factory Api(Dio dio) = _Api;
  @Query('box')
  Future<Box> box();
}
''', 'must be nullable or have a default value'),
    );

    test(
      'unknown @Arg path',
      () => expectError('''
@GraphQLApi()
abstract class Api {
  factory Api(Dio dio) = _Api;
  @Query('tags')
  Future<List<Tag>> tags(@Arg(path: 'nope') int n);
}
''', 'no field `nope` in the selection'),
    );
  });
}

void callAdapterTests() {
  const adapters = '''
sealed class Result<T> {}
class Ok<T> extends Result<T> { Ok(this.value); final T value; }
class Err<T> extends Result<T> { Err(this.error); final Object error; }

class ResultAdapter<T> extends CallAdapter<Future<T>, Future<Result<T>>> {
  @override
  Future<Result<T>> adapt(Future<T> Function() call) async {
    try {
      return Ok(await call());
    } on Object catch (e) {
      return Err(e);
    }
  }
}

class Pair<A, B> {}
class PairAdapter<A, B> extends CallAdapter<Future<A>, Future<Pair<A, B>>> {
  @override
  Future<Pair<A, B>> adapt(Future<A> Function() call) => throw 0;
}

class StreamAdapter<T> extends CallAdapter<Stream<T>, Stream<Result<T>>> {
  @override
  Stream<Result<T>> adapt(Stream<T> Function() call) => throw 0;
}
''';

  group('call adapters', () {
    test('a method adapter wraps a private call method', () async {
      final r = await generate('''
$adapters
@GraphQLApi()
abstract class Api {
  factory Api(Dio dio, {String? baseUrl}) = _Api;

  @Query('tags')
  @UseCallAdapter(ResultAdapter)
  Future<Result<List<Tag>>> tags({int? first});
}
''');
      expect(r.errors, isEmpty);
      final out = r.output!;
      expect(out, contains('Future<Result<List<Tag>>> tags({int? first})'));
      expect(
        out,
        contains(
          'return ResultAdapter<List<Tag>>().adapt(() => _tagsCall(first: first));',
        ),
      );
      expect(out, contains('Future<List<Tag>> _tagsCall({int? first}) async'));
      // The document is still built from the unwrapped type.
      expect(out, contains('tags(first: \$first)'));
    });

    test('the API adapter applies where the return type fits', () async {
      final r = await generate('''
$adapters
@GraphQLApi(callAdapter: ResultAdapter)
abstract class Api {
  factory Api(Dio dio, {String? baseUrl}) = _Api;

  @Query('tag')
  Future<Result<Tag?>> tag(@Arg(type: 'ID!') String id);

  @Query('tags')
  Future<List<Tag>> tags();

  @Query('pairs')
  @UseCallAdapter(PairAdapter)
  Future<Pair<List<Tag>, int>> pairs();
}
''');
      expect(r.errors, isEmpty);
      final out = r.output!;
      expect(out, contains('ResultAdapter<Tag?>().adapt(() => _tagCall(id))'));
      expect(out, contains('Future<Tag?> _tagCall(String id) async'));
      expect(out, contains('Future<List<Tag>> tags() async'));
      expect(out, isNot(contains('_tagsCall')));
      expect(out, contains('PairAdapter<List<Tag>, int>().adapt('));
    });

    test('subscriptions adapt a Stream', () async {
      final r = await generate('''
$adapters
@GraphQLApi()
abstract class Api {
  factory Api(Dio dio, {SubscriptionTransport? subscriptionTransport}) = _Api;

  @Subscription('tagAdded')
  @UseCallAdapter(StreamAdapter)
  Stream<Result<Tag>> tagAdded();
}
''');
      expect(r.errors, isEmpty);
      expect(r.output, contains('Stream<Tag> _tagAddedCall()'));
      expect(
        r.output,
        contains('StreamAdapter<Tag>().adapt(() => _tagAddedCall())'),
      );
    });

    test('a method adapter that does not fit is a build error', () async {
      final r = await generate('''
$adapters
@GraphQLApi()
abstract class Api {
  factory Api(Dio dio, {String? baseUrl}) = _Api;

  @Query('tags')
  @UseCallAdapter(ResultAdapter)
  Future<List<Tag>> tags();
}
''');
      expect(
        r.errors.join(),
        contains("does not match ResultAdapter's adapted type"),
      );
    });

    test('an adapter that is not a CallAdapter is a build error', () async {
      final r = await generate('''
class NotAdapter<T> {}
@GraphQLApi()
abstract class Api {
  factory Api(Dio dio, {String? baseUrl}) = _Api;

  @Query('tags')
  @UseCallAdapter(NotAdapter)
  Future<List<Tag>> tags();
}
''');
      expect(r.errors.join(), contains('NotAdapter is not a CallAdapter'));
    });

    test('an adapter needing constructor arguments is a build error', () async {
      final r = await generate('''
class Needy<T> extends CallAdapter<Future<T>, Future<T>> {
  Needy(this.x);
  final int x;
  @override
  Future<T> adapt(Future<T> Function() call) => call();
}
@GraphQLApi()
abstract class Api {
  factory Api(Dio dio, {String? baseUrl}) = _Api;

  @Query('tags')
  @UseCallAdapter(Needy)
  Future<List<Tag>> tags();
}
''');
      expect(r.errors.join(), contains('without required parameters'));
    });
  });
}

void parseRunnerTests() {
  group('parseOnRunner', () {
    test('the operation wins over the API; parse is a static method', () async {
      final r = await generate('''
@GraphQLApi(parseOnRunner: true)
abstract class Api {
  factory Api(Dio dio, {GqlParseRunner? parseRunner}) = _Api;

  @Query('tags')
  Future<List<Tag>> tags();

  @Query('tag', parseOnRunner: false)
  Future<Tag?> tag(@Arg(type: 'ID!') String id);

  @Mutation('tag')
  Future<GqlResponse<Tag>> addTag(String name);

  @Mutation('clear')
  Future<void> clear();
}
''');
      expect(r.errors, isEmpty);
      final out = r.output!;
      expect(out, contains('GqlParseRunner? parseRunner;'));
      expect(out, contains('this.parseRunner'));
      expect(
        out,
        contains(
          "return _result.unwrapAsync(\n      'tags',\n      _parseTags,\n",
        ),
      );
      expect(out, contains('parseRunner: parseRunner,'));
      expect(
        out,
        contains('static List<Tag> _parseTags(Object? json) => (json as List)'),
      );
      expect(out, contains("return _result.toResponseAsync(\n      'tag',"));
      expect(out, contains('static Tag _parseAddTag(Object? json)'));
      // parseOnRunner: false stays in place.
      expect(out, isNot(contains('_parseTag(')));
      expect(out, contains("return _result.unwrap(\n      'tag',"));
      expect(out, isNot(contains('_parseClear')));
    });

    test('off by default; an operation can turn it on', () async {
      final r = await generate('''
@GraphQLApi()
abstract class Api {
  factory Api(Dio dio) = _Api;

  @Query.document('query Tags { tags { name } }', parseOnRunner: true)
  Future<List<Tag>> tags();

  @Query('tag')
  Future<Tag> tag(@Arg(type: 'ID!') String id);
}
''');
      expect(r.errors, isEmpty);
      final out = r.output!;
      expect(out, contains('_parseTags,'));
      expect(out, isNot(contains('_parseTag,')));
    });

    test('subscriptions parse each event on the runner', () async {
      final r = await generate('''
@GraphQLApi()
abstract class Api {
  factory Api(Dio dio, {SubscriptionTransport? subscriptionTransport}) =
      _Api;

  @Subscription('tagAdded', parseOnRunner: true)
  Stream<Tag> tagAdded();
}
''');
      expect(r.errors, isEmpty);
      final out = r.output!;
      expect(out, contains('.asyncMap('));
      expect(out, contains('_result.unwrapAsync('));
      expect(out, contains('static Tag _parseTagAdded(Object? json)'));
    });
  });
}

void parseFunctionTests() {
  const plain = '''
class Point {
  Point(this.x, this.y);
  final int x;
  final int y;
}
''';

  group('parse functions', () {
    test('deserializers replace fromJson; models need no fromJson', () async {
      final r = await generate('''
$plain
@Deserializer(Point)
Point readPoint(Map<String, dynamic> json) =>
    Point(json['x'] as int, json['y'] as int);

class Parsers {
  @ListDeserializer(Tag)
  static List<Tag> readTags(List<Map<String, dynamic>> json) =>
      [for (final j in json) Tag.fromJson(j)];
}

@GraphQLApi()
abstract class Api {
  factory Api(Dio dio) = _Api;

  @Query('point')
  Future<Point?> point();

  @Query('points')
  Future<List<Point>> points();

  @Query('tags')
  Future<List<Tag>> tags();

  @Query('maybeTags')
  Future<List<Tag?>> maybeTags();
}
''');
      expect(r.errors, isEmpty);
      final out = r.output!;
      expect(out, contains('point {\n    x\n    y\n  }'));
      expect(out, contains('readPoint(json as Map<String, dynamic>)'));
      expect(out, contains('readPoint(v0 as Map<String, dynamic>)'));
      expect(
        out,
        contains(
          'Parsers.readTags((json as List).cast<Map<String, dynamic>>())',
        ),
      );
      // A list of nullable items maps fromJson.
      expect(out, contains('v0 == null ? null : Tag.fromJson('));
    });

    test('serializers replace toJson for variables', () async {
      final r = await generate('''
$plain
@Serializer(Point)
Map<String, dynamic> writePoint(Point p) => {'x': p.x, 'y': p.y};

@ListSerializer(Point)
List<Object?> writePoints(List<Point> points) => [for (final p in points) writePoint(p)];

@GraphQLApi()
abstract class Api {
  factory Api(Dio dio) = _Api;

  @Mutation('move')
  Future<bool> move(Point to, Point? from, List<Point> path);
}
''');
      expect(r.errors, isEmpty);
      final out = r.output!;
      expect(out, contains(r'$to: Point!'));
      expect(out, contains(r'$path: [Point!]!'));
      expect(out, contains("'to': writePoint(to),"));
      expect(out, contains("if (from != null) 'from': writePoint(from),"));
      expect(out, contains("'path': writePoints(path),"));
    });

    test('functions from an imported library, with a prefix', () async {
      final readerWriter = TestReaderWriter(rootPackage: 'a');
      await readerWriter.testing.loadIsolateSources();
      final result = await testBuilder(
        dioGraphqlBuilder(const BuilderOptions({})),
        {
          'a|lib/parsers.dart': '''
import 'package:dio_graphql/dio_graphql.dart';
class Point {
  Point(this.x);
  final int x;
}
@Deserializer(Point)
Point readPoint(Object? json) => Point((json as Map)['x'] as int);
''',
          'a|lib/api.dart': '''
import 'package:dio/dio.dart';
import 'package:dio_graphql/dio_graphql.dart';
import 'parsers.dart' show Point;
import 'parsers.dart' as p;

part 'api.g.dart';

@GraphQLApi()
abstract class Api {
  factory Api(Dio dio) = _Api;

  @Query('point')
  Future<Point> point();
}
''',
        },
        rootPackage: 'a',
        readerWriter: readerWriter,
        flattenOutput: true,
      );
      final out = result.readerWriter.testing.readString(
        AssetId('a', 'lib/api.dio_graphql.g.part'),
      );
      expect(out, contains('(json) => p.readPoint(json)'));
    });

    for (final (name, source, message) in [
      (
        'two functions for one type',
        '''
@Deserializer(Tag)
Tag a(Map<String, dynamic> json) => Tag.fromJson(json);
@Deserializer(Tag)
Tag b(Map<String, dynamic> json) => Tag.fromJson(json);
''',
        'Two @Deserializer functions for `Tag`: `a` and `b`',
      ),
      (
        'wrong return type',
        '''
@Deserializer(Tag)
String a(Map<String, dynamic> json) => '';
''',
        '@Deserializer(Tag) function must return `Tag`',
      ),
      (
        'wrong parameter count',
        '''
@Serializer(Tag)
Object? a(Tag t, int x) => null;
''',
        'must take exactly one required positional parameter',
      ),
      (
        'list serializer taking one item',
        '''
@ListSerializer(Tag)
Object? a(Tag t) => null;
''',
        '@ListSerializer(Tag) function must take `List<Tag>`',
      ),
    ]) {
      test('build error: $name', () async {
        final r = await generate('''
$source
@GraphQLApi()
abstract class Api {
  factory Api(Dio dio) = _Api;

  @Query('tags')
  Future<List<Tag>> tags();
}
''');
        expect(r.errors.join('\n'), contains(message));
      });
    }
  });
}

void argTypeTests() {
  test('@Arg(type:) gets ! from the Dart type', () async {
    final r = await generate('''
@GraphQLApi()
abstract class Api {
  factory Api(Dio dio) = _Api;

  @Query('tags')
  Future<List<Tag>> tags(
    @Arg(type: 'ID') String id,
    @Arg(type: 'ID') String? parent,
    @Arg(type: '[ID]') List<String> ids,
    @Arg(type: '[ID]') List<String?>? maybe,
    @Arg(type: 'ID!') String? kept,
  );
}
''');
    expect(r.errors, isEmpty);
    expect(
      r.output,
      contains(
        r'query Tags($id: ID!, $parent: ID, $ids: [ID!]!, $maybe: [ID], '
        r'$kept: ID!)',
      ),
    );
  });

  test('@Arg(ignore: true) leaves the parameter out', () async {
    final r = await generate('''
@GraphQLApi()
abstract class Api {
  factory Api(Dio dio) = _Api;

  @Query('tags')
  Future<List<Tag>> tags(
    @Arg(type: 'ID') String id,
    @Arg(ignore: true) String localOnly,
    @Arg(ignore: true, name: 'bad name') int? other,
  );

  @Mutation('scan')
  Future<Tag> scan(@Arg(ignore: true) GqlUpload file);
}
''');
    expect(r.errors, isEmpty);
    final out = r.output!;
    expect(out, contains(r'query Tags($id: ID!)'));
    expect(out, contains(r'tags(id: $id)'));
    expect(out, contains("<String, dynamic>{'id': id}"));
    expect(out, contains('mutation Scan {'));
    expect(out, isNot(contains("'file'")));
  });

  test('@Arg(required:) sets the outer ! whatever the Dart type', () async {
    final r = await generate('''
class Shelf {
  Shelf(this.tags);
  factory Shelf.fromJson(Map<String, dynamic> json) => throw UnimplementedError();
  final List<Tag> tags;
}

@GraphQLApi()
abstract class Api {
  factory Api(Dio dio) = _Api;

  @Query('shelves')
  Future<List<Shelf>> shelves(
    @Arg(required: false) String q,
    @Arg(required: true) int? first,
    @Arg(type: 'ID!', required: false) String id,
    @Arg(type: '[ID]', required: false) List<String> ids,
    @Arg(required: false) List<String> names,
    @Arg(path: 'tags', name: 'first', required: false) int limit,
    @Arg(required: null) String plain,
    bool flag,
  );
}
''');
    expect(r.errors, isEmpty);
    final out = r.output!;
    expect(
      out,
      contains(
        r'query Shelves($q: String, $first: Int!, $id: ID, $ids: [ID!], '
        r'$names: [String!], $limit: Int, $plain: String!, $flag: Boolean!)',
      ),
    );
    expect(out, contains(r'tags(first: $limit)'));
    // The Dart type still decides how the value is sent: a non-nullable
    // parameter is always sent, a nullable one is left out when null.
    expect(out, contains("'q': q,"));
    expect(out, isNot(contains("'q': ?q")));
    expect(out, contains("'first': ?first"));
  });

  group('@Query.roots', () {
    const rootModels = '''
class HomeAndFlat {
  HomeAndFlat(this.home, this.flat, this.count);
  factory HomeAndFlat.fromJson(Map<String, dynamic> json) =>
      throw UnimplementedError();
  final Tag home;
  final Tag? flat;
  final int count;
}
''';

    test('selects one root field per model field', () async {
      final r = await generate('''
$rootModels
@GraphQLApi()
abstract class Api {
  factory Api(Dio dio) = _Api;

  @Query.roots()
  Future<HomeAndFlat> homeAndFlat(String q);
}
''');
      expect(r.errors, isEmpty);
      final out = r.output!;
      expect(
        out,
        contains(r'''
query HomeAndFlat($q: String!) {
  home(q: $q) {
    name
  }
  flat(q: $q) {
    name
  }
  count(q: $q)
}'''),
      );
      expect(out, contains('_result.unwrap(\n'));
      expect(out, contains('null,'));
      expect(out, contains('HomeAndFlat.fromJson('));
    });

    test('path, alias and static args on root fields', () async {
      final r = await generate('''
class Pair {
  Pair(this.first, this.second);
  factory Pair.fromJson(Map<String, dynamic> json) =>
      throw UnimplementedError();
  @GqlAlias('tag')
  @GqlArgs({'name': 'a'})
  final Tag first;
  @GqlAlias('tag')
  final Tag? second;
}

@GraphQLApi()
abstract class Api {
  factory Api(Dio dio) = _Api;

  @Query.roots(name: 'TwoTags')
  Future<Pair> pair(@Arg(path: 'second', name: 'name') String secondName);
}
''');
      expect(r.errors, isEmpty);
      expect(
        r.output,
        contains(r'''
query TwoTags($secondName: String!) {
  first: tag(name: "a") {
    name
  }
  second: tag(name: $secondName) {
    name
  }
}'''),
      );
    });

    test('mutation and GqlResponse', () async {
      final r = await generate('''
$rootModels
@GraphQLApi()
abstract class Api {
  factory Api(Dio dio) = _Api;

  @Mutation.roots()
  Future<GqlResponse<HomeAndFlat>> both(@Arg(path: 'home') String q);
}
''');
      expect(r.errors, isEmpty);
      final out = r.output!;
      expect(
        out,
        contains(r'''
mutation Both($q: String!) {
  home(q: $q) {
    name
  }
  flat {
    name
  }
  count
}'''),
      );
      expect(out, contains('_result.toResponse(\n'));
    });

    for (final (what, ret, error) in [
      ('void', 'Future<void>', 'needs a model to return'),
      ('a list', 'Future<List<Tag>>', 'must return a model class'),
      ('a scalar', 'Future<String>', 'must return a model class'),
      ('a model without fields', 'Future<Empty>', 'has no fields'),
      ('a fragment', 'Future<Frag>', 'must return a model class'),
    ]) {
      test('rejects $what', () async {
        final r = await generate('''
class Empty {
  Empty();
  factory Empty.fromJson(Map<String, dynamic> json) => Empty();
}

@GqlFragment(on: 'Query')
class Frag {
  Frag(this.tag);
  factory Frag.fromJson(Map<String, dynamic> json) =>
      throw UnimplementedError();
  final Tag tag;
}

@GraphQLApi()
abstract class Api {
  factory Api(Dio dio) = _Api;

  @Query.roots()
  $ret roots();
}
''');
        expect(r.errors.join('\n'), contains(error));
      });
    }
  });
}
