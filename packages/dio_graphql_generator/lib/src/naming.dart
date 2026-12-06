import 'package:source_helper/source_helper.dart';

/// Applies a json_annotation `FieldRename` (by enum value name), the same
/// way json_serializable does.
String applyFieldRename(String name, String? rename) => switch (rename) {
  'snake' => name.snake,
  'kebab' => name.kebab,
  'screamingSnake' => name.snake.toUpperCase(),
  'pascal' => name.pascal,
  _ => name,
};

/// `getUser` → `GetUser`.
String pascalCase(String name) => name.pascal;
