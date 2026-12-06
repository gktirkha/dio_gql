import 'package:dio_graphql/dio_graphql.dart';
import 'package:test/test.dart';

void main() {
  test('Pager follows cursors and shares concurrent loads', () async {
    final cursors = <String?>[];
    final pager = Pager<int, String>((after) async {
      cursors.add(after);
      return after == null ? (<int>[1, 2], 'c2') : (<int>[3], null);
    });
    final a = pager.loadNext();
    final b = pager.loadNext();
    expect(identical(a, b), isTrue);
    await a;
    expect(pager.items, [1, 2]);
    expect(pager.nextKey, 'c2');
    expect(await pager.all().toList(), [1, 2, 3]);
    expect(cursors, [null, 'c2']);
    expect(pager.hasNextPage, isFalse);
    expect(await pager.loadNext(), isEmpty);

    pager.reset();
    expect(pager.items, isEmpty);
    expect(pager.hasNextPage, isTrue);
    expect(pager.nextKey, isNull);
  });

  test('Pager pages by offset', () async {
    final all = List.generate(25, (i) => i);
    final offsets = <int?>[];
    final pager = Pager<int, int>((offset) async {
      offsets.add(offset);
      final start = offset ?? 0;
      final results = all.skip(start).take(10).toList();
      final end = start + results.length;
      return (results, end < all.length ? end : null);
    });
    expect(await pager.all().toList(), all);
    expect(offsets, [null, 10, 20]);
    expect(pager.hasNextPage, isFalse);
  });

  test('reset drops a page that is still loading', () async {
    var calls = 0;
    final pager = Pager<String, int>((page) async {
      calls++;
      await Future<void>.delayed(Duration.zero);
      return (['page ${page ?? 0}'], (page ?? 0) + 1);
    });
    final stale = pager.loadNext();
    pager.reset();
    expect(await stale, isEmpty);
    expect(pager.items, isEmpty);
    expect(await pager.loadNext(), ['page 0']);
    expect(pager.items, ['page 0']);
    expect(calls, 2);
  });
}
