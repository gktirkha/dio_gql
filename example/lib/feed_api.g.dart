// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'feed_api.dart';

// **************************************************************************
// GraphQLApiGenerator
// **************************************************************************

// ignore_for_file: no_leading_underscores_for_local_identifiers, unused_element_parameter
class _FeedApi implements FeedApi {
  _FeedApi(
    this._dio, {
    this.baseUrl,
    this.errorLogger,
    this.parseRunner,
    this.subscriptionTransport,
  });

  final Dio _dio;

  /// GraphQL endpoint; `null` uses `dio.options.baseUrl`.
  String? baseUrl;

  /// Told about errors thrown while parsing results; they are still rethrown.
  ParseErrorLogger? errorLogger;

  /// Parses results of operations with `parseOnRunner: true`, such as `Isolate.run`.
  GqlParseRunner? parseRunner;

  /// Delivers subscription results.
  SubscriptionTransport? subscriptionTransport;

  /// GraphQL document sent by [article].
  static const String articleDocument = r'''query Article($id: ID!, $withComments: Boolean!, $followerLimit: Int) {
  article(id: $id) {
    id
    title
    author {
      ...AuthorFields
    }
    thumbnail: cover(size: SMALL)
    comments @include(if: $withComments) {
      id
      body
      author {
        ...AuthorFields
      }
      replies {
        id
        body
        author {
          ...AuthorFields
        }
      }
    }
    media {
      runtimeType: __typename
      ... on Photo {
        url
        width
      }
      ... on Video {
        url
        duration_ms
      }
    }
    publishedAt
    followers(first: $followerLimit) {
      edges {
        cursor
        node {
          ...AuthorFields
        }
      }
      pageInfo {
        hasNextPage
        endCursor
      }
    }
  }
}

fragment AuthorFields on Author {
  id
  name
}''';

  /// GraphQL document sent by [articleResult].
  static const String articleResultDocument =
      r'''query ArticleResult($id: ID!, $withComments: Boolean!) {
  article(id: $id) {
    id
    title
    author {
      ...AuthorFields
    }
    thumbnail: cover(size: SMALL)
    comments @include(if: $withComments) {
      id
      body
      author {
        ...AuthorFields
      }
      replies {
        id
        body
        author {
          ...AuthorFields
        }
      }
    }
    media {
      runtimeType: __typename
      ... on Photo {
        url
        width
      }
      ... on Video {
        url
        duration_ms
      }
    }
    publishedAt
    followers {
      edges {
        cursor
        node {
          ...AuthorFields
        }
      }
      pageInfo {
        hasNextPage
        endCursor
      }
    }
  }
}

fragment AuthorFields on Author {
  id
  name
}''';

  /// GraphQL document sent by [articles].
  static const String articlesDocument =
      r'''query Articles($first: Int, $after: String, $withComments: Boolean!) {
  articles(first: $first, after: $after) {
    edges {
      cursor
      node {
        id
        title
        author {
          ...AuthorFields
        }
        thumbnail: cover(size: SMALL)
        comments @include(if: $withComments) {
          id
          body
          author {
            ...AuthorFields
          }
          replies {
            id
            body
            author {
              ...AuthorFields
            }
          }
        }
        media {
          runtimeType: __typename
          ... on Photo {
            url
            width
          }
          ... on Video {
            url
            duration_ms
          }
        }
        publishedAt
        followers {
          edges {
            cursor
            node {
              ...AuthorFields
            }
          }
          pageInfo {
            hasNextPage
            endCursor
          }
        }
      }
    }
    pageInfo {
      hasNextPage
      endCursor
    }
  }
}

fragment AuthorFields on Author {
  id
  name
}''';

  /// GraphQL document sent by [articlesSince].
  static const String articlesSinceDocument =
      r'''query ArticlesSince($since: DateTime!, $withComments: Boolean!) {
  articlesSince(since: $since) {
    id
    title
    author {
      ...AuthorFields
    }
    thumbnail: cover(size: SMALL)
    comments @include(if: $withComments) {
      id
      body
      author {
        ...AuthorFields
      }
      replies {
        id
        body
        author {
          ...AuthorFields
        }
      }
    }
    media {
      runtimeType: __typename
      ... on Photo {
        url
        width
      }
      ... on Video {
        url
        duration_ms
      }
    }
    publishedAt
    followers {
      edges {
        cursor
        node {
          ...AuthorFields
        }
      }
      pageInfo {
        hasNextPage
        endCursor
      }
    }
  }
}

fragment AuthorFields on Author {
  id
  name
}''';

