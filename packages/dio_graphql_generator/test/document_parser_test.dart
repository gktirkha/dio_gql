import 'package:dio_graphql_generator/src/document_parser.dart';
import 'package:test/test.dart';

void main() {
  test('named query with variables, alias and fragment', () {
    final op = parseOperation(r'''
      # comment
      query Search($term: String! = "x", $first: [Int!] @deprecated) {
        users: searchUsers(term: $term, first: $first, opts: {a: [1, 2]}) {
          ...F
          ... on Admin { level }
        }
        total(term: $term) @include(if: true)
      }
      fragment F on User { id name }
    ''');
    expect(op.type, 'query');
    expect(op.name, 'Search');
    expect(op.variables, {'term', 'first'});
    expect(op.rootFields, ['users', 'total']);
  });

  test('anonymous query shorthand', () {
    final op = parseOperation('{ me { id } }');
    expect(op.type, 'query');
    expect(op.name, isNull);
    expect(op.rootFields, ['me']);
  });

  test('mutation with block string argument', () {
    final op = parseOperation('mutation { post(body: """a } { b""") }');
    expect(op.type, 'mutation');
    expect(op.rootFields, ['post']);
  });

  test('rejects unbalanced braces with location', () {
    expect(
      () => parseOperation('query A {\n  user {\n    id\n}'),
      throwsA(
        isA<GraphQLSyntaxError>().having((e) => e.line, 'line', greaterThan(1)),
      ),
    );
  });

  test('rejects zero or multiple operations', () {
    expect(
      () => parseOperation('fragment F on User { id }'),
      throwsA(isA<GraphQLSyntaxError>()),
    );
    expect(
      () => parseOperation('query A { a } query B { b }'),
      throwsA(isA<GraphQLSyntaxError>()),
    );
  });

  test('rejects unterminated strings and stray characters', () {
    expect(
      () => parseOperation('{ a(b: "x) }'),
      throwsA(isA<GraphQLSyntaxError>()),
    );
    expect(() => parseOperation('{ a; }'), throwsA(isA<GraphQLSyntaxError>()));
  });
}
