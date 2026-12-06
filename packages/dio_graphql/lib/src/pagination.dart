import 'dart:async';

/// One page: its items and the key of the next page, or `null` when it is
/// the last one.
typedef PageResult<T, K> = (List<T> items, K? next);

/// Loads pages one after another and keeps their items.
///
/// [fetch] gets the key of the page to load (`null` for the first page) and
/// returns the page's items and the next page's key. The key is whatever your
/// API pages by: a cursor, an offset, a page number.
///
/// Pages come from your own models, so any shape works:
///
/// ```dart
/// // Relay: Connection<T>, Edge<T> and PageInfo are your own models.
/// final pager = Pager<User, String>((after) async {
///   final page = await api.users(first: 20, after: after);
///   final info = page.pageInfo;
///   return (
///     [for (final e in page.edges) e.node],
///     info.hasNextPage ? info.endCursor : null,
///   );
/// });
///
/// // Offset pagination.
/// final pager = Pager<User, int>((offset) async {
///   final page = await api.usersPage(limit: 20, offset: offset ?? 0);
///   final end = (offset ?? 0) + page.results.length;
///   return (page.results, end < page.totalCount ? end : null);
/// });
///
/// // A cursor under other field names.
/// final pager = Pager<User, String>((after) async {
///   final page = await api.users(first: 20, after: after);
///   return (page.items, page.hasMore ? page.items.last.id : null);
/// });
///
/// await pager.loadNext();
/// print(pager.items);
/// ```
class Pager<T, K> {
  /// Creates a [Pager] that loads pages with [fetch].
  Pager(this.fetch);

  /// Loads the page for a key (`null` for the first page).
  final Future<PageResult<T, K>> Function(K? key) fetch;

  final List<T> _items = [];
  K? _next;
  bool _hasNext = true;
  Future<List<T>>? _loading;

  /// Bumped by [reset], so a page still loading from before is dropped.
  int _generation = 0;

  /// Items loaded so far.
  List<T> get items => List.unmodifiable(_items);

  /// The key of the next page, or `null` before the first page and after
  /// the last.
  K? get nextKey => _next;

  /// Whether another page can be loaded.
  bool get hasNextPage => _hasNext;

  /// Whether a page is loading.
  bool get isLoading => _loading != null;

  /// Loads the next page and returns its items. Concurrent calls share one
  /// request. Returns an empty list when there are no more pages.
  Future<List<T>> loadNext() {
    if (!_hasNext) return Future.value(const []);
    return _loading ??= _load().whenComplete(() => _loading = null);
  }

  Future<List<T>> _load() async {
    final generation = _generation;
    final (items, next) = await fetch(_next);
    if (generation != _generation) return const [];
    _items.addAll(items);
    _next = next;
    _hasNext = next != null;
    return items;
  }

  /// Streams every item, loading pages as needed.
  Stream<T> all() async* {
    yield* Stream.fromIterable(_items);
    while (_hasNext) {
      yield* Stream.fromIterable(await loadNext());
    }
  }

  /// Forgets loaded items and starts again from the first page. A page that
  /// is still loading is dropped.
  void reset() {
    _generation++;
    _items.clear();
    _next = null;
    _hasNext = true;
    _loading = null;
  }
}
