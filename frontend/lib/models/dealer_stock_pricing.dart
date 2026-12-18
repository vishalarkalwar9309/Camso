import 'document.dart';
import 'product_availability.dart';

class StockReportConfig {
  final List<String> statusOptions;
  final List<String> locationOptions;
  final Set<String> requiredFields;
  final String? notes;

  const StockReportConfig({
    this.statusOptions = const [],
    this.locationOptions = const [],
    this.requiredFields = const {},
    this.notes,
  });

  bool isRequired(String fieldKey, {bool defaultRequired = false}) {
    if (requiredFields.isEmpty) return defaultRequired;
    return requiredFields.contains(fieldKey);
  }

  factory StockReportConfig.fromJson(Map<String, dynamic> json) {
    List<String> stringList(dynamic raw) {
      if (raw is! List) return const [];
      return raw
          .map((e) => e.toString().trim())
          .where((e) => e.isNotEmpty)
          .toList();
    }

    final rawReq = json['required_fields'];
    final reqSet = rawReq is List
        ? rawReq.map((e) => e.toString().trim()).where((e) => e.isNotEmpty).toSet()
        : <String>{};

    return StockReportConfig(
      statusOptions: stringList(json['status_options'] ?? json['statuses']),
      locationOptions: stringList(json['location_options'] ?? json['warehouses']),
      requiredFields: reqSet,
      notes: json['notes']?.toString(),
    );
  }
}

class StockReportSubmissionResult {
  final String id;
  final String reference;
  final String productName;
  final String statusLabel;
  final int? quantity;
  final String? submittedAt;
  final String? message;

  const StockReportSubmissionResult({
    required this.id,
    required this.reference,
    required this.productName,
    required this.statusLabel,
    this.quantity,
    this.submittedAt,
    this.message,
  });

  factory StockReportSubmissionResult.fromJson(Map<String, dynamic> json) {
    final rawQty = json['stock_quantity'] ?? json['quantity'];
    return StockReportSubmissionResult(
      id: (json['id'] ?? '').toString(),
      reference:
          (json['reference'] ?? json['report_reference'] ?? json['id'] ?? 'Submitted')
              .toString(),
      productName: (json['product_name'] ?? '').toString(),
      statusLabel:
          (json['stock_status'] ?? json['status'] ?? 'Recorded').toString(),
      quantity: rawQty is num ? rawQty.toInt() : int.tryParse(rawQty?.toString() ?? ''),
      submittedAt: (json['submitted_at'] ?? json['created_at'])?.toString(),
      message: json['message']?.toString(),
    );
  }
}

class PricingUpdateItem {
  final String id;
  final String? productId;
  final String productName;
  final String? productCode;
  final String region;
  final String currency;
  final double? unitPrice;
  final double? previousPrice;
  final String? formattedPrice;
  final String? effectiveDate;
  final String? expiryDate;
  final String? changeSummary;
  final String? notes;
  final bool isConfirmed;
  final String? statusLabel;

  const PricingUpdateItem({
    required this.id,
    this.productId,
    required this.productName,
    this.productCode,
    this.region = '',
    this.currency = '',
    this.unitPrice,
    this.previousPrice,
    this.formattedPrice,
    this.effectiveDate,
    this.expiryDate,
    this.changeSummary,
    this.notes,
    this.isConfirmed = true,
    this.statusLabel,
  });

  bool get hasCompletePrice =>
      ((unitPrice != null) ||
          (formattedPrice != null && formattedPrice!.trim().isNotEmpty)) &&
      currency.trim().isNotEmpty;

  String get displayPrice {
    if (formattedPrice != null && formattedPrice!.trim().isNotEmpty) {
      return formattedPrice!.trim();
    }
    if (unitPrice != null && currency.trim().isNotEmpty) {
      return '${currency.trim()} ${unitPrice!.toStringAsFixed(2)}';
    }
    if (unitPrice != null) {
      return unitPrice!.toStringAsFixed(2);
    }
    return 'Pricing unavailable';
  }

  String? get displayPreviousPrice {
    if (previousPrice == null) return null;
    if (currency.trim().isNotEmpty) {
      return '${currency.trim()} ${previousPrice!.toStringAsFixed(2)}';
    }
    return previousPrice!.toStringAsFixed(2);
  }

