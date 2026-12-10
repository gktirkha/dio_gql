// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'models.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

Post _$PostFromJson(Map<String, dynamic> json) => Post(
  id: json['id'] as String,
  title: json['title'] as String,
  createdAt: json['created_at'] == null
      ? null
      : DateTime.parse(json['created_at'] as String),
  tags: (json['tags'] as List<dynamic>?)?.map((e) => e as String).toList(),
);

Map<String, dynamic> _$PostToJson(Post instance) => <String, dynamic>{
  'id': instance.id,
  'title': instance.title,
  'created_at': instance.createdAt?.toIso8601String(),
  'tags': instance.tags,
};

_User _$UserFromJson(Map<String, dynamic> json) => _User(
  id: json['id'] as String,
  name: json['name'] as String,
  email: json['email'] as String?,
  avatarUrl: json['avatar_url'] as String?,
  role: $enumDecode(_$RoleEnumMap, json['role']),
  posts:
      (json['posts'] as List<dynamic>?)
          ?.map((e) => Post.fromJson(e as Map<String, dynamic>))
          .toList() ??
      const [],
);

Map<String, dynamic> _$UserToJson(_User instance) => <String, dynamic>{
  'id': instance.id,
  'name': instance.name,
  'email': instance.email,
  'avatar_url': instance.avatarUrl,
  'role': _$RoleEnumMap[instance.role]!,
  'posts': instance.posts,
};

const _$RoleEnumMap = {Role.admin: 'ADMIN', Role.member: 'MEMBER'};

_CreatePostInput _$CreatePostInputFromJson(Map<String, dynamic> json) =>
    _CreatePostInput(
      title: json['title'] as String,
      images:
          (json['images'] as List<dynamic>?)
              ?.map(GqlUpload.fromJson)
              .toList() ??
          const [],
      cover: json['cover'] == null ? null : GqlUpload.fromJson(json['cover']),
    );

Map<String, dynamic> _$CreatePostInputToJson(_CreatePostInput instance) =>
    <String, dynamic>{
      'title': instance.title,
      'images': instance.images,
      'cover': instance.cover,
    };

_UpdateUserInput _$UpdateUserInputFromJson(Map<String, dynamic> json) =>
    _UpdateUserInput(
      name: json['name'] as String?,
      role: $enumDecodeNullable(_$RoleEnumMap, json['role']),
    );

Map<String, dynamic> _$UpdateUserInputToJson(_UpdateUserInput instance) =>
    <String, dynamic>{
      'name': instance.name,
      'role': _$RoleEnumMap[instance.role],
    };

_Dashboard _$DashboardFromJson(Map<String, dynamic> json) => _Dashboard(
  user: User.fromJson(json['user'] as Map<String, dynamic>),
  users:
      (json['users'] as List<dynamic>?)
          ?.map((e) => User.fromJson(e as Map<String, dynamic>))
          .toList() ??
      const [],
);

Map<String, dynamic> _$DashboardToJson(_Dashboard instance) =>
    <String, dynamic>{'user': instance.user, 'users': instance.users};

_RenameAndDelete _$RenameAndDeleteFromJson(Map<String, dynamic> json) =>
    _RenameAndDelete(
      updateUser: User.fromJson(json['updateUser'] as Map<String, dynamic>),
      deletePost: json['deletePost'] as bool,
    );

Map<String, dynamic> _$RenameAndDeleteToJson(_RenameAndDelete instance) =>
    <String, dynamic>{
      'updateUser': instance.updateUser,
      'deletePost': instance.deletePost,
    };
