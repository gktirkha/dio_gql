// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'feed_models.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

_Author _$AuthorFromJson(Map<String, dynamic> json) =>
    _Author(id: json['id'] as String, name: json['name'] as String);

Map<String, dynamic> _$AuthorToJson(_Author instance) => <String, dynamic>{
  'id': instance.id,
  'name': instance.name,
};

_Comment _$CommentFromJson(Map<String, dynamic> json) => _Comment(
  id: json['id'] as String,
  body: json['body'] as String,
  author: Author.fromJson(json['author'] as Map<String, dynamic>),
  replies:
      (json['replies'] as List<dynamic>?)
          ?.map((e) => Comment.fromJson(e as Map<String, dynamic>))
          .toList() ??
      const [],
);

Map<String, dynamic> _$CommentToJson(_Comment instance) => <String, dynamic>{
  'id': instance.id,
  'body': instance.body,
  'author': instance.author,
  'replies': instance.replies,
};

UserResult _$UserResultFromJson(Map<String, dynamic> json) => UserResult(
  id: json['id'] as String,
  name: json['name'] as String,
  $type: json['__typename'] as String?,
);

Map<String, dynamic> _$UserResultToJson(UserResult instance) =>
    <String, dynamic>{
      'id': instance.id,
      'name': instance.name,
      '__typename': instance.$type,
    };

ArticleResult _$ArticleResultFromJson(Map<String, dynamic> json) =>
    ArticleResult(
      id: json['id'] as String,
      title: json['title'] as String,
      $type: json['__typename'] as String?,
    );

Map<String, dynamic> _$ArticleResultToJson(ArticleResult instance) =>
    <String, dynamic>{
      'id': instance.id,
      'title': instance.title,
      '__typename': instance.$type,
    };

Photo _$PhotoFromJson(Map<String, dynamic> json) => Photo(
  url: json['url'] as String,
  width: (json['width'] as num?)?.toInt(),
  $type: json['runtimeType'] as String?,
);

Map<String, dynamic> _$PhotoToJson(Photo instance) => <String, dynamic>{
  'url': instance.url,
  'width': instance.width,
  'runtimeType': instance.$type,
};

Video _$VideoFromJson(Map<String, dynamic> json) => Video(
  url: json['url'] as String,
  durationMs: (json['duration_ms'] as num?)?.toInt(),
  $type: json['runtimeType'] as String?,
);

Map<String, dynamic> _$VideoToJson(Video instance) => <String, dynamic>{
  'url': instance.url,
  'duration_ms': instance.durationMs,
  'runtimeType': instance.$type,
};

_PageInfo _$PageInfoFromJson(Map<String, dynamic> json) => _PageInfo(
  hasNextPage: json['hasNextPage'] as bool,
  endCursor: json['endCursor'] as String?,
);

Map<String, dynamic> _$PageInfoToJson(_PageInfo instance) => <String, dynamic>{
  'hasNextPage': instance.hasNextPage,
  'endCursor': instance.endCursor,
};

_Edge<T> _$EdgeFromJson<T>(
  Map<String, dynamic> json,
  T Function(Object? json) fromJsonT,
) => _Edge<T>(cursor: json['cursor'] as String, node: fromJsonT(json['node']));

Map<String, dynamic> _$EdgeToJson<T>(
  _Edge<T> instance,
  Object? Function(T value) toJsonT,
) => <String, dynamic>{
  'cursor': instance.cursor,
  'node': toJsonT(instance.node),
};

_Connection<T> _$ConnectionFromJson<T>(
  Map<String, dynamic> json,
  T Function(Object? json) fromJsonT,
) => _Connection<T>(
  edges: (json['edges'] as List<dynamic>)
      .map(
        (e) => Edge<T>.fromJson(
          e as Map<String, dynamic>,
          (value) => fromJsonT(value),
        ),
      )
      .toList(),
  pageInfo: PageInfo.fromJson(json['pageInfo'] as Map<String, dynamic>),
);

Map<String, dynamic> _$ConnectionToJson<T>(
  _Connection<T> instance,
  Object? Function(T value) toJsonT,
) => <String, dynamic>{
  'edges': instance.edges
      .map((e) => e.toJson((value) => toJsonT(value)))
      .toList(),
  'pageInfo': instance.pageInfo,
};

_Article _$ArticleFromJson(Map<String, dynamic> json) => _Article(
  id: json['id'] as String,
  title: json['title'] as String,
  author: Author.fromJson(json['author'] as Map<String, dynamic>),
  thumbnail: json['thumbnail'] as String?,
  comments: (json['comments'] as List<dynamic>?)
      ?.map((e) => Comment.fromJson(e as Map<String, dynamic>))
      .toList(),
  media:
      (json['media'] as List<dynamic>?)
          ?.map((e) => Media.fromJson(e as Map<String, dynamic>))
          .toList() ??
      const [],
  publishedAt: DateTime.parse(json['publishedAt'] as String),
  followers: json['followers'] == null
      ? null
      : Connection<Author>.fromJson(
          json['followers'] as Map<String, dynamic>,
          (value) => Author.fromJson(value as Map<String, dynamic>),
        ),
);

Map<String, dynamic> _$ArticleToJson(_Article instance) => <String, dynamic>{
  'id': instance.id,
  'title': instance.title,
  'author': instance.author,
  'thumbnail': instance.thumbnail,
  'comments': instance.comments,
  'media': instance.media,
  'publishedAt': instance.publishedAt.toIso8601String(),
  'followers': instance.followers?.toJson((value) => value),
};