  factory PricingUpdateItem.fromJson(Map<String, dynamic> json) {
    final rawPrice = json['unit_price'] ?? json['price'];
    final rawPrev = json['previous_price'];
    final parsedPrice =
        rawPrice is num ? rawPrice.toDouble() : double.tryParse(rawPrice?.toString() ?? '');
    final parsedPrev =
        rawPrev is num ? rawPrev.toDouble() : double.tryParse(rawPrev?.toString() ?? '');

    final currency = (json['currency'] ?? '').toString().trim();
    final hasValidPricingFields = (parsedPrice != null ||
            (json['formatted_price']?.toString().trim().isNotEmpty ?? false)) &&
        currency.isNotEmpty;

    return PricingUpdateItem(
      id: (json['id'] ?? '').toString(),
      productId: json['product_id']?.toString(),
      productName:
          (json['product_name'] ?? json['title'] ?? 'Product').toString(),
      productCode:
          (json['product_code'] ?? json['pid'] ?? json['sku'])?.toString(),
      region: (json['region'] ?? json['territory'] ?? '').toString().trim(),
      currency: currency,
      unitPrice: parsedPrice,
      previousPrice: parsedPrev,
      formattedPrice: json['formatted_price']?.toString(),
      effectiveDate: json['effective_date']?.toString(),
      expiryDate: json['expiry_date']?.toString(),
      changeSummary:
          (json['change_summary'] ?? json['summary'] ?? json['description'])
              ?.toString(),
      notes: json['notes']?.toString(),
      isConfirmed: json['is_confirmed'] != false && hasValidPricingFields,
      statusLabel: json['status']?.toString(),
    );
  }
}

class PriceSheetDocument {
  final String id;
  final String title;
  final String description;
  final String region;
  final String currency;
  final String? effectiveDate;
  final String format;
  final String fileSize;
  final int? fileSizeBytes;
  final String? fileName;
  final String? downloadUrl;
  final bool isAuthorized;
  final String? accessLabel;

  const PriceSheetDocument({
    required this.id,
    required this.title,
    this.description = '',
    this.region = '',
    this.currency = '',
    this.effectiveDate,
    this.format = 'PDF',
    this.fileSize = '—',
    this.fileSizeBytes,
    this.fileName,
    this.downloadUrl,
    this.isAuthorized = true,
    this.accessLabel,
  });

  bool get isAvailable =>
      downloadUrl != null && downloadUrl!.trim().isNotEmpty;

  Document toDocument() {
    return Document(
      id: 'price_sheet_$id',
      title: title,
      type: 'Price Sheet · $format',
      category: 'pricing',
      fileSize: fileSize,
      format: format,
      date: effectiveDate ?? '',
      version: '1.0',
      description: description.isNotEmpty
          ? description
          : [region, currency].where((s) => s.isNotEmpty).join(' · '),
      productId: null,
      pages: 1,
      language: 'EN',
      isDownloaded: false,
      downloadUrl: downloadUrl,
      fileName: fileName ?? 'price_sheet_$id.${format.toLowerCase()}',
      fileSizeBytes: fileSizeBytes,
    );
  }

  factory PriceSheetDocument.fromJson(Map<String, dynamic> json) {
    final rawBytes = json['file_size_bytes'] ?? json['size_bytes'];
    final int? parsedBytes = rawBytes is num ? rawBytes.toInt() : null;
    final String sizeText;
    if (parsedBytes != null && parsedBytes > 0) {
      sizeText = parsedBytes >= 1048576
          ? '${(parsedBytes / 1048576).toStringAsFixed(1)} MB'
          : '${(parsedBytes / 1024).toStringAsFixed(0)} KB';
    } else {
      sizeText = json['file_size']?.toString() ?? '—';
    }

    return PriceSheetDocument(
      id: (json['id'] ?? '').toString(),
      title: (json['title'] ?? json['name'] ?? '').toString(),
      description: (json['description'] ?? '').toString(),
      region: (json['region'] ?? json['territory'] ?? '').toString().trim(),
      currency: (json['currency'] ?? '').toString().trim(),
      effectiveDate: json['effective_date']?.toString(),
      format: (json['format'] ?? 'PDF').toString().toUpperCase(),
      fileSize: sizeText,
      fileSizeBytes: parsedBytes,
      fileName: (json['file_name'] ?? json['filename'])?.toString(),
      downloadUrl: (json['download_url'] ?? json['url'])?.toString(),
      isAuthorized:
          json['is_authorized'] != false && json['isAuthorized'] != false,
      accessLabel: (json['access_label'] ?? json['access_level'])?.toString(),
    );
  }
}

/// Helper preserving unknown server-supplied stock labels if any.
extension StockStatusDisplay on StockStatus {
  static String formatLabel(StockStatus status, {String? rawLabel}) {
    if (rawLabel != null && rawLabel.trim().isNotEmpty) {
      return rawLabel.trim();
    }
    return status.label;
  }
}
