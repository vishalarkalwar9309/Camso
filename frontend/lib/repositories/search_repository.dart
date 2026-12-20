import 'dart:async';
import 'dart:typed_data';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/api/api_client.dart';
import '../data/mock_data.dart' as mock;
import '../models/product.dart';
import '../models/search_discovery_options.dart';

/// Exception thrown when a search operation fails.
class SearchException implements Exception {
  final String message;
  final int statusCode;
  final bool isNetworkError;

  const SearchException(
    this.message, {
    this.statusCode = 500,
    this.isNetworkError = false,
  });

  @override
  String toString() => message;
}

/// Search and Discovery Data Access Repository.
///
/// Implements documented backend endpoints:
/// - GET    /api/v1/search?q=...&category=...&spec_...&page=...&pageSize=...
/// - GET    /api/v1/search/popular
/// - GET    /api/v1/search/recent
/// - DELETE /api/v1/search/recent
/// - GET    /api/v1/search/guided-options (when available)
/// - POST   /api/v1/search/image (when available)
class SearchRepository {
  static const String _recentPrefsKey = 'camso_recent_searches';

  final ApiClient _apiClient;

  SearchRepository({ApiClient? apiClient})
      : _apiClient = apiClient ?? ApiClient();

  final List<String> _localRecent = <String>[];

  /// Execute ranked product search according to the 6 backend priority tiers.
  Future<List<Product>> searchProducts(
    String query, {
    String? categoryId,
    Map<String, String>? specFilters,
    String? equipmentModel,
    String? applicationType,
    String? vehicleModel,
    String? industrySegment,
    String? country,
    int page = 1,
    int pageSize = 20,
  }) async {
    final q = query.trim();
    final hasCategory =
        categoryId != null && categoryId.isNotEmpty && categoryId.toLowerCase() != 'all';
    final hasSpecs = specFilters != null &&
        specFilters.values.any((v) => v.trim().isNotEmpty);
    final hasDirectDims = (equipmentModel != null && equipmentModel.trim().isNotEmpty) ||
        (applicationType != null && applicationType.trim().isNotEmpty) ||
        (vehicleModel != null && vehicleModel.trim().isNotEmpty) ||
        (industrySegment != null && industrySegment.trim().isNotEmpty);

    if (q.isEmpty && !hasCategory && !hasSpecs && !hasDirectDims) return [];

    final queryParams = <String, String>{
      if (q.isNotEmpty) 'q': q,
      'page': page.toString(),
      'pageSize': pageSize.toString(),
    };
    if (hasCategory) {
      queryParams['category'] = categoryId;
    }
    if (equipmentModel != null && equipmentModel.trim().isNotEmpty) {
      queryParams['equipment_model'] = equipmentModel.trim();
    }
    if (applicationType != null && applicationType.trim().isNotEmpty) {
      queryParams['application_type'] = applicationType.trim();
    }
    if (vehicleModel != null && vehicleModel.trim().isNotEmpty) {
      queryParams['vehicle_model'] = vehicleModel.trim();
    }
    if (industrySegment != null && industrySegment.trim().isNotEmpty) {
      queryParams['industry_segment'] = industrySegment.trim();
    }
    if (country != null && country.trim().isNotEmpty) {
      queryParams['country'] = country.trim();
    }
    if (specFilters != null) {
      specFilters.forEach((key, val) {
        if (key.trim().isNotEmpty && val.trim().isNotEmpty) {
          queryParams['spec_${key.trim()}'] = val.trim();
        }
      });
    }

    final res = await _apiClient.get('/search', queryParams: queryParams);

    if (res.isSuccess) {
      if (res.data is Map && (res.data as Map)['items'] is List) {
        final list = (res.data as Map)['items'] as List;
        return list
            .map((item) => Product.fromJson(item as Map<String, dynamic>))
            .toList();
      } else if (res.data is List) {
        return (res.data as List)
            .map((item) => Product.fromJson(item as Map<String, dynamic>))
            .toList();
      }
      return [];
    }

    if (res.statusCode == 0) {
      throw SearchException(
        'Network connection failed. Please check your internet connection.',
        statusCode: 0,
        isNetworkError: true,
      );
    }

    throw SearchException(
      res.errorMessage ?? 'Search failed with status code ${res.statusCode}.',
      statusCode: res.statusCode,
    );
  }

