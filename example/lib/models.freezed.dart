// GENERATED CODE - DO NOT MODIFY BY HAND
// coverage:ignore-file
// ignore_for_file: type=lint, type=warning, deprecated_member_use, deprecated_member_use_from_same_package
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'models.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// dart format off
T _$identity<T>(T value) => value;

/// @nodoc
mixin _$User {

 String get id; String get name; String? get email;@JsonKey(name: 'avatar_url') String? get avatarUrl; Role get role; List<Post> get posts;@JsonKey(includeFromJson: false, includeToJson: false) bool? get isSelected;
/// Create a copy of User
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$UserCopyWith<User> get copyWith => _$UserCopyWithImpl<User>(this as User, _$identity);

  /// Serializes this User to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  final _this = this as User;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is User&&(identical(other.id, _this.id) || other.id == _this.id)&&(identical(other.name, _this.name) || other.name == _this.name)&&(identical(other.email, _this.email) || other.email == _this.email)&&(identical(other.avatarUrl, _this.avatarUrl) || other.avatarUrl == _this.avatarUrl)&&(identical(other.role, _this.role) || other.role == _this.role)&&const DeepCollectionEquality().equals(other.posts, _this.posts)&&(identical(other.isSelected, _this.isSelected) || other.isSelected == _this.isSelected));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
  final _this = this as User;
  return Object.hash(runtimeType,_this.id,_this.name,_this.email,_this.avatarUrl,_this.role,const DeepCollectionEquality().hash(_this.posts),_this.isSelected);
}

@override
String toString() {
  final _this = this as User;
  return 'User(id: ${_this.id}, name: ${_this.name}, email: ${_this.email}, avatarUrl: ${_this.avatarUrl}, role: ${_this.role}, posts: ${_this.posts}, isSelected: ${_this.isSelected})';
}


}

/// @nodoc
abstract mixin class $UserCopyWith<$Res>  {
  factory $UserCopyWith(User value, $Res Function(User) _then) = _$UserCopyWithImpl;
@useResult
$Res call({
 String id, String name, String? email,@JsonKey(name: 'avatar_url') String? avatarUrl, Role role, List<Post> posts,@JsonKey(includeFromJson: false, includeToJson: false) bool? isSelected
});




}
/// @nodoc
class _$UserCopyWithImpl<$Res>
    implements $UserCopyWith<$Res> {
  _$UserCopyWithImpl(this._self, this._then);

  final User _self;
  final $Res Function(User) _then;

/// Create a copy of User
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? id = null,Object? name = null,Object? email = freezed,Object? avatarUrl = freezed,Object? role = null,Object? posts = null,Object? isSelected = freezed,}) {
  return _then(User(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,name: null == name ? _self.name : name // ignore: cast_nullable_to_non_nullable
as String,email: freezed == email ? _self.email : email // ignore: cast_nullable_to_non_nullable
as String?,avatarUrl: freezed == avatarUrl ? _self.avatarUrl : avatarUrl // ignore: cast_nullable_to_non_nullable
as String?,role: null == role ? _self.role : role // ignore: cast_nullable_to_non_nullable
as Role,posts: null == posts ? _self.posts : posts // ignore: cast_nullable_to_non_nullable
as List<Post>,isSelected: freezed == isSelected ? _self.isSelected : isSelected // ignore: cast_nullable_to_non_nullable
as bool?,
  ));
}

}


