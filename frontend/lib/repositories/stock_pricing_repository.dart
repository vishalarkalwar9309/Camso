import '../core/api/api_client.dart';
import '../models/dealer_stock_pricing.dart';

class StockPricingException implements Exception {
  final String message;
  final int statusCode;
  final bool isNetworkError;
  final bool isIntegrationPending;

  const StockPricingException(
    this.message, {
    this.statusCode = 500,
    this.isNetworkError = false,
    this.isIntegrationPending = false,
  });

  @override
  String toString() => message;
}

class PricingUpdatesResult {
  final List<PricingUpdateItem> updates;
  final List<String> availableRegions;
  final bool isIntegrationPending;
  final String? message;

  const PricingUpdatesResult({
    required this.updates,
    this.availableRegions = const [],
    this.isIntegrationPending = false,
    this.message,
  });
}

class PriceSheetsResult {
  final List<PriceSheetDocument> sheets;
  final bool isIntegrationPending;
  final String? message;

  const PriceSheetsResult({
    required this.sheets,
    this.isIntegrationPending = false,
    this.message,
  });
}

/// Frontend repository for Dealer Stock Reporting and Distributor Pricing Updates.
///
/// Retains backend integration contracts without implementing inventory allocation,
/// stock calculations, or pricing authorization business logic.
class StockPricingRepository {
  final ApiClient _apiClient;

  StockPricingRepository({ApiClient? apiClient})
      : _apiClient = apiClient ?? ApiClient();

  Future<StockReportConfig?> getStockReportConfig() async {
    final res = await _apiClient.get('/dealer/stock-reports/config');
    if (res.isSuccess && res.data is Map) {
      return StockReportConfig.fromJson(
        Map<String, dynamic>.from(res.data as Map),
      );
    }
    return null;
  }

  Future<StockReportSubmissionResult> submitStockReport({
    String? productId,
    required String productName,
    String? productCode,
    required String stockStatus,
    required int stockQuantity,
    String? leadTime,
    String? location,
    String? notes,
  }) async {
    final payload = <String, dynamic>{
      if (productId != null && productId.trim().isNotEmpty)
        'product_id': productId.trim(),
      'product_name': productName.trim(),
      if (productCode != null && productCode.trim().isNotEmpty)
        'product_code': productCode.trim(),
      'stock_status': stockStatus.trim(),
      'stock_quantity': stockQuantity,
      if (leadTime != null && leadTime.trim().isNotEmpty)
        'lead_time': leadTime.trim(),
      if (location != null && location.trim().isNotEmpty)
        'location': location.trim(),
      if (notes != null && notes.trim().isNotEmpty) 'notes': notes.trim(),
    };

    final res = await _apiClient.post('/dealer/stock-reports', body: payload);

    if (res.isSuccess) {
      final map = res.data is Map
          ? Map<String, dynamic>.from(res.data as Map)
          : <String, dynamic>{};
      return StockReportSubmissionResult.fromJson({
        ...payload,
        ...map,
      });
    }

    if (res.statusCode == 404 || res.statusCode == 501) {
      throw const StockPricingException(
        'Dealer stock reporting endpoint (/api/v1/dealer/stock-reports) is awaiting backend integration.',
        statusCode: 501,
        isIntegrationPending: true,
      );
    }

    if (res.statusCode == 0 || res.statusCode == 408) {
      throw StockPricingException(
        res.errorMessage ?? 'Network connection failed while submitting stock report.',
        statusCode: res.statusCode,
        isNetworkError: true,
      );
    }

    throw StockPricingException(
      res.errorMessage ?? 'Unable to submit stock report (${res.statusCode}).',
      statusCode: res.statusCode,
    );
  }

