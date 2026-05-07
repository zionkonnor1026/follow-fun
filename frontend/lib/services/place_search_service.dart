import 'package:dio/dio.dart';

class PlaceSuggestion {
  const PlaceSuggestion({
    required this.title,
    required this.address,
    required this.latitude,
    required this.longitude,
    required this.source,
  });

  factory PlaceSuggestion.fromJson(Map<String, dynamic> json) {
    return PlaceSuggestion(
      title: (json['title'] as String?)?.trim().isNotEmpty == true
          ? (json['title'] as String).trim()
          : '位置点',
      address: (json['address'] as String?)?.trim().isNotEmpty == true
          ? (json['address'] as String).trim()
          : '附近位置',
      latitude: _toDouble(json['latitude']) ?? 0,
      longitude: _toDouble(json['longitude']) ?? 0,
      source: (json['source'] as String?)?.trim().isNotEmpty == true
          ? (json['source'] as String).trim()
          : 'search',
    );
  }

  final String title;
  final String address;
  final double latitude;
  final double longitude;
  final String source;

  static double? _toDouble(dynamic value) {
    if (value is num) return value.toDouble();
    if (value is String) return double.tryParse(value);
    return null;
  }
}

class PlaceSearchService {
  PlaceSearchService._();

  static final PlaceSearchService instance = PlaceSearchService._();

  static const String _baseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'http://127.0.0.1:8086/api',
  );

  final Dio _dio = Dio(
    BaseOptions(
      baseUrl: _baseUrl,
      connectTimeout: const Duration(seconds: 12),
      receiveTimeout: const Duration(seconds: 12),
    ),
  );

  Future<List<PlaceSuggestion>> search(String input) async {
    final String query = input.trim();
    if (query.length < 2) return <PlaceSuggestion>[];

    try {
      final Response<dynamic> response = await _dio.get<dynamic>(
        '/places/search',
        queryParameters: <String, dynamic>{'query': query},
      );
      return _parsePlaces(response.data);
    } catch (_) {
      return <PlaceSuggestion>[];
    }
  }

  Future<List<PlaceSuggestion>> nearby({
    required double latitude,
    required double longitude,
  }) async {
    try {
      final Response<dynamic> response = await _dio.get<dynamic>(
        '/places/nearby',
        queryParameters: <String, dynamic>{
          'latitude': latitude,
          'longitude': longitude,
        },
      );
      return _parsePlaces(response.data);
    } catch (_) {
      return <PlaceSuggestion>[];
    }
  }

  List<PlaceSuggestion> _parsePlaces(dynamic payload) {
    final dynamic data = payload is Map<String, dynamic>
        ? payload['data']
        : payload;
    if (data is! List<dynamic>) return <PlaceSuggestion>[];

    return data
        .whereType<Map<String, dynamic>>()
        .map(PlaceSuggestion.fromJson)
        .where(
          (PlaceSuggestion place) =>
              place.latitude != 0 && place.longitude != 0,
        )
        .toList();
  }
}
