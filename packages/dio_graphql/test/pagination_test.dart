import 'package:dio_graphql/dio_graphql.dart';
import 'package:test/test.dart';

Connection<int> page(List<int> items, {String? end, bool more = false}) =>
    Connection.fromJson({
      'edges': [
        for (final i in items) {'cursor': 'c$i', 'node': i},
      ],
      'pageInfo': {'hasNextPage': more, 'endCursor': end},
    }, (j) => j! as int);

void main() {
  test('Connection parses edges and pageInfo', () {
    final c = page([1, 2], end: 'c2', more: true);
    expect(c.nodes, [1, 2]);
    expect(c.edges.first.cursor, 'c1');
    expect(c.pageInfo.endCursor, 'c2');
    expect(c.toJson((v) => v)['edges'], hasLength(2));
  });

  test('Pager walks pages with cursors and shares concurrent loads', () async {
    final cursors = <String?>[];
    final pager = Pager<int>((after) async {
      cursors.add(after);
      return after == null ? page([1, 2], end: 'c2', more: true) : page([3]);
    });
    final a = pager.loadNext();
    final b = pager.loadNext();
    expect(identical(a, b), isTrue);
    await a;
    expect(pager.items, [1, 2]);
    expect(await pager.all().toList(), [1, 2, 3]);
    expect(cursors, [null, 'c2']);
    expect(pager.hasNextPage, isFalse);
    expect(await pager.loadNext(), isEmpty);

    pager.reset();
    expect(pager.items, isEmpty);
    expect(pager.hasNextPage, isTrue);
  });
}