  Future<PricingUpdatesResult> getPricingUpdates({String? region}) async {
    final res = await _apiClient.get(
      '/distributor/pricing-updates',
      queryParams: region != null && region.trim().isNotEmpty
          ? {'region': region.trim()}
          : null,
    );

    if (res.isSuccess) {
      final List<dynamic> rawList;
      if (res.data is List) {
        rawList = res.data as List;
      } else if (res.data is Map) {
        final candidate = (res.data as Map)['updates'] ??
            (res.data as Map)['pricing_updates'] ??
            (res.data as Map)['items'] ??
            (res.data as Map)['data'];
        rawList = candidate is List ? candidate : const [];
      } else {
        rawList = const [];
      }

      final items = rawList
          .whereType<Map>()
          .map((m) => PricingUpdateItem.fromJson(Map<String, dynamic>.from(m)))
          .toList();

      final regions = items
          .map((e) => e.region)
          .where((r) => r.isNotEmpty)
          .toSet()
          .toList()
        ..sort();

      return PricingUpdatesResult(
        updates: items,
        availableRegions: regions,
      );
    }

    if (res.statusCode == 404 || res.statusCode == 501) {
      return const PricingUpdatesResult(
        updates: [],
        isIntegrationPending: true,
        message:
            'Pricing updates endpoint (/api/v1/distributor/pricing-updates) is awaiting backend integration.',
      );
    }

    if (res.statusCode == 401 || res.statusCode == 403) {
      throw StockPricingException(
        res.errorMessage ??
            'Access restricted. Sign in with an authorized distributor account.',
        statusCode: res.statusCode,
      );
    }

    if (res.statusCode == 0 || res.statusCode == 408) {
      throw StockPricingException(
        res.errorMessage ?? 'Network error while loading pricing updates.',
        statusCode: res.statusCode,
        isNetworkError: true,
      );
    }

    throw StockPricingException(
      res.errorMessage ?? 'Failed to load pricing updates (${res.statusCode}).',
      statusCode: res.statusCode,
    );
  }

  Future<PriceSheetsResult> getPriceSheets({String? region}) async {
    final res = await _apiClient.get(
      '/distributor/price-sheets',
      queryParams: region != null && region.trim().isNotEmpty
          ? {'region': region.trim()}
          : null,
    );

    if (res.isSuccess) {
      final List<dynamic> rawList;
      if (res.data is List) {
        rawList = res.data as List;
      } else if (res.data is Map) {
        final candidate = (res.data as Map)['price_sheets'] ??
            (res.data as Map)['sheets'] ??
            (res.data as Map)['items'] ??
            (res.data as Map)['data'];
        rawList = candidate is List ? candidate : const [];
      } else {
        rawList = const [];
      }

      final sheets = rawList
          .whereType<Map>()
          .map(
            (m) => PriceSheetDocument.fromJson(Map<String, dynamic>.from(m)),
          )
          .where((s) => s.title.isNotEmpty)
          .toList();

      return PriceSheetsResult(sheets: sheets);
    }

    if (res.statusCode == 404 || res.statusCode == 501) {
      return const PriceSheetsResult(
        sheets: [],
        isIntegrationPending: true,
        message:
            'Price sheets endpoint (/api/v1/distributor/price-sheets) is awaiting backend integration.',
      );
    }

    if (res.statusCode == 401 || res.statusCode == 403) {
      throw StockPricingException(
        res.errorMessage ?? 'Price sheet access restricted.',
        statusCode: res.statusCode,
      );
    }

    if (res.statusCode == 0 || res.statusCode == 408) {
      throw StockPricingException(
        res.errorMessage ?? 'Network error while loading price sheets.',
        statusCode: res.statusCode,
        isNetworkError: true,
      );
    }

    throw StockPricingException(
      res.errorMessage ?? 'Failed to load price sheets (${res.statusCode}).',
      statusCode: res.statusCode,
    );
  }

  Future<String> resolvePriceSheetDownloadUrl(PriceSheetDocument sheet) async {
    final res = await _apiClient.get(
      '/distributor/price-sheets/${sheet.id}/download',
    );
    if (res.isSuccess && res.data is Map) {
      final map = res.data as Map;
      final url = (map['download_url'] ?? map['url'])?.toString().trim();
      if (url != null && url.isNotEmpty) return ApiClient.resolveUrl(url);
    }

    if ((res.statusCode == 404 || res.statusCode == 501) && sheet.isAvailable) {
      return sheet.downloadUrl!.trim();
    }
    if (res.isSuccess && sheet.isAvailable) {
      return sheet.downloadUrl!.trim();
    }

    if (res.statusCode == 401 || res.statusCode == 403) {
      throw StockPricingException(
        res.errorMessage ?? 'You are not authorized to download this price sheet.',
        statusCode: res.statusCode,
      );
    }

    throw StockPricingException(
      res.errorMessage ?? 'Price sheet download URL is currently unavailable.',
      statusCode: res.statusCode,
      isNetworkError: res.statusCode == 0 || res.statusCode == 408,
    );
  }
}