/// Adds pattern-matching-related methods to [User].
extension UserPatterns on User {
/// A variant of `map` that fallback to returning `orElse`.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case _:
///     return orElse();
/// }
/// ```

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _User value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _User() when $default != null:
return $default(_that);case _:
  return orElse();

}
}
/// A `switch`-like method, using callbacks.
///
/// Callbacks receives the raw object, upcasted.
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case final Subclass2 value:
///     return ...;
/// }
/// ```

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _User value)  $default,){
final _that = this;
switch (_that) {
case _User():
return $default(_that);case _:
  throw StateError('Unexpected subclass');

}
}
/// A variant of `map` that fallback to returning `null`.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case _:
///     return null;
/// }
/// ```

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _User value)?  $default,){
final _that = this;
switch (_that) {
case _User() when $default != null:
return $default(_that);case _:
  return null;

}
}
/// A variant of `when` that fallback to an `orElse` callback.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case _:
///     return orElse();
/// }
/// ```

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String id,  String name,  String? email, @JsonKey(name: 'avatar_url')  String? avatarUrl,  Role role,  List<Post> posts, @JsonKey(includeFromJson: false, includeToJson: false)  bool? isSelected)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _User() when $default != null:
return $default(_that.id,_that.name,_that.email,_that.avatarUrl,_that.role,_that.posts,_that.isSelected);case _:
  return orElse();

}
}
/// A `switch`-like method, using callbacks.
///
/// As opposed to `map`, this offers destructuring.
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case Subclass2(:final field2):
///     return ...;
/// }
/// ```

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String id,  String name,  String? email, @JsonKey(name: 'avatar_url')  String? avatarUrl,  Role role,  List<Post> posts, @JsonKey(includeFromJson: false, includeToJson: false)  bool? isSelected)  $default,) {final _that = this;
switch (_that) {
case _User():
return $default(_that.id,_that.name,_that.email,_that.avatarUrl,_that.role,_that.posts,_that.isSelected);case _:
  throw StateError('Unexpected subclass');

}
}
/// A variant of `when` that fallback to returning `null`
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case _:
///     return null;
/// }
/// ```

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String id,  String name,  String? email, @JsonKey(name: 'avatar_url')  String? avatarUrl,  Role role,  List<Post> posts, @JsonKey(includeFromJson: false, includeToJson: false)  bool? isSelected)?  $default,) {final _that = this;
switch (_that) {
case _User() when $default != null:
return $default(_that.id,_that.name,_that.email,_that.avatarUrl,_that.role,_that.posts,_that.isSelected);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _User implements User {
  const _User({required this.id, required this.name, this.email, @JsonKey(name: 'avatar_url') this.avatarUrl, required this.role,  List<Post> posts = const [], @JsonKey(includeFromJson: false, includeToJson: false) this.isSelected}): _posts = posts;
  factory _User.fromJson(Map<String, dynamic> json) => _$UserFromJson(json);

@override final  String id;
@override final  String name;
@override final  String? email;
@override@JsonKey(name: 'avatar_url') final  String? avatarUrl;
@override final  Role role;
 final  List<Post> _posts;
@override@JsonKey() List<Post> get posts {
  if (_posts is EqualUnmodifiableListView) return _posts;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_posts);
}

@override@JsonKey(includeFromJson: false, includeToJson: false) final  bool? isSelected;

/// Create a copy of User
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$UserCopyWith<_User> get copyWith => __$UserCopyWithImpl<_User>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$UserToJson(this, );
}

@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _User&&(identical(other.id, id) || other.id == id)&&(identical(other.name, name) || other.name == name)&&(identical(other.email, email) || other.email == email)&&(identical(other.avatarUrl, avatarUrl) || other.avatarUrl == avatarUrl)&&(identical(other.role, role) || other.role == role)&&const DeepCollectionEquality().equals(other.posts, _posts)&&(identical(other.isSelected, isSelected) || other.isSelected == isSelected));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
    return Object.hash(runtimeType,id,name,email,avatarUrl,role,const DeepCollectionEquality().hash(_posts),isSelected);
}

@override
String toString() {
    return 'User(id: $id, name: $name, email: $email, avatarUrl: $avatarUrl, role: $role, posts: $posts, isSelected: $isSelected)';
}


}

/// @nodoc
abstract mixin class _$UserCopyWith<$Res> implements $UserCopyWith<$Res> {
  factory _$UserCopyWith(_User value, $Res Function(_User) _then) = __$UserCopyWithImpl;
@override @useResult
$Res call({
 String id, String name, String? email,@JsonKey(name: 'avatar_url') String? avatarUrl, Role role, List<Post> posts,@JsonKey(includeFromJson: false, includeToJson: false) bool? isSelected
});




}
/// @nodoc
class __$UserCopyWithImpl<$Res>
    implements _$UserCopyWith<$Res> {
  __$UserCopyWithImpl(this._self, this._then);

  final _User _self;
  final $Res Function(_User) _then;

/// Create a copy of User
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? id = null,Object? name = null,Object? email = freezed,Object? avatarUrl = freezed,Object? role = null,Object? posts = null,Object? isSelected = freezed,}) {
  return _then(_User(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,name: null == name ? _self.name : name // ignore: cast_nullable_to_non_nullable
as String,email: freezed == email ? _self.email : email // ignore: cast_nullable_to_non_nullable
as String?,avatarUrl: freezed == avatarUrl ? _self.avatarUrl : avatarUrl // ignore: cast_nullable_to_non_nullable
as String?,role: null == role ? _self.role : role // ignore: cast_nullable_to_non_nullable
as Role,posts: null == posts ? _self._posts : posts // ignore: cast_nullable_to_non_nullable
as List<Post>,isSelected: freezed == isSelected ? _self.isSelected : isSelected // ignore: cast_nullable_to_non_nullable
as bool?,
  ));
}


}


