/// Frontend availability data contract for CAMSO products.
///
/// Consumes stock status, distributor availability, and estimated lead times
/// when supplied by the backend API. Never fabricates or assumes stock data.
enum StockStatus {
  inStock,
  lowStock,
  outOfStock,
  madeToOrder,
  unknown;

  static StockStatus fromString(String? raw) {
    final normalized = (raw ?? '').trim().toLowerCase().replaceAll(RegExp(r'[\s_\-]+'), '_');
    switch (normalized) {
      case 'in_stock':
      case 'instock':
      case 'available':
        return StockStatus.inStock;
      case 'low_stock':
      case 'lowstock':
      case 'limited':
        return StockStatus.lowStock;
      case 'out_of_stock':
      case 'outofstock':
      case 'unavailable':
        return StockStatus.outOfStock;
      case 'made_to_order':
      case 'madetoorder':
      case 'backorder':
      case 'on_order':
        return StockStatus.madeToOrder;
      default:
        return StockStatus.unknown;
    }
  }

  String get label {
    switch (this) {
      case StockStatus.inStock:
        return 'In Stock';
      case StockStatus.lowStock:
        return 'Low Stock';
      case StockStatus.outOfStock:
        return 'Out of Stock';
      case StockStatus.madeToOrder:
        return 'Made to Order';
      case StockStatus.unknown:
        return 'Availability Pending';
    }
  }
}

class DistributorAvailability {
  final String distributorId;
  final String distributorName;
  final String? city;
  final String? country;
  final StockStatus status;
  final int? stockQuantity;
  final String? leadTime;

  const DistributorAvailability({
    required this.distributorId,
    required this.distributorName,
    this.city,
    this.country,
    this.status = StockStatus.unknown,
    this.stockQuantity,
    this.leadTime,
  });

  String get locationLabel =>
      [city, country].where((part) => part != null && part.trim().isNotEmpty).join(', ');

  factory DistributorAvailability.fromJson(Map<String, dynamic> json) {
    final qty = json['stock_quantity'] ?? json['quantity'];
    return DistributorAvailability(
      distributorId: (json['distributor_id'] ?? json['id'] ?? '').toString(),
      distributorName: (json['distributor_name'] ?? json['name'] ?? 'Authorized Distributor').toString(),
      city: json['city']?.toString(),
      country: json['country']?.toString(),
      status: StockStatus.fromString(
        (json['stock_status'] ?? json['status'])?.toString(),
      ),
      stockQuantity: qty is num ? qty.toInt() : int.tryParse(qty?.toString() ?? ''),
      leadTime: (json['lead_time'] ?? json['estimated_lead_time'])?.toString(),
    );
  }
}

class ProductAvailability {
  final StockStatus status;
  final String? stockLabel;
  final int? stockQuantity;
  final String? leadTime;
  final List<DistributorAvailability> distributors;
  final String? lastUpdated;

  const ProductAvailability({
    this.status = StockStatus.unknown,
    this.stockLabel,
    this.stockQuantity,
    this.leadTime,
    this.distributors = const [],
    this.lastUpdated,
  });

  bool get hasAnyData =>
      status != StockStatus.unknown ||
      (stockLabel != null && stockLabel!.trim().isNotEmpty) ||
      stockQuantity != null ||
      (leadTime != null && leadTime!.trim().isNotEmpty) ||
      distributors.isNotEmpty;

  String get displayStatus =>
      (stockLabel != null && stockLabel!.trim().isNotEmpty) ? stockLabel!.trim() : status.label;

  static ProductAvailability? tryFromJson(Map<String, dynamic>? json) {
    if (json == null || json.isEmpty) return null;

    final rawStatus = (json['stock_status'] ?? json['availability_status'] ?? json['status'])?.toString();
    final rawLabel = (json['stock_label'] ?? json['availability_label'])?.toString();
    final rawQty = json['stock_quantity'] ?? json['quantity'];
    final rawLead = (json['lead_time'] ?? json['estimated_lead_time'])?.toString();
    final rawUpdated = (json['last_updated'] ?? json['updated_at'])?.toString();

    final rawDistributors = json['distributors'] ?? json['distributor_availability'];
    final parsedDistributors = <DistributorAvailability>[];
    if (rawDistributors is List) {
      for (final item in rawDistributors) {
        if (item is Map) {
          parsedDistributors.add(
            DistributorAvailability.fromJson(Map<String, dynamic>.from(item)),
          );
        }
      }
    }

    final parsed = ProductAvailability(
      status: StockStatus.fromString(rawStatus),
      stockLabel: rawLabel,
      stockQuantity: rawQty is num ? rawQty.toInt() : int.tryParse(rawQty?.toString() ?? ''),
      leadTime: rawLead,
      distributors: parsedDistributors,
      lastUpdated: rawUpdated,
    );

    return parsed.hasAnyData ? parsed : null;
  }
}
