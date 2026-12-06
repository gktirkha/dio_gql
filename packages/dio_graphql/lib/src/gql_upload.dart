import 'package:dio/dio.dart';

/// A file to send as a GraphQL `Upload` variable.
///
/// Use it as a method parameter or as a field of an input class. Requests
/// that contain uploads are sent with the GraphQL multipart request spec.
///
/// Uploads can be sent more than once, so retry and token-refresh
/// interceptors that clone the request work.
final class GqlUpload {
  /// Wraps a Dio [MultipartFile].
  GqlUpload.fromMultipartFile(MultipartFile file) : _file = file;

  /// Creates an upload from bytes in memory.
  factory GqlUpload.fromBytes(
    List<int> bytes, {
    required String filename,
    DioMediaType? contentType,
  }) => GqlUpload.fromMultipartFile(
    MultipartFile.fromBytes(
      bytes,
      filename: filename,
      contentType: contentType,
    ),
  );

  /// Creates an upload from a stream. [data] is called for every send.
  factory GqlUpload.fromStream(
    Stream<List<int>> Function() data,
    int length, {
    required String filename,
    DioMediaType? contentType,
  }) => GqlUpload.fromMultipartFile(
    MultipartFile.fromStream(
      data,
      length,
      filename: filename,
      contentType: contentType,
    ),
  );

  /// Lets json_serializable / freezed input classes hold a [GqlUpload]
  /// field. Uploads only go out, so this always throws.
  factory GqlUpload.fromJson(Object? json) =>
      throw UnsupportedError('GqlUpload cannot be deserialized.');

  final MultipartFile _file;

  /// Creates an upload from a file on disk. Not available on web.
  static Future<GqlUpload> fromPath(
    String path, {
    String? filename,
    DioMediaType? contentType,
  }) async => GqlUpload.fromMultipartFile(
    await MultipartFile.fromFile(
      path,
      filename: filename,
      contentType: contentType,
    ),
  );

  /// File name sent to the server.
  String? get filename => _file.filename;

  /// Length in bytes.
  int get length => _file.length;

  /// Returns this object, so it stays in a `toJson()` map until the request
  /// is built. Lets input classes hold uploads without a converter.
  Object toJson() => this;

  /// A fresh [MultipartFile] for one send.
  MultipartFile toMultipartFile() => _file.clone();
}