/// @nodoc
mixin _$CreatePostInput {

 String get title; List<GqlUpload> get images; GqlUpload? get cover;
/// Create a copy of CreatePostInput
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$CreatePostInputCopyWith<CreatePostInput> get copyWith => _$CreatePostInputCopyWithImpl<CreatePostInput>(this as CreatePostInput, _$identity);

  /// Serializes this CreatePostInput to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  final _this = this as CreatePostInput;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is CreatePostInput&&(identical(other.title, _this.title) || other.title == _this.title)&&const DeepCollectionEquality().equals(other.images, _this.images)&&(identical(other.cover, _this.cover) || other.cover == _this.cover));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
  final _this = this as CreatePostInput;
  return Object.hash(runtimeType,_this.title,const DeepCollectionEquality().hash(_this.images),_this.cover);
}

@override
String toString() {
  final _this = this as CreatePostInput;
  return 'CreatePostInput(title: ${_this.title}, images: ${_this.images}, cover: ${_this.cover})';
}


}

/// @nodoc
abstract mixin class $CreatePostInputCopyWith<$Res>  {
  factory $CreatePostInputCopyWith(CreatePostInput value, $Res Function(CreatePostInput) _then) = _$CreatePostInputCopyWithImpl;
@useResult
$Res call({
 String title, List<GqlUpload> images, GqlUpload? cover
});




}
/// @nodoc
class _$CreatePostInputCopyWithImpl<$Res>
    implements $CreatePostInputCopyWith<$Res> {
  _$CreatePostInputCopyWithImpl(this._self, this._then);

  final CreatePostInput _self;
  final $Res Function(CreatePostInput) _then;

/// Create a copy of CreatePostInput
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? title = null,Object? images = null,Object? cover = freezed,}) {
  return _then(CreatePostInput(
title: null == title ? _self.title : title // ignore: cast_nullable_to_non_nullable
as String,images: null == images ? _self.images : images // ignore: cast_nullable_to_non_nullable
as List<GqlUpload>,cover: freezed == cover ? _self.cover : cover // ignore: cast_nullable_to_non_nullable
as GqlUpload?,
  ));
}

}