  /// GraphQL document sent by [articleLocation].
  static const String articleLocationDocument =
      r'''query ArticleLocation($id: ID!) {
  articleLocation(id: $id) {
    lat
    lng
  }
}''';

  /// GraphQL document sent by [route].
  static const String routeDocument =
      r'''query Route($from: GeoPointInput!, $to: GeoPointInput!) {
  route(from: $from, to: $to) {
    lat
    lng
  }
}''';

  /// GraphQL document sent by [search].
  static const String searchDocument = r'''query Search($term: String!) {
  search(term: $term) {
    __typename
    ... on User {
      id
      name
    }
    ... on Article {
      id
      title
    }
  }
}''';

  /// GraphQL document sent by [commentAdded].
  static const String commentAddedDocument =
      r'''subscription CommentAdded($articleId: ID!) {
  commentAdded(articleId: $articleId) {
    id
    body
    author {
      ...AuthorFields
    }
    replies {
      id
      body
      author {
        ...AuthorFields
      }
    }
  }
}

fragment AuthorFields on Author {
  id
  name
}''';

  /// GraphQL document sent by [articlePublished].
  static const String articlePublishedDocument =
      r'''subscription ArticlePublished($withComments: Boolean!) {
  articlePublished {
    id
    title
    author {
      ...AuthorFields
    }
    thumbnail: cover(size: SMALL)
    comments @include(if: $withComments) {
      id
      body
      author {
        ...AuthorFields
      }
      replies {
        id
        body
        author {
          ...AuthorFields
        }
      }
    }
    media {
      runtimeType: __typename
      ... on Photo {
        url
        width
      }
      ... on Video {
        url
        duration_ms
      }
    }
    publishedAt
    followers {
      edges {
        cursor
        node {
          ...AuthorFields
        }
      }
      pageInfo {
        hasNextPage
        endCursor
      }
    }
  }
}

fragment AuthorFields on Author {
  id
  name
}''';

  @override
  Future<Article> article(
    String id, {
    bool withComments = false,
    int? followerLimit,
  }) async {
    final _variables = <String, dynamic>{
      'id': id,
      'withComments': withComments,
      'followerLimit': ?followerLimit,
    };
    final _result = await GqlRuntime.execute(
      _dio,
      baseUrl: baseUrl,
      document: articleDocument,
      operationName: 'Article',
      operationType: 'query',
      variables: _variables,
    );
    return _result.unwrap(
      'article',
      (json) => Article.fromJson(json as Map<String, dynamic>),
      nullable: false,
      errorLogger: errorLogger,
      operationName: 'Article',
      operationType: 'query',
    );
  }

  @override
  Future<Result<Article>> articleResult(
    String id, {
    bool withComments = false,
  }) {
    return ResultAdapter<Article>().adapt(
      () => _articleResultCall(id, withComments: withComments),
    );
  }

  Future<Article> _articleResultCall(
    String id, {
    bool withComments = false,
  }) async {
    final _variables = <String, dynamic>{
      'id': id,
      'withComments': withComments,
    };
    final _result = await GqlRuntime.execute(
      _dio,
      baseUrl: baseUrl,
      document: articleResultDocument,
      operationName: 'ArticleResult',
      operationType: 'query',
      variables: _variables,
    );
    return _result.unwrap(
      'article',
      (json) => Article.fromJson(json as Map<String, dynamic>),
      nullable: false,
      errorLogger: errorLogger,
      operationName: 'ArticleResult',
      operationType: 'query',
    );
  }

  @override
  Future<Connection<Article>> articles({
    int? first,
    String? after,
    bool withComments = false,
  }) async {
    final _variables = <String, dynamic>{
      'first': ?first,
      'after': ?after,
      'withComments': withComments,
    };
    final _result = await GqlRuntime.execute(
      _dio,
      baseUrl: baseUrl,
      document: articlesDocument,
      operationName: 'Articles',
      operationType: 'query',
      variables: _variables,
    );
    return _result.unwrapAsync(
      'articles',
      _parseArticles,
      nullable: false,
      parseRunner: parseRunner,
      errorLogger: errorLogger,
      operationName: 'Articles',
      operationType: 'query',
    );
  }

