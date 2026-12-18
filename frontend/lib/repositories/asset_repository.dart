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

    // If /assets is not yet mounted on backend (404/501), check optional CMS content key
    if (res.statusCode == 404 || res.statusCode == 501) {
      final cmsRes = await _apiClient.get('/content/asset-library');
      if (cmsRes.isSuccess) {
        final cmsData = cmsRes.data is Map && (cmsRes.data as Map)['content'] != null
            ? (cmsRes.data as Map)['content']
            : cmsRes.data;
        var list = _extractAssetsList(cmsData);
        if (category != null) {
          list = list.where((a) => a.category == category).toList();
        }
        if (query != null && query.trim().isNotEmpty) {
          final q = query.trim().toLowerCase();
          list = list.where((a) {
            return a.title.toLowerCase().contains(q) ||
                a.description.toLowerCase().contains(q) ||
                (a.campaignName?.toLowerCase().contains(q) ?? false);
          }).toList();
        }
        return AssetLibraryResult(assets: list);
      }

      return const AssetLibraryResult(
        assets: [],
        isIntegrationPending: true,
        message:
            'Asset Library endpoint (/api/v1/assets) is awaiting backend integration.',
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
        if (url != null && url.isNotEmpty) return url;
      }
      if (directUrl != null && directUrl.trim().isNotEmpty) {
        return directUrl.trim();
      }
    }

    // If /assets/:id/download isn't implemented (404/501) and a validated direct URL exists
    if ((res.statusCode == 404 || res.statusCode == 501) &&
        directUrl != null &&
        directUrl.trim().isNotEmpty) {
      return directUrl.trim();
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
