import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

class LocationSuggestion {
  final String title;
  final String subtitle;
  final String fullAddress;

  const LocationSuggestion({
    required this.title,
    required this.subtitle,
    required this.fullAddress,
  });

  @override
  String toString() => fullAddress;
}

class LocationService {
  static final LocationService _instance = LocationService._internal();
  factory LocationService() => _instance;
  LocationService._internal();

  final http.Client _client = http.Client();

  /// Fetches free location suggestions using Photon API (OpenStreetMap data)
  /// with automatic fallback to Nominatim.
  Future<List<LocationSuggestion>> fetchSuggestions(String query) async {
    final cleanQuery = query.trim();
    if (cleanQuery.length < 2) return [];

    // 1. Try Photon API (Free, fast autocomplete for location search)
    try {
      final photonUri = Uri.parse(
        'https://photon.komoot.io/api/?q=${Uri.encodeComponent(cleanQuery)}&limit=6',
      );
      final response = await _client
          .get(photonUri)
          .timeout(const Duration(seconds: 4));

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        final features = data['features'] as List? ?? [];
        final List<LocationSuggestion> suggestions = [];

        for (var feature in features) {
          final props = feature['properties'] as Map<String, dynamic>? ?? {};
          final name = props['name']?.toString() ?? '';
          if (name.isEmpty) continue;

          final city =
              props['city']?.toString() ??
              props['town']?.toString() ??
              props['district']?.toString();
          final state = props['state']?.toString();
          final country = props['country']?.toString();

          final List<String> subtitleParts = [];
          if (city != null && city != name) subtitleParts.add(city);
          if (state != null && state != name && state != city) {
            subtitleParts.add(state);
          }
          if (country != null) subtitleParts.add(country);

          final subtitle = subtitleParts.join(', ');
          final fullAddress = subtitle.isNotEmpty ? '$name, $subtitle' : name;

          suggestions.add(
            LocationSuggestion(
              title: name,
              subtitle: subtitle,
              fullAddress: fullAddress,
            ),
          );
        }

        if (suggestions.isNotEmpty) {
          return suggestions;
        }
      }
    } catch (e) {
      debugPrint('Photon location search error: $e');
    }

    // 2. Fallback to OpenStreetMap Nominatim API
    try {
      final nominatimUri = Uri.parse(
        'https://nominatim.openstreetmap.org/search?q=${Uri.encodeComponent(cleanQuery)}&format=json&addressdetails=1&limit=6',
      );
      final response = await _client
          .get(nominatimUri, headers: {'User-Agent': 'SkillTokApp/1.0'})
          .timeout(const Duration(seconds: 4));

      if (response.statusCode == 200) {
        final List data = json.decode(response.body) as List;
        final List<LocationSuggestion> suggestions = [];

        for (var item in data) {
          final displayName = item['display_name']?.toString() ?? '';
          if (displayName.isEmpty) continue;

          final parts = displayName.split(',').map((e) => e.trim()).toList();
          final title = parts.first;
          final subtitle = parts.skip(1).take(3).join(', ');

          suggestions.add(
            LocationSuggestion(
              title: title,
              subtitle: subtitle,
              fullAddress: displayName,
            ),
          );
        }

        return suggestions;
      }
    } catch (e) {
      debugPrint('Nominatim location search error: $e');
    }

    return [];
  }
}
