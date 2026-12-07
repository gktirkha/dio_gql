/// Marks a top-level or static function that parses [type] from JSON, used
/// for results of that type in place of its `fromJson` constructor.
///
/// Any name works. The function takes the JSON value (such as
/// `Map<String, dynamic>`) and returns [type]:
///
/// ```dart
/// @Deserializer(User)
/// User readUser(Map<String, dynamic> json) => UserMapper.fromMap(json);
/// ```
///
/// The generator finds it in the API's library and the libraries it
/// imports. Lists of [type] map it over each item, unless a
/// [ListDeserializer] is given.
class Deserializer {
  /// Creates a [Deserializer] for [type].
  const Deserializer(this.type);

  /// The type the function returns.
  final Type type;
}

/// Marks a top-level or static function that parses a `List` of [type],
/// used for `List<type>` results in place of mapping [Deserializer] or
/// `fromJson` over each item.
///
/// ```dart
/// @ListDeserializer(User)
/// List<User> readUsers(List<Map<String, dynamic>> json) =>
///     json.map(User.fromJson).toList();
/// ```
class ListDeserializer {
  /// Creates a [ListDeserializer] for [type].
  const ListDeserializer(this.type);

  /// The item type of the list the function returns.
  final Type type;
}

/// Marks a top-level or static function that turns [type] into JSON, used
/// for variables of that type in place of its `toJson` method.
///
/// ```dart
/// @Serializer(UserInput)
/// Map<String, dynamic> writeUser(UserInput user) => user.toMap();
/// ```
class Serializer {
  /// Creates a [Serializer] for [type].
  const Serializer(this.type);

  /// The type the function takes.
  final Type type;
}

/// Marks a top-level or static function that turns a `List` of [type]
/// into JSON, used for list variables in place of mapping [Serializer] or
/// `toJson` over each item.
///
/// ```dart
/// @ListSerializer(UserInput)
/// List<Map<String, dynamic>> writeUsers(List<UserInput> users) =>
///     [for (final u in users) u.toMap()];
/// ```
class ListSerializer {
  /// Creates a [ListSerializer] for [type].
  const ListSerializer(this.type);

  /// The item type of the list the function takes.
  final Type type;
}