/// Adds pattern-matching-related methods to [CreatePostInput].
extension CreatePostInputPatterns on CreatePostInput {
/// A variant of `map` that fallback to returning `orElse`.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case _:
///     return orElse();
/// }
/// ```

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _CreatePostInput value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _CreatePostInput() when $default != null:
return $default(_that);case _:
  return orElse();

}
}
/// A `switch`-like method, using callbacks.
///
/// Callbacks receives the raw object, upcasted.
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case final Subclass2 value:
///     return ...;
/// }
/// ```

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _CreatePostInput value)  $default,){
final _that = this;
switch (_that) {
case _CreatePostInput():
return $default(_that);case _:
  throw StateError('Unexpected subclass');

}
}
/// A variant of `map` that fallback to returning `null`.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case _:
///     return null;
/// }
/// ```

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _CreatePostInput value)?  $default,){
final _that = this;
switch (_that) {
case _CreatePostInput() when $default != null:
return $default(_that);case _:
  return null;

}
}
/// A variant of `when` that fallback to an `orElse` callback.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case _:
///     return orElse();
/// }
/// ```

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String title,  List<GqlUpload> images,  GqlUpload? cover)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _CreatePostInput() when $default != null:
return $default(_that.title,_that.images,_that.cover);case _:
  return orElse();

}
}
/// A `switch`-like method, using callbacks.
///
/// As opposed to `map`, this offers destructuring.
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case Subclass2(:final field2):
///     return ...;
/// }
/// ```

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String title,  List<GqlUpload> images,  GqlUpload? cover)  $default,) {final _that = this;
switch (_that) {
case _CreatePostInput():
return $default(_that.title,_that.images,_that.cover);case _:
  throw StateError('Unexpected subclass');

}
}
/// A variant of `when` that fallback to returning `null`
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case _:
///     return null;
/// }
/// ```

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String title,  List<GqlUpload> images,  GqlUpload? cover)?  $default,) {final _that = this;
switch (_that) {
case _CreatePostInput() when $default != null:
return $default(_that.title,_that.images,_that.cover);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _CreatePostInput implements CreatePostInput {
  const _CreatePostInput({required this.title,  List<GqlUpload> images = const [], this.cover}): _images = images;
  factory _CreatePostInput.fromJson(Map<String, dynamic> json) => _$CreatePostInputFromJson(json);

@override final  String title;
 final  List<GqlUpload> _images;
@override@JsonKey() List<GqlUpload> get images {
  if (_images is EqualUnmodifiableListView) return _images;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_images);
}

@override final  GqlUpload? cover;

/// Create a copy of CreatePostInput
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$CreatePostInputCopyWith<_CreatePostInput> get copyWith => __$CreatePostInputCopyWithImpl<_CreatePostInput>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$CreatePostInputToJson(this, );
}

@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _CreatePostInput&&(identical(other.title, title) || other.title == title)&&const DeepCollectionEquality().equals(other.images, _images)&&(identical(other.cover, cover) || other.cover == cover));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
    return Object.hash(runtimeType,title,const DeepCollectionEquality().hash(_images),cover);
}

@override
String toString() {
    return 'CreatePostInput(title: $title, images: $images, cover: $cover)';
}


}

/// @nodoc
abstract mixin class _$CreatePostInputCopyWith<$Res> implements $CreatePostInputCopyWith<$Res> {
  factory _$CreatePostInputCopyWith(_CreatePostInput value, $Res Function(_CreatePostInput) _then) = __$CreatePostInputCopyWithImpl;
@override @useResult
$Res call({
 String title, List<GqlUpload> images, GqlUpload? cover
});




}
/// @nodoc
class __$CreatePostInputCopyWithImpl<$Res>
    implements _$CreatePostInputCopyWith<$Res> {
  __$CreatePostInputCopyWithImpl(this._self, this._then);

  final _CreatePostInput _self;
  final $Res Function(_CreatePostInput) _then;

/// Create a copy of CreatePostInput
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? title = null,Object? images = null,Object? cover = freezed,}) {
  return _then(_CreatePostInput(
title: null == title ? _self.title : title // ignore: cast_nullable_to_non_nullable
as String,images: null == images ? _self._images : images // ignore: cast_nullable_to_non_nullable
as List<GqlUpload>,cover: freezed == cover ? _self.cover : cover // ignore: cast_nullable_to_non_nullable
as GqlUpload?,
  ));
}


}


/// @nodoc
mixin _$UpdateUserInput {

 String? get name; Role? get role;
/// Create a copy of UpdateUserInput
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$UpdateUserInputCopyWith<UpdateUserInput> get copyWith => _$UpdateUserInputCopyWithImpl<UpdateUserInput>(this as UpdateUserInput, _$identity);

  /// Serializes this UpdateUserInput to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  final _this = this as UpdateUserInput;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is UpdateUserInput&&(identical(other.name, _this.name) || other.name == _this.name)&&(identical(other.role, _this.role) || other.role == _this.role));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
  final _this = this as UpdateUserInput;
  return Object.hash(runtimeType,_this.name,_this.role);
}

@override
String toString() {
  final _this = this as UpdateUserInput;
  return 'UpdateUserInput(name: ${_this.name}, role: ${_this.role})';
}


}