  /// Execute search with structured multi-attribute [SearchFilterCriteria].
  ///
  /// Uses `/api/v1/search` for server-side query + category + spec matching,
  /// then applies client-side multi-select narrowing for attributes present on
  /// the returned product payloads.
  Future<List<Product>> searchWithFilters({
    required String query,
    required SearchFilterCriteria filters,
    String? country,
    int pageSize = 50,
  }) async {
    final singleCategory =
        filters.categories.length == 1 ? filters.categories.first : null;
    final singleVehicle =
        filters.vehicleModels.length == 1 ? filters.vehicleModels.first : null;
    final singleIndustry =
        filters.industrySegments.length == 1 ? filters.industrySegments.first : null;
    final singleEquipment =
        filters.equipmentModels.length == 1 ? filters.equipmentModels.first : null;
    final singleApplication =
        filters.applicationTypes.length == 1 ? filters.applicationTypes.first : null;

    final specFilters = <String, String>{};
    if (singleVehicle != null) specFilters['vehicle_model'] = singleVehicle;
    if (singleIndustry != null) specFilters['industry_segment'] = singleIndustry;

    final results = await searchProducts(
      query,
      categoryId: singleCategory,
      specFilters: specFilters.isNotEmpty ? specFilters : null,
      equipmentModel: singleEquipment,
      applicationType: singleApplication,
      vehicleModel: singleVehicle,
      industrySegment: singleIndustry,
      country: country,
      pageSize: pageSize,
    );

    if (filters.isEmpty) return results;

    return results
        .where((p) => SearchDiscoveryOptions.productMatchesCriteria(p, filters))
        .toList();
  }

  /// Retrieve top aggregated popular search queries (legacy string list helper).
  Future<List<String>> getPopularSearches({
    int limit = 10,
    String? region,
  }) async {
    final data = await getPopularSearchesWithMeta(limit: limit, region: region);
    return data.terms;
  }

  /// Retrieve popular search queries and optional geographical metadata from API.
  ///
  /// Never fabricates hardcoded geographical terms when the backend is unavailable.
  Future<PopularSearchesData> getPopularSearchesWithMeta({
    int limit = 10,
    String? region,
  }) async {
    try {
      final queryParams = <String, String>{
        'limit': limit.toString(),
        if (region != null && region.trim().isNotEmpty) 'region': region.trim(),
      };
      final res = await _apiClient.get(
        '/search/popular',
        queryParams: queryParams,
        timeout: const Duration(milliseconds: 3000),
      );

      if (res.isSuccess && res.data != null) {
        String? regionLabel;
        List<dynamic>? rawList;

        if (res.data is List) {
          rawList = res.data as List;
        } else if (res.data is Map) {
          final map = res.data as Map;
          regionLabel = (map['region'] ?? map['country'] ?? map['location'])?.toString();
          if (map['items'] is List) {
            rawList = map['items'] as List;
          } else if (map['terms'] is List) {
            rawList = map['terms'] as List;
          }
        }

        if (rawList != null) {
          final terms = rawList
              .map((item) {
                if (item is Map && item['query_text'] != null) {
                  return item['query_text'].toString().trim();
                }
                if (item is Map && item['term'] != null) {
                  return item['term'].toString().trim();
                }
                return item.toString().trim();
              })
              .where((s) => s.isNotEmpty)
              .toList();
          return PopularSearchesData(terms: terms, regionLabel: regionLabel);
        }
      }
    } catch (_) {}

    return const PopularSearchesData(terms: []);
  }

  /// Retrieve user recent search queries (API synced + SharedPreferences persisted).
  Future<List<String>> getRecentSearches({int limit = 10}) async {
    try {
      final res = await _apiClient.get(
        '/search/recent',
        queryParams: {'limit': limit.toString()},
        timeout: const Duration(milliseconds: 3000),
      );

      if (res.isSuccess && res.data is List) {
        final list = res.data as List;
        final results = list
            .map((item) {
              if (item is Map && item['query_text'] != null) {
                return item['query_text'].toString().trim();
              }
              return item.toString().trim();
            })
            .where((s) => s.isNotEmpty)
            .toList();

        if (results.isNotEmpty) {
          _localRecent
            ..clear()
            ..addAll(results);
          await _persistRecentLocal(_localRecent);
          return results;
        }
        // Authoritative empty history from server clears stale local cache.
        _localRecent.clear();
        await _persistRecentLocal(const []);
        return const [];
      }
    } catch (_) {}

    if (_localRecent.isEmpty) {
      await _loadRecentFromPrefs();
    }

    return List<String>.from(_localRecent);
  }

  /// Add query to deduplicated recent search cache and persist locally.
  Future<void> addRecentSearch(String term) async {
    final t = term.trim();
    if (t.isEmpty) return;
    _localRecent.removeWhere((item) => item.toLowerCase() == t.toLowerCase());
    _localRecent.insert(0, t);
    if (_localRecent.length > 8) _localRecent.removeLast();
    await _persistRecentLocal(_localRecent);
  }

