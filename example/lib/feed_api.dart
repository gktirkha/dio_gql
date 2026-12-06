import 'package:dio/dio.dart';
import 'package:dio_graphql/dio_graphql.dart';

import 'feed_models.dart';

part 'feed_api.g.dart';

@GraphQLApi()
abstract class FeedApi {
  factory FeedApi(
    Dio dio, {
    String? baseUrl,
    SubscriptionTransport? subscriptionTransport,
  }) = _FeedApi;

  @Query('article')
  Future<Article> article(
    @Arg(type: 'ID!') String id, {
    bool withComments = false,
    @Arg(path: 'followers', name: 'first') int? followerLimit,
  });

  @Query('articles')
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

  @Query('search')
  Future<List<SearchResult>> search(String term);

  @Subscription('commentAdded')
  Stream<Comment> commentAdded(@Arg(type: 'ID!') String articleId);

  @Subscription('articlePublished')
  Stream<GqlResponse<Article>> articlePublished({bool withComments = false});
}
