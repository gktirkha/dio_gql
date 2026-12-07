import 'package:dio_graphql/dio_graphql.dart';

/// A hand-written model, without `fromJson` or `toJson`: the annotated
/// functions below parse and send it.
class GeoPoint {
  const GeoPoint(this.lat, this.lng);

  final double lat;
  final double lng;

  @override
  bool operator ==(Object other) =>
      other is GeoPoint && other.lat == lat && other.lng == lng;

  @override
  int get hashCode => Object.hash(lat, lng);

  @override
  String toString() => 'GeoPoint($lat, $lng)';
}

/// Reads `{"lat": 1.5, "lng": 2}` results. Any name works; the annotation
/// is what the generator looks for.
@Deserializer(GeoPoint)
GeoPoint readGeoPoint(Map<String, dynamic> json) =>
    GeoPoint((json['lat'] as num).toDouble(), (json['lng'] as num).toDouble());

/// Sends [GeoPoint] variables.
@Serializer(GeoPoint)
Map<String, dynamic> writeGeoPoint(GeoPoint p) => {'lat': p.lat, 'lng': p.lng};

/// Static methods work too, such as a faster parser for whole lists.
abstract final class GeoParsers {
  @ListDeserializer(GeoPoint)
  static List<GeoPoint> readRoute(List<Map<String, dynamic>> json) => [
    for (final j in json) readGeoPoint(j),
  ];
}
