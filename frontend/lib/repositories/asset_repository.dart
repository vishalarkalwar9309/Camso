import '../core/api/api_client.dart';
import '../models/brand_asset.dart';

class AssetException implements Exception {
  final String message;
  final int statusCode;
  final bool isNetworkError;

  const AssetException(
    this.message, {
    this.statusCode = 500,
    this.isNetworkError = false,
  });

  @override
  String toString() => message;
}

class AssetLibraryResult {
  final List<BrandAsset> assets;
  final bool isIntegrationPending;
  final String? message;

  const AssetLibraryResult({
    required this.assets,
    this.isIntegrationPending = false,
    this.message,
  });
}

/// Asset Library Data Access Repository.
///
/// Consumes `/api/v1/assets` (and optional CMS `/api/v1/content/asset-library`)
/// without fabricating brand logos, marketing materials, or campaign files.
class AssetRepository {
  final ApiClient _apiClient;

  AssetRepository({ApiClient? apiClient})
      : _apiClient = apiClient ?? ApiClient();

  Future<AssetLibraryResult> getAssets({
    AssetCategory? category,
    String? query,
    int page = 1,
    int pageSize = 50,
  }) async {
    final queryParams = <String, String>{
      'page': page.toString(),
      'pageSize': pageSize.toString(),
    };
    if (category != null) {
      queryParams['category'] = category.apiKey;
    }
    if (query != null && query.trim().isNotEmpty) {
      queryParams['q'] = query.trim();
    }

    final res = await _apiClient.get('/assets', queryParams: queryParams);

    if (res.isSuccess) {
      return AssetLibraryResult(
        assets: _extractAssetsList(res.data),
      );
    }

    // Public/guest users or unauthenticated callers can still browse public brand logos
    if (res.statusCode == 401 &&
        (category == null || category == AssetCategory.logos)) {
      final publicRes = await _apiClient.get('/assets/logos');
      if (publicRes.isSuccess) {
        var logos = _extractAssetsList(publicRes.data);
        final needle = query?.trim().toLowerCase() ?? '';
        if (needle.isNotEmpty) {
          logos = logos
              .where((a) =>
                  a.title.toLowerCase().contains(needle) ||
                  a.description.toLowerCase().contains(needle))
              .toList();
        }
        return AssetLibraryResult(assets: logos);
      }
    }

    if (res.statusCode == 404 || res.statusCode == 501) {
      return const AssetLibraryResult(
        assets: [],
        isIntegrationPending: true,
        message:
            'Asset Library endpoint (/api/v1/assets) is unavailable.',
      );
    }

    if (res.statusCode == 401 || res.statusCode == 403) {
      throw AssetException(
        'Access restricted. Sign in with an approved partner or employee account.',
        statusCode: res.statusCode,
      );
    }

    if (res.statusCode == 0 || res.statusCode == 408) {
      throw AssetException(
        res.errorMessage ?? 'Network connection failed. Could not load assets.',
        statusCode: res.statusCode,
        isNetworkError: true,
      );
    }

    throw AssetException(
      res.errorMessage ?? 'Failed to load Asset Library (${res.statusCode}).',
      statusCode: res.statusCode,
    );
  }

  /// Resolves an authorized download URL for [asset] (or a specific [directUrl]).
  Future<String> resolveDownloadUrl({
    required String assetId,
    String? directUrl,
  }) async {
    final res = await _apiClient.get('/assets/$assetId/download');

    if (res.isSuccess) {
      if (res.data is Map) {
        final map = res.data as Map;
        final url = (map['download_url'] ?? map['url'])?.toString().trim();
        if (url != null && url.isNotEmpty) {
          return ApiClient.resolveUrl(url);
        }
      }
    }

    if (res.statusCode == 404) {
      throw AssetException(
        res.errorMessage ?? 'Asset is currently unavailable.',
        statusCode: 404,
      );
    }

    if (res.statusCode == 403 || res.statusCode == 401) {
      throw AssetException(
        res.errorMessage ??
            'Access restricted. You are not authorized to download this asset.',
        statusCode: res.statusCode,
      );
    }

    if (res.statusCode == 0 || res.statusCode == 408) {
      throw const AssetException(
        'Network connection failed. Connect to the internet to download this asset.',
        statusCode: 0,
        isNetworkError: true,
      );
    }

    throw AssetException(
      res.errorMessage ?? 'Asset download URL is currently unavailable.',
      statusCode: res.statusCode,
    );
  }

  List<BrandAsset> _extractAssetsList(dynamic raw) {
    final List<dynamic> list;
    if (raw is List) {
      list = raw;
    } else if (raw is Map) {
      final candidate = raw['items'] ?? raw['assets'] ?? raw['data'];
      list = candidate is List ? candidate : const [];
    } else {
      list = const [];
    }

    return list
        .whereType<Map>()
        .map((m) => BrandAsset.fromJson(Map<String, dynamic>.from(m)))
        .where((a) => a.title.isNotEmpty)
        .toList();
  }
}