  static Connection<Article> _parseArticles(Object? json) =>
      Connection<Article>.fromJson(
        json as Map<String, dynamic>,
        (v0) => Article.fromJson(v0 as Map<String, dynamic>),
      );

  @override
  Future<List<Article>> articlesSince(
    DateTime since, {
    bool withComments = false,
  }) async {
    final _variables = <String, dynamic>{
      'since': since.toIso8601String(),
      'withComments': withComments,
    };
    final _result = await GqlRuntime.execute(
      _dio,
      baseUrl: baseUrl,
      document: articlesSinceDocument,
      operationName: 'ArticlesSince',
      operationType: 'query',
      variables: _variables,
    );
    return _result.unwrap(
      'articlesSince',
      (json) => (json as List)
          .map((v0) => Article.fromJson(v0 as Map<String, dynamic>))
          .toList(),
      nullable: false,
      errorLogger: errorLogger,
      operationName: 'ArticlesSince',
      operationType: 'query',
    );
  }

  @override
  Future<GeoPoint?> articleLocation(String id) async {
    final _variables = <String, dynamic>{'id': id};
    final _result = await GqlRuntime.execute(
      _dio,
      baseUrl: baseUrl,
      document: articleLocationDocument,
      operationName: 'ArticleLocation',
      operationType: 'query',
      variables: _variables,
    );
    return _result.unwrap(
      'articleLocation',
      (json) =>
          json == null ? null : readGeoPoint(json as Map<String, dynamic>),
      nullable: true,
      errorLogger: errorLogger,
      operationName: 'ArticleLocation',
      operationType: 'query',
    );
  }

  @override
  Future<List<GeoPoint>> route(GeoPoint from, GeoPoint to) async {
    final _variables = <String, dynamic>{
      'from': writeGeoPoint(from),
      'to': writeGeoPoint(to),
    };
    final _result = await GqlRuntime.execute(
      _dio,
      baseUrl: baseUrl,
      document: routeDocument,
      operationName: 'Route',
      operationType: 'query',
      variables: _variables,
    );
    return _result.unwrap(
      'route',
      (json) =>
          GeoParsers.readRoute((json as List).cast<Map<String, dynamic>>()),
      nullable: false,
      errorLogger: errorLogger,
      operationName: 'Route',
      operationType: 'query',
    );
  }

  @override
  Future<List<SearchResult>> search(String term) async {
    final _variables = <String, dynamic>{'term': term};
    final _result = await GqlRuntime.execute(
      _dio,
      baseUrl: baseUrl,
      document: searchDocument,
      operationName: 'Search',
      operationType: 'query',
      variables: _variables,
    );
    return _result.unwrap(
      'search',
      (json) => (json as List)
          .map((v0) => SearchResult.fromJson(v0 as Map<String, dynamic>))
          .toList(),
      nullable: false,
      errorLogger: errorLogger,
      operationName: 'Search',
      operationType: 'query',
    );
  }

  @override
  Stream<Comment> commentAdded(String articleId) {
    final _variables = <String, dynamic>{'articleId': articleId};
    return GqlRuntime.subscribe(
      subscriptionTransport,
      document: commentAddedDocument,
      operationName: 'CommentAdded',
      variables: _variables,
    ).map(
      (_result) => _result.unwrap(
        'commentAdded',
        (json) => Comment.fromJson(json as Map<String, dynamic>),
        nullable: false,
        errorLogger: errorLogger,
        operationName: 'CommentAdded',
        operationType: 'subscription',
      ),
    );
  }

  @override
  Stream<GqlResponse<Article>> articlePublished({bool withComments = false}) {
    final _variables = <String, dynamic>{'withComments': withComments};
    return GqlRuntime.subscribe(
      subscriptionTransport,
      document: articlePublishedDocument,
      operationName: 'ArticlePublished',
      variables: _variables,
    ).map(
      (_result) => _result.toResponse(
        'articlePublished',
        (json) => Article.fromJson(json as Map<String, dynamic>),
        errorLogger: errorLogger,
        operationName: 'ArticlePublished',
        operationType: 'subscription',
      ),
    );
  }
}