/// @nodoc
abstract mixin class $UpdateUserInputCopyWith<$Res>  {
  factory $UpdateUserInputCopyWith(UpdateUserInput value, $Res Function(UpdateUserInput) _then) = _$UpdateUserInputCopyWithImpl;
@useResult
$Res call({
 String? name, Role? role
});




}
/// @nodoc
class _$UpdateUserInputCopyWithImpl<$Res>
    implements $UpdateUserInputCopyWith<$Res> {
  _$UpdateUserInputCopyWithImpl(this._self, this._then);

  final UpdateUserInput _self;
  final $Res Function(UpdateUserInput) _then;

/// Create a copy of UpdateUserInput
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? name = freezed,Object? role = freezed,}) {
  return _then(UpdateUserInput(
name: freezed == name ? _self.name : name // ignore: cast_nullable_to_non_nullable
as String?,role: freezed == role ? _self.role : role // ignore: cast_nullable_to_non_nullable
as Role?,
  ));
}

}


/// Adds pattern-matching-related methods to [UpdateUserInput].
extension UpdateUserInputPatterns on UpdateUserInput {
/// A variant of `map` that fallback to returning `orElse`.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case _:
///     return orElse();
/// }
/// ```

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _UpdateUserInput value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _UpdateUserInput() when $default != null:
return $default(_that);case _:
  return orElse();

}
}
/// A `switch`-like method, using callbacks.
///
/// Callbacks receives the raw object, upcasted.
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case final Subclass2 value:
///     return ...;
/// }
/// ```

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _UpdateUserInput value)  $default,){
final _that = this;
switch (_that) {
case _UpdateUserInput():
return $default(_that);case _:
  throw StateError('Unexpected subclass');

}
}
/// A variant of `map` that fallback to returning `null`.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case _:
///     return null;
/// }
/// ```

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _UpdateUserInput value)?  $default,){
final _that = this;
switch (_that) {
case _UpdateUserInput() when $default != null:
return $default(_that);case _:
  return null;

}
}
/// A variant of `when` that fallback to an `orElse` callback.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case _:
///     return orElse();
/// }
/// ```

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String? name,  Role? role)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _UpdateUserInput() when $default != null:
return $default(_that.name,_that.role);case _:
  return orElse();

}
}
/// A `switch`-like method, using callbacks.
///
/// As opposed to `map`, this offers destructuring.
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case Subclass2(:final field2):
///     return ...;
/// }
/// ```

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String? name,  Role? role)  $default,) {final _that = this;
switch (_that) {
case _UpdateUserInput():
return $default(_that.name,_that.role);case _:
  throw StateError('Unexpected subclass');

}
}
/// A variant of `when` that fallback to returning `null`
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case _:
///     return null;
/// }
/// ```

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String? name,  Role? role)?  $default,) {final _that = this;
switch (_that) {
case _UpdateUserInput() when $default != null:
return $default(_that.name,_that.role);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _UpdateUserInput implements UpdateUserInput {
  const _UpdateUserInput({this.name, this.role});
  factory _UpdateUserInput.fromJson(Map<String, dynamic> json) => _$UpdateUserInputFromJson(json);

@override final  String? name;
@override final  Role? role;

/// Create a copy of UpdateUserInput
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$UpdateUserInputCopyWith<_UpdateUserInput> get copyWith => __$UpdateUserInputCopyWithImpl<_UpdateUserInput>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$UpdateUserInputToJson(this, );
}

@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _UpdateUserInput&&(identical(other.name, name) || other.name == name)&&(identical(other.role, role) || other.role == role));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
    return Object.hash(runtimeType,name,role);
}

@override
String toString() {
    return 'UpdateUserInput(name: $name, role: $role)';
}


}

/// @nodoc
abstract mixin class _$UpdateUserInputCopyWith<$Res> implements $UpdateUserInputCopyWith<$Res> {
  factory _$UpdateUserInputCopyWith(_UpdateUserInput value, $Res Function(_UpdateUserInput) _then) = __$UpdateUserInputCopyWithImpl;
@override @useResult
$Res call({
 String? name, Role? role
});




}
/// @nodoc
class __$UpdateUserInputCopyWithImpl<$Res>
    implements _$UpdateUserInputCopyWith<$Res> {
  __$UpdateUserInputCopyWithImpl(this._self, this._then);

  final _UpdateUserInput _self;
  final $Res Function(_UpdateUserInput) _then;

/// Create a copy of UpdateUserInput
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? name = freezed,Object? role = freezed,}) {
  return _then(_UpdateUserInput(
name: freezed == name ? _self.name : name // ignore: cast_nullable_to_non_nullable
as String?,role: freezed == role ? _self.role : role // ignore: cast_nullable_to_non_nullable
as Role?,
  ));
}


}


