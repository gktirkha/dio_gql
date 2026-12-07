import 'package:dio/dio.dart';
import 'package:dio_graphql/dio_graphql.dart';

import 'feed_models.dart';
import 'geo.dart';
import 'result.dart';

part 'feed_api.g.dart';

@GraphQLApi()
abstract class FeedApi {
  factory FeedApi(
    Dio dio, {
    String? baseUrl,
    SubscriptionTransport? subscriptionTransport,
    ParseErrorLogger? errorLogger,
    GqlParseRunner? parseRunner,
  }) = _FeedApi;

  @Query('article')
  Future<Article> article(
    @Arg(type: 'ID!') String id, {
    bool withComments = false,
    @Arg(path: 'followers', name: 'first') int? followerLimit,
  });

  /// Like [article], but returns a [Failure] instead of throwing.
  @Query('article', name: 'ArticleResult')
  @UseCallAdapter(ResultAdapter)
  Future<Result<Article>> articleResult(
    @Arg(type: 'ID!') String id, {
    bool withComments = false,
  });

  /// Pages can be large, so they are parsed with the `parseRunner` passed
  /// to the factory, such as `Isolate.run`. Without one, in place.
  @Query('articles', parseOnRunner: true)
  Future<Connection<Article>> articles({
    int? first,
    String? after,
    bool withComments = false,
  });

  @Query('articlesSince')
  Future<List<Article>> articlesSince(
    DateTime since, {
    bool withComments = false,
  });

  /// [GeoPoint] has no `fromJson`; `readGeoPoint` in geo.dart parses it.
  @Query('articleLocation')
  Future<GeoPoint?> articleLocation(@Arg(type: 'ID!') String id);

  /// `writeGeoPoint` sends [from] and [to]; `GeoParsers.readRoute` parses the list.
  @Query('route')
  Future<List<GeoPoint>> route(
    @Arg(type: 'GeoPointInput!') GeoPoint from,
    @Arg(type: 'GeoPointInput!') GeoPoint to,
  );

  @Query('search')
  Future<List<SearchResult>> search(String term);

  @Subscription('commentAdded')
  Stream<Comment> commentAdded(@Arg(type: 'ID!') String articleId);

  @Subscription('articlePublished')
  Stream<GqlResponse<Article>> articlePublished({bool withComments = false});
}
