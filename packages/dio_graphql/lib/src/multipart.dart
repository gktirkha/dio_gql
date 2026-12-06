import 'dart:collection';
import 'dart:convert';

import 'package:dio/dio.dart';

import 'gql_keys.dart';
import 'gql_upload.dart';

/// Result of [extractUploads].
class ExtractedUploads {
  /// Creates an [ExtractedUploads].
  ExtractedUploads(this.variables, this.files);

  /// Variables with every [GqlUpload] replaced by `null`.
  final Map<String, dynamic> variables;

  /// Each upload and the `variables.…` paths it was found at.
  final Map<GqlUpload, List<String>> files;
}

/// Walks [variables], replaces uploads with `null` and records their paths.
///
/// Objects with a `toJson()` method (such as input classes whose nested
/// objects were not converted, which json_serializable does without
/// `explicit_to_json`) are converted so uploads inside them are found too.
ExtractedUploads extractUploads(
  Map<String, dynamic> variables, {
  String root = 'variables',
}) {
  final files = LinkedHashMap<GqlUpload, List<String>>.identity();

  Object? walk(Object? value, String path) {
    if (value is GqlUpload) {
      files.putIfAbsent(value, () => []).add(path);
      return null;
    }
    if (value is Map) {
      return <String, dynamic>{
        for (final e in value.entries)
          e.key.toString(): walk(e.value, '$path.${e.key}'),
      };
    }
    if (value is Iterable) {
      var i = 0;
      return [for (final e in value) walk(e, '$path.${i++}')];
    }
    if (value == null || value is num || value is String || value is bool) {
      return value;
    }
    try {
      // ignore: avoid_dynamic_calls
      return walk((value as dynamic).toJson(), path);
    } on NoSuchMethodError {
      return value;
    }
  }

  final cleaned = walk(variables, root)! as Map<String, dynamic>;
  return ExtractedUploads(cleaned, files);
}

/// Builds a GraphQL multipart request
/// (https://github.com/jaydenseric/graphql-multipart-request-spec), with the
/// field and part names in [keys].
FormData buildMultipartBody(
  Map<String, dynamic> payload,
  Map<GqlUpload, List<String>> files, {
  GqlKeys keys = const GqlKeys(),
}) {
  final map = <String, List<String>>{};
  final parts = <MapEntry<String, MultipartFile>>[];
  var i = 0;
  for (final e in files.entries) {
    final key = '${keys.filePrefix}${i++}${keys.fileSuffix}';
    map[key] = e.value;
    parts.add(MapEntry(key, e.key.toMultipartFile()));
  }
  return FormData()
    ..fields.add(MapEntry(keys.operations, jsonEncode(payload)))
    ..fields.add(MapEntry(keys.map, jsonEncode(map)))
    ..files.addAll(parts);
}