/// @nodoc
mixin _$Dashboard {

 User get user; List<User> get users;
/// Create a copy of Dashboard
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$DashboardCopyWith<Dashboard> get copyWith => _$DashboardCopyWithImpl<Dashboard>(this as Dashboard, _$identity);

  /// Serializes this Dashboard to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  final _this = this as Dashboard;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is Dashboard&&(identical(other.user, _this.user) || other.user == _this.user)&&const DeepCollectionEquality().equals(other.users, _this.users));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
  final _this = this as Dashboard;
  return Object.hash(runtimeType,_this.user,const DeepCollectionEquality().hash(_this.users));
}

@override
String toString() {
  final _this = this as Dashboard;
  return 'Dashboard(user: ${_this.user}, users: ${_this.users})';
}


}

/// @nodoc
abstract mixin class $DashboardCopyWith<$Res>  {
  factory $DashboardCopyWith(Dashboard value, $Res Function(Dashboard) _then) = _$DashboardCopyWithImpl;
@useResult
$Res call({
 User user, List<User> users
});


$UserCopyWith<$Res> get user;

}
/// @nodoc
class _$DashboardCopyWithImpl<$Res>
    implements $DashboardCopyWith<$Res> {
  _$DashboardCopyWithImpl(this._self, this._then);

  final Dashboard _self;
  final $Res Function(Dashboard) _then;

/// Create a copy of Dashboard
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? user = null,Object? users = null,}) {
  return _then(Dashboard(
user: null == user ? _self.user : user // ignore: cast_nullable_to_non_nullable
as User,users: null == users ? _self.users : users // ignore: cast_nullable_to_non_nullable
as List<User>,
  ));
}
/// Create a copy of Dashboard
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$UserCopyWith<$Res> get user {
  
  return $UserCopyWith<$Res>(_self.user, (value) {
    return _then(_self.copyWith(user: value));
  });
}
}


/// Adds pattern-matching-related methods to [Dashboard].
extension DashboardPatterns on Dashboard {
/// A variant of `map` that fallback to returning `orElse`.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case _:
///     return orElse();
/// }
/// ```

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _Dashboard value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _Dashboard() when $default != null:
return $default(_that);case _:
  return orElse();

}
}
/// A `switch`-like method, using callbacks.
///
/// Callbacks receives the raw object, upcasted.
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case final Subclass2 value:
///     return ...;
/// }
/// ```

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _Dashboard value)  $default,){
final _that = this;
switch (_that) {
case _Dashboard():
return $default(_that);case _:
  throw StateError('Unexpected subclass');

}
}
/// A variant of `map` that fallback to returning `null`.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case _:
///     return null;
/// }
/// ```

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _Dashboard value)?  $default,){
final _that = this;
switch (_that) {
case _Dashboard() when $default != null:
return $default(_that);case _:
  return null;

}
}
/// A variant of `when` that fallback to an `orElse` callback.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case _:
///     return orElse();
/// }
/// ```

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( User user,  List<User> users)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _Dashboard() when $default != null:
return $default(_that.user,_that.users);case _:
  return orElse();

}
}
/// A `switch`-like method, using callbacks.
///
/// As opposed to `map`, this offers destructuring.
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case Subclass2(:final field2):
///     return ...;
/// }
/// ```

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( User user,  List<User> users)  $default,) {final _that = this;
switch (_that) {
case _Dashboard():
return $default(_that.user,_that.users);case _:
  throw StateError('Unexpected subclass');

}
}
/// A variant of `when` that fallback to returning `null`
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case _:
///     return null;
/// }
/// ```

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( User user,  List<User> users)?  $default,) {final _that = this;
switch (_that) {
case _Dashboard() when $default != null:
return $default(_that.user,_that.users);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _Dashboard implements Dashboard {
  const _Dashboard({required this.user,  List<User> users = const []}): _users = users;
  factory _Dashboard.fromJson(Map<String, dynamic> json) => _$DashboardFromJson(json);

@override final  User user;
 final  List<User> _users;
@override@JsonKey() List<User> get users {
  if (_users is EqualUnmodifiableListView) return _users;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_users);
}


/// Create a copy of Dashboard
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$DashboardCopyWith<_Dashboard> get copyWith => __$DashboardCopyWithImpl<_Dashboard>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$DashboardToJson(this, );
}

@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _Dashboard&&(identical(other.user, user) || other.user == user)&&const DeepCollectionEquality().equals(other.users, _users));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
    return Object.hash(runtimeType,user,const DeepCollectionEquality().hash(_users));
}

