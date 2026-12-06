import 'dart:async';

/// Relay `PageInfo`.
class PageInfo {
  /// Creates a [PageInfo].
  const PageInfo({
    required this.hasNextPage,
    required this.hasPreviousPage,
    this.startCursor,
    this.endCursor,
  });

  /// Parses a `PageInfo` object.
  factory PageInfo.fromJson(Map<String, dynamic> json) => PageInfo(
    hasNextPage: json['hasNextPage'] as bool? ?? false,
    hasPreviousPage: json['hasPreviousPage'] as bool? ?? false,
    startCursor: json['startCursor'] as String?,
    endCursor: json['endCursor'] as String?,
  );

  /// Whether more items follow.
  final bool hasNextPage;

  /// Whether items precede.
  final bool hasPreviousPage;

  /// Cursor of the first edge.
  final String? startCursor;

  /// Cursor of the last edge; pass it as `after` for the next page.
  final String? endCursor;

  /// Converts to JSON.
  Map<String, dynamic> toJson() => {
    'hasNextPage': hasNextPage,
    'hasPreviousPage': hasPreviousPage,
    'startCursor': startCursor,
    'endCursor': endCursor,
  };
}

/// A Relay edge: a node and its cursor.
class Edge<T> {
  /// Creates an [Edge].
  const Edge({required this.node, this.cursor});

  /// Parses an edge; [fromJsonT] parses the node.
  factory Edge.fromJson(
    Map<String, dynamic> json,
    T Function(Object? json) fromJsonT,
  ) => Edge(node: fromJsonT(json['node']), cursor: json['cursor'] as String?);

  /// The item.
  final T node;

  /// The item's cursor.
  final String? cursor;

  /// Converts to JSON; [toJsonT] converts the node.
  Map<String, dynamic> toJson(Object? Function(T value) toJsonT) => {
    'node': toJsonT(node),
    'cursor': cursor,
  };
}

/// A Relay connection.
///
/// Use it as a result or model field type. The generator selects
/// `edges { cursor node { ... } } pageInfo { ... }`:
///
/// ```dart
/// @Query('users')
/// Future<Connection<User>> users({int? first, String? after});
/// ```
///
/// It works with json_serializable fields too: its `fromJson` / `toJson`
/// follow the `genericArgumentFactories` shape.
class Connection<T> {
  /// Creates a [Connection].
  const Connection({required this.edges, required this.pageInfo});

  /// Parses a connection; [fromJsonT] parses each node.
  factory Connection.fromJson(
    Map<String, dynamic> json,
    T Function(Object? json) fromJsonT,
  ) => Connection(
    edges: [
      for (final e in (json['edges'] as List?) ?? const [])
        Edge.fromJson((e as Map).cast<String, dynamic>(), fromJsonT),
    ],
    pageInfo: PageInfo.fromJson(
      ((json['pageInfo'] as Map?) ?? const {}).cast<String, dynamic>(),
    ),
  );

  /// The edges.
  final List<Edge<T>> edges;

  /// Paging state.
  final PageInfo pageInfo;

  /// The nodes of [edges].
  List<T> get nodes => [for (final e in edges) e.node];

  /// Converts to JSON; [toJsonT] converts each node.
  Map<String, dynamic> toJson(Object? Function(T value) toJsonT) => {
    'edges': [for (final e in edges) e.toJson(toJsonT)],
    'pageInfo': pageInfo.toJson(),
  };
}

/// Loads a Relay connection page by page.
///
/// ```dart
/// final pager = Pager<User>((after) => api.users(first: 20, after: after));
/// await pager.loadNext();
/// print(pager.items);
/// ```
class Pager<T> {
  /// Creates a [Pager]. [fetch] loads the page after the `after` cursor
  /// (`null` for the first page).
  Pager(this.fetch);

  /// Loads one page.
  final Future<Connection<T>> Function(String? after) fetch;

  final List<T> _items = [];
  String? _cursor;
  bool _hasNext = true;
  Future<List<T>>? _loading;

  /// Items loaded so far.
  List<T> get items => List.unmodifiable(_items);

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
    final page = await fetch(_cursor);
    final nodes = page.nodes;
    _items.addAll(nodes);
    _cursor = page.pageInfo.endCursor;
    _hasNext = page.pageInfo.hasNextPage && _cursor != null;
    return nodes;
  }

  /// Streams every item, loading pages as needed.
  Stream<T> all() async* {
    yield* Stream.fromIterable(_items);
    while (_hasNext) {
      yield* Stream.fromIterable(await loadNext());
    }
  }

  /// Forgets loaded items and starts again from the first page.
  void reset() {
    _items.clear();
    _cursor = null;
    _hasNext = true;
  }
}
