import 'package:dio_graphql/dio_graphql.dart';
import 'package:freezed_annotation/freezed_annotation.dart';

part 'feed_models.freezed.dart';
part 'feed_models.g.dart';

/// Selected through a named fragment shared by every operation.
@GqlFragment()
@freezed
abstract class Author with _$Author {
  const factory Author({required String id, required String name}) = _Author;

  factory Author.fromJson(Map<String, dynamic> json) => _$AuthorFromJson(json);
}

@freezed
abstract class Comment with _$Comment {
  const factory Comment({
    required String id,
    required String body,
    required Author author,
    // One nested level of replies; deeper levels are left out.
    @GqlRecursion() @Default([]) List<Comment> replies,
  }) = _Comment;

  factory Comment.fromJson(Map<String, dynamic> json) =>
      _$CommentFromJson(json);
}

/// A union keyed by `__typename`.
@Freezed(unionKey: '__typename')
sealed class SearchResult with _$SearchResult {
  @FreezedUnionValue('User')
  const factory SearchResult.user({required String id, required String name}) =
      UserResult;

  @FreezedUnionValue('Article')
  const factory SearchResult.article({
    required String id,
    required String title,
  }) = ArticleResult;

  factory SearchResult.fromJson(Map<String, dynamic> json) =>
      _$SearchResultFromJson(json);
}

/// A union with freezed's default `runtimeType` key and PascalCase values.
@Freezed(unionValueCase: FreezedUnionCase.pascal)
sealed class Media with _$Media {
  const factory Media.photo({required String url, int? width}) = Photo;

  const factory Media.video({
    required String url,
    @JsonKey(name: 'duration_ms') int? durationMs,
  }) = Video;

  factory Media.fromJson(Map<String, dynamic> json) => _$MediaFromJson(json);
}

/// Relay pagination, as plain models: the generator selects exactly these
/// fields, and `genericArgumentFactories` lets one class serve every node
/// type.
@freezed
abstract class PageInfo with _$PageInfo {
  const factory PageInfo({required bool hasNextPage, String? endCursor}) =
      _PageInfo;

  factory PageInfo.fromJson(Map<String, dynamic> json) =>
      _$PageInfoFromJson(json);
}

@Freezed(genericArgumentFactories: true)
abstract class Edge<T> with _$Edge<T> {
  const factory Edge({required String cursor, required T node}) = _Edge<T>;

  factory Edge.fromJson(
    Map<String, dynamic> json,
    T Function(Object? json) fromJsonT,
  ) => _$EdgeFromJson(json, fromJsonT);
}

@Freezed(genericArgumentFactories: true)
abstract class Connection<T> with _$Connection<T> {
  const Connection._();

  const factory Connection({
    required List<Edge<T>> edges,
    required PageInfo pageInfo,
  }) = _Connection<T>;

  factory Connection.fromJson(
    Map<String, dynamic> json,
    T Function(Object? json) fromJsonT,
  ) => _$ConnectionFromJson(json, fromJsonT);

  /// The nodes of [edges].
  List<T> get nodes => [for (final e in edges) e.node];

  /// The cursor of the next page, or `null` on the last page.
  String? get nextCursor => pageInfo.hasNextPage ? pageInfo.endCursor : null;
}

@freezed
abstract class Article with _$Article {
  const factory Article({
    required String id,
    required String title,
    required Author author,
    @GqlAlias('cover') @GqlArgs({'size': GqlEnum('SMALL')}) String? thumbnail,
    @GqlInclude('withComments') List<Comment>? comments,
    @Default([]) List<Media> media,
    required DateTime publishedAt,
    Connection<Author>? followers,
  }) = _Article;

  factory Article.fromJson(Map<String, dynamic> json) =>
      _$ArticleFromJson(json);
}