@override
String toString() {
    return 'Dashboard(user: $user, users: $users)';
}


}

/// @nodoc
abstract mixin class _$DashboardCopyWith<$Res> implements $DashboardCopyWith<$Res> {
  factory _$DashboardCopyWith(_Dashboard value, $Res Function(_Dashboard) _then) = __$DashboardCopyWithImpl;
@override @useResult
$Res call({
 User user, List<User> users
});


@override $UserCopyWith<$Res> get user;

}
/// @nodoc
class __$DashboardCopyWithImpl<$Res>
    implements _$DashboardCopyWith<$Res> {
  __$DashboardCopyWithImpl(this._self, this._then);

  final _Dashboard _self;
  final $Res Function(_Dashboard) _then;

/// Create a copy of Dashboard
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? user = null,Object? users = null,}) {
  return _then(_Dashboard(
user: null == user ? _self.user : user // ignore: cast_nullable_to_non_nullable
as User,users: null == users ? _self._users : users // ignore: cast_nullable_to_non_nullable
as List<User>,
  ));
}

/// Create a copy of Dashboard
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$UserCopyWith<$Res> get user {
  
  return $UserCopyWith<$Res>(_self.user, (value) {
    return _then(_self.copyWith(user: value));
  });
}
}


/// @nodoc
mixin _$RenameAndDelete {

 User get updateUser; bool get deletePost;
/// Create a copy of RenameAndDelete
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$RenameAndDeleteCopyWith<RenameAndDelete> get copyWith => _$RenameAndDeleteCopyWithImpl<RenameAndDelete>(this as RenameAndDelete, _$identity);

  /// Serializes this RenameAndDelete to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  final _this = this as RenameAndDelete;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is RenameAndDelete&&(identical(other.updateUser, _this.updateUser) || other.updateUser == _this.updateUser)&&(identical(other.deletePost, _this.deletePost) || other.deletePost == _this.deletePost));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
  final _this = this as RenameAndDelete;
  return Object.hash(runtimeType,_this.updateUser,_this.deletePost);
}

@override
String toString() {
  final _this = this as RenameAndDelete;
  return 'RenameAndDelete(updateUser: ${_this.updateUser}, deletePost: ${_this.deletePost})';
}


}

/// @nodoc
abstract mixin class $RenameAndDeleteCopyWith<$Res>  {
  factory $RenameAndDeleteCopyWith(RenameAndDelete value, $Res Function(RenameAndDelete) _then) = _$RenameAndDeleteCopyWithImpl;
@useResult
$Res call({
 User updateUser, bool deletePost
});


$UserCopyWith<$Res> get updateUser;

}
/// @nodoc
class _$RenameAndDeleteCopyWithImpl<$Res>
    implements $RenameAndDeleteCopyWith<$Res> {
  _$RenameAndDeleteCopyWithImpl(this._self, this._then);

  final RenameAndDelete _self;
  final $Res Function(RenameAndDelete) _then;

/// Create a copy of RenameAndDelete
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? updateUser = null,Object? deletePost = null,}) {
  return _then(RenameAndDelete(
updateUser: null == updateUser ? _self.updateUser : updateUser // ignore: cast_nullable_to_non_nullable
as User,deletePost: null == deletePost ? _self.deletePost : deletePost // ignore: cast_nullable_to_non_nullable
as bool,
  ));
}
/// Create a copy of RenameAndDelete
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$UserCopyWith<$Res> get updateUser {
  
  return $UserCopyWith<$Res>(_self.updateUser, (value) {
    return _then(_self.copyWith(updateUser: value));
  });
}
}


