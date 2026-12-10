import 'package:dio_graphql/dio_graphql.dart';
import 'package:freezed_annotation/freezed_annotation.dart';

part 'models.freezed.dart';
part 'models.g.dart';

enum Role {
  @JsonValue('ADMIN')
  admin,
  @JsonValue('MEMBER')
  member,
}

@freezed
abstract class User with _$User {
  const factory User({
    required String id,
    required String name,
    String? email,
    @JsonKey(name: 'avatar_url') String? avatarUrl,
    required Role role,
    @Default([]) List<Post> posts,
    @JsonKey(includeFromJson: false, includeToJson: false) bool? isSelected,
  }) = _User;

  factory User.fromJson(Map<String, dynamic> json) => _$UserFromJson(json);
}

/// A plain json_serializable class with snake_case field names.
@JsonSerializable(fieldRename: FieldRename.snake)
class Post {
  Post({required this.id, required this.title, this.createdAt, this.tags});

  factory Post.fromJson(Map<String, dynamic> json) => _$PostFromJson(json);

  final String id;
  final String title;
  final DateTime? createdAt;
  final List<String>? tags;

  Map<String, dynamic> toJson() => _$PostToJson(this);
}

@freezed
abstract class CreatePostInput with _$CreatePostInput {
  const factory CreatePostInput({
    required String title,
    @Default([]) List<GqlUpload> images,
    GqlUpload? cover,
  }) = _CreatePostInput;

  factory CreatePostInput.fromJson(Map<String, dynamic> json) =>
      _$CreatePostInputFromJson(json);
}

@freezed
abstract class UpdateUserInput with _$UpdateUserInput {
  const factory UpdateUserInput({String? name, Role? role}) = _UpdateUserInput;

  factory UpdateUserInput.fromJson(Map<String, dynamic> json) =>
      _$UpdateUserInputFromJson(json);
}

/// What [UserApi.dashboard] returns: each field is a root field of the
/// query, so one request fetches both.
@freezed
abstract class Dashboard with _$Dashboard {
  const factory Dashboard({required User user, @Default([]) List<User> users}) =
      _Dashboard;

  factory Dashboard.fromJson(Map<String, dynamic> json) =>
      _$DashboardFromJson(json);
}

/// What [UserApi.renameAndDeletePost] returns: two mutations in one
/// request, which the server runs one after the other.
@freezed
abstract class RenameAndDelete with _$RenameAndDelete {
  const factory RenameAndDelete({
    required User updateUser,
    required bool deletePost,
  }) = _RenameAndDelete;

  factory RenameAndDelete.fromJson(Map<String, dynamic> json) =>
      _$RenameAndDeleteFromJson(json);
}
