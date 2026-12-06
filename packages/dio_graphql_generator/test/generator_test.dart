import 'package:build/build.dart';
import 'package:build_test/build_test.dart';
import 'package:dio_graphql_generator/builder.dart';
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
}) async {
  final errors = <String>[];
  final readerWriter = TestReaderWriter(rootPackage: 'a');
  await readerWriter.testing.loadIsolateSources();
  final result = await testBuilder(
    dioGraphqlBuilder(BuilderOptions(config)),
    {'a|lib/api.dart': '$_header\n$_models\n$api'},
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
      expect(r.output, contains("if (first != null) 'first': first"));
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
''', 'need @Query or @Mutation'),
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
  });
}