/// Adds pattern-matching-related methods to [RenameAndDelete].
extension RenameAndDeletePatterns on RenameAndDelete {
/// A variant of `map` that fallback to returning `orElse`.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case _:
///     return orElse();
/// }
/// ```

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _RenameAndDelete value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _RenameAndDelete() when $default != null:
return $default(_that);case _:
  return orElse();

}
}
/// A `switch`-like method, using callbacks.
///
/// Callbacks receives the raw object, upcasted.
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case final Subclass2 value:
///     return ...;
/// }
/// ```

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _RenameAndDelete value)  $default,){
final _that = this;
switch (_that) {
case _RenameAndDelete():
return $default(_that);case _:
  throw StateError('Unexpected subclass');

}
}
/// A variant of `map` that fallback to returning `null`.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case _:
///     return null;
/// }
/// ```

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _RenameAndDelete value)?  $default,){
final _that = this;
switch (_that) {
case _RenameAndDelete() when $default != null:
return $default(_that);case _:
  return null;

}
}
/// A variant of `when` that fallback to an `orElse` callback.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case _:
///     return orElse();
/// }
/// ```

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( User updateUser,  bool deletePost)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _RenameAndDelete() when $default != null:
return $default(_that.updateUser,_that.deletePost);case _:
  return orElse();

}
}
/// A `switch`-like method, using callbacks.
///
/// As opposed to `map`, this offers destructuring.
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case Subclass2(:final field2):
///     return ...;
/// }
/// ```

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( User updateUser,  bool deletePost)  $default,) {final _that = this;
switch (_that) {
case _RenameAndDelete():
return $default(_that.updateUser,_that.deletePost);case _:
  throw StateError('Unexpected subclass');

}
}
/// A variant of `when` that fallback to returning `null`
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case _:
///     return null;
/// }
/// ```

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( User updateUser,  bool deletePost)?  $default,) {final _that = this;
switch (_that) {
case _RenameAndDelete() when $default != null:
return $default(_that.updateUser,_that.deletePost);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _RenameAndDelete implements RenameAndDelete {
  const _RenameAndDelete({required this.updateUser, required this.deletePost});
  factory _RenameAndDelete.fromJson(Map<String, dynamic> json) => _$RenameAndDeleteFromJson(json);

@override final  User updateUser;
@override final  bool deletePost;

/// Create a copy of RenameAndDelete
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$RenameAndDeleteCopyWith<_RenameAndDelete> get copyWith => __$RenameAndDeleteCopyWithImpl<_RenameAndDelete>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$RenameAndDeleteToJson(this, );
}

@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _RenameAndDelete&&(identical(other.updateUser, updateUser) || other.updateUser == updateUser)&&(identical(other.deletePost, deletePost) || other.deletePost == deletePost));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
    return Object.hash(runtimeType,updateUser,deletePost);
}

@override
String toString() {
    return 'RenameAndDelete(updateUser: $updateUser, deletePost: $deletePost)';
}


}

/// @nodoc
abstract mixin class _$RenameAndDeleteCopyWith<$Res> implements $RenameAndDeleteCopyWith<$Res> {
  factory _$RenameAndDeleteCopyWith(_RenameAndDelete value, $Res Function(_RenameAndDelete) _then) = __$RenameAndDeleteCopyWithImpl;
@override @useResult
$Res call({
 User updateUser, bool deletePost
});


@override $UserCopyWith<$Res> get updateUser;

}
/// @nodoc
class __$RenameAndDeleteCopyWithImpl<$Res>
    implements _$RenameAndDeleteCopyWith<$Res> {
  __$RenameAndDeleteCopyWithImpl(this._self, this._then);

  final _RenameAndDelete _self;
  final $Res Function(_RenameAndDelete) _then;

/// Create a copy of RenameAndDelete
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? updateUser = null,Object? deletePost = null,}) {
  return _then(_RenameAndDelete(
updateUser: null == updateUser ? _self.updateUser : updateUser // ignore: cast_nullable_to_non_nullable
as User,deletePost: null == deletePost ? _self.deletePost : deletePost // ignore: cast_nullable_to_non_nullable
as bool,
  ));
}

/// Create a copy of RenameAndDelete
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$UserCopyWith<$Res> get updateUser {
  
  return $UserCopyWith<$Res>(_self.updateUser, (value) {
    return _then(_self.copyWith(updateUser: value));
  });
}
}

// dart format on