  /// Clear user's search history locally and on backend when available.
  Future<void> clearRecentSearches() async {
    _localRecent.clear();
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_recentPrefsKey);
    } catch (_) {}
    try {
      await _apiClient.delete(
        '/search/recent',
        timeout: const Duration(milliseconds: 3000),
      );
    } catch (_) {}
  }

  Future<void> _loadRecentFromPrefs() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final saved = prefs.getStringList(_recentPrefsKey);
      if (saved != null && saved.isNotEmpty) {
        _localRecent
          ..clear()
          ..addAll(saved.where((s) => s.trim().isNotEmpty));
      }
    } catch (_) {}
  }

  Future<void> _persistRecentLocal(List<String> items) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setStringList(_recentPrefsKey, items);
    } catch (_) {}
  }

  /// Load available guided search & filter options from backend / catalogue.
  ///
  /// Consumes `/search/guided-options` if supported, and extracts attributes
  /// strictly from live `/categories` and `/products` data without inventing options.
  Future<SearchDiscoveryOptions> getDiscoveryOptions({
    List<Product>? knownProducts,
    List<Map<String, dynamic>>? knownCategories,
    bool skipCatalogueFetch = false,
  }) async {
    final categories = <Map<String, dynamic>>[];
    final productsList = <Product>[];
    final vehicles = <String>{};
    final equipment = <String>{};
    final applications = <String>{};
    final industries = <String>{};

    // 1. Check dedicated guided-options endpoint if configured on backend.
    try {
      final res = await _apiClient.get(
        '/search/guided-options',
        timeout: const Duration(seconds: 4),
      );
      if (res.isSuccess && res.data is Map) {
        final data = res.data as Map;
        if (data['vehicle_models'] is List) {
          for (final v in (data['vehicle_models'] as List)) {
            if (v.toString().trim().isNotEmpty) vehicles.add(v.toString().trim());
          }
        }
        if (data['equipment_models'] is List) {
          for (final e in (data['equipment_models'] as List)) {
            if (e.toString().trim().isNotEmpty) equipment.add(e.toString().trim());
          }
        }
        if (data['application_types'] is List) {
          for (final a in (data['application_types'] as List)) {
            if (a.toString().trim().isNotEmpty) applications.add(a.toString().trim());
          }
        }
        if (data['industry_segments'] is List) {
          for (final i in (data['industry_segments'] as List)) {
            if (i.toString().trim().isNotEmpty) industries.add(i.toString().trim());
          }
        }
        if (data['categories'] is List) {
          for (final c in (data['categories'] as List)) {
            if (c is Map) categories.add(Map<String, dynamic>.from(c));
          }
        }
      }
    } catch (_) {}

    // 2. Fetch live categories if not already populated.
    if (categories.isEmpty && !skipCatalogueFetch) {
      try {
        final catRes = await _apiClient.get(
          '/categories',
          timeout: const Duration(seconds: 6),
        );
        if (catRes.isSuccess && catRes.data is List) {
          for (final c in (catRes.data as List)) {
            if (c is Map) categories.add(Map<String, dynamic>.from(c));
          }
        }
      } catch (_) {}
    }
    if (categories.isEmpty && knownCategories != null && knownCategories.isNotEmpty) {
      categories.addAll(knownCategories);
    }

    // 3. Fetch live products to derive attribute options strictly from real records.
    if (!skipCatalogueFetch) {
      try {
        final prodRes = await _apiClient.get(
          '/products',
          queryParams: const {'page': '1', 'pageSize': '100'},
          timeout: const Duration(seconds: 6),
        );
        if (prodRes.isSuccess && prodRes.data != null) {
          final rawList = prodRes.data is List
              ? prodRes.data as List
              : (prodRes.data is Map && prodRes.data['items'] is List)
                  ? prodRes.data['items'] as List
                  : null;
          if (rawList != null) {
            productsList.addAll(
              rawList.whereType<Map>().map(
                    (m) => Product.fromJson(Map<String, dynamic>.from(m)),
                  ),
            );
          }
        }
      } catch (_) {}
    }
    if (productsList.isEmpty && knownProducts != null && knownProducts.isNotEmpty) {
      productsList.addAll(knownProducts);
    }

    for (final p in productsList) {
      if (p.isDiscontinued) continue;
      for (final a in p.applications) {
        if (a.trim().isNotEmpty) applications.add(a.trim());
      }
      for (final eq in p.compatibleEquipment) {
        if (eq.trim().isNotEmpty) equipment.add(eq.trim());
      }
      p.specifications.forEach((k, v) {
        final key = k.toLowerCase().trim();
        final val = v.trim();
        if (val.isEmpty || val.toUpperCase() == 'N/A') return;
        if (key == 'vehicle model' || key == 'vehicle') vehicles.add(val);
        if (key == 'industry segment' || key == 'industry') industries.add(val);
      });
    }

    List<String> sorted(Set<String> s) => s.toList()..sort();

    return SearchDiscoveryOptions(
      categories: categories,
      vehicleModels: sorted(vehicles),
      equipmentModels: sorted(equipment),
      applicationTypes: sorted(applications),
      industrySegments: sorted(industries),
      catalogProducts: productsList,
    );
  }

  /// Submit selected image to `/api/v1/search/image` via multipart upload.
  ///
  /// Clearly isolates pending backend image-recognition integration when the
  /// endpoint returns 404/501 without fabricating fake product matches.
  Future<ImageSearchResult> searchByImage({
    required Uint8List bytes,
    required String filename,
  }) async {
    if (bytes.isEmpty) {
      throw const SearchException('Selected image is empty or unreadable.', statusCode: 400);
    }

    final res = await _apiClient.postMultipart(
      '/search/image',
      fieldName: 'file',
      bytes: bytes,
      filename: filename,
    );

    if (res.isSuccess) {
      final dataMap = res.data is Map ? Map<String, dynamic>.from(res.data as Map) : null;
      final rawList = res.data is List
          ? res.data as List
          : (dataMap != null && dataMap['items'] is List)
              ? dataMap['items'] as List
              : (dataMap != null && dataMap['products'] is List)
                  ? dataMap['products'] as List
                  : const [];
      final items = rawList
          .whereType<Map>()
          .map((e) => Product.fromJson(Map<String, dynamic>.from(e)))
          .toList();
      final status = dataMap?['status']?.toString();
      final rawTerms = dataMap?['extracted_terms'];
      final extractedTerms = rawTerms is List
          ? rawTerms.map((t) => t.toString().trim()).where((t) => t.isNotEmpty).toList()
          : const <String>[];
      final manualSearch = dataMap?['manual_search'] == true;
      String? msg;
      if (status == 'NO_TEXT') {
        msg = 'No readable tyre size or part code detected in the image. Enter your search manually.';
      } else if (status == 'NO_MATCH') {
        msg = extractedTerms.isNotEmpty
            ? 'Detected "${extractedTerms.join(' ')}" without an exact catalogue match. Try editing the search text.'
            : 'No catalogue matches found for the detected text. Try manual search.';
      }
      return ImageSearchResult(
        items: items,
        status: status,
        extractedTerms: extractedTerms,
        manualSearchSuggested: manualSearch,
        message: msg,
      );
    }

    if (res.statusCode == 404 || res.statusCode == 501) {
      return const ImageSearchResult(
        items: [],
        isIntegrationPending: true,
        message:
            'Image-based product recognition is pending backend integration. '
            'Your selected image was validated and is ready once the image search endpoint is active.',
      );
    }

    if (res.statusCode == 413) {
      throw const SearchException(
        'Selected image exceeds the 5 MB limit. Please choose a smaller image or enter text manually.',
        statusCode: 413,
      );
    }
    if (res.statusCode == 415 || res.statusCode == 422) {
      throw SearchException(
        res.errorMessage ?? 'Unsupported or unreadable image format. Please try JPEG/PNG or manual search.',
        statusCode: res.statusCode,
      );
    }
    if (res.statusCode == 429 || res.statusCode == 503 || res.statusCode == 504) {
      throw const SearchException(
        'Image recognition service is temporarily busy or timed out. Please try manual text search.',
        statusCode: 503,
      );
    }

    if (res.statusCode == 0) {
      throw const SearchException(
        'Network connection failed. Please check your internet connection.',
        statusCode: 0,
        isNetworkError: true,
      );
    }

    throw SearchException(
      res.errorMessage ?? 'Image search failed with status ${res.statusCode}.',
      statusCode: res.statusCode,
    );
  }

  /// Isolated demo search for offline test environments only.
  List<Product> getDemoSearch(String query) {
    final q = query.trim().toLowerCase();
    if (q.isEmpty) return [];
    return mock.products
        .where(
          (p) =>
              !p.isDiscontinued &&
              (p.name.toLowerCase().contains(q) ||
                  p.pid.toLowerCase().contains(q) ||
                  p.categoryName.toLowerCase().contains(q)),
        )
        .toList();
  }
}
