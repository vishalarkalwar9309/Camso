import 'product.dart';

/// Structured filter & guided-search state across the 5 supported dimensions.
class SearchFilterCriteria {
  final Set<String> categories; // category IDs or slugs
  final Set<String> applicationTypes;
  final Set<String> equipmentModels;
  final Set<String> vehicleModels;
  final Set<String> industrySegments;

  const SearchFilterCriteria({
    this.categories = const {},
    this.applicationTypes = const {},
    this.equipmentModels = const {},
    this.vehicleModels = const {},
    this.industrySegments = const {},
  });

  bool get isEmpty =>
      categories.isEmpty &&
      applicationTypes.isEmpty &&
      equipmentModels.isEmpty &&
      vehicleModels.isEmpty &&
      industrySegments.isEmpty;

  int get totalCount =>
      categories.length +
      applicationTypes.length +
      equipmentModels.length +
      vehicleModels.length +
      industrySegments.length;

  SearchFilterCriteria copyWith({
    Set<String>? categories,
    Set<String>? applicationTypes,
    Set<String>? equipmentModels,
    Set<String>? vehicleModels,
    Set<String>? industrySegments,
  }) {
    return SearchFilterCriteria(
      categories: categories ?? this.categories,
      applicationTypes: applicationTypes ?? this.applicationTypes,
      equipmentModels: equipmentModels ?? this.equipmentModels,
      vehicleModels: vehicleModels ?? this.vehicleModels,
      industrySegments: industrySegments ?? this.industrySegments,
    );
  }
}

/// Popular search suggestions plus optional geographical/region label from API.
class PopularSearchesData {
  final List<String> terms;
  final String? regionLabel;

  const PopularSearchesData({
    this.terms = const [],
    this.regionLabel,
  });
}

/// Image search response wrapper isolating pending backend recognition integration.
class ImageSearchResult {
  final List<Product> items;
  final String? status;
  final List<String> extractedTerms;
  final bool manualSearchSuggested;
  final bool isIntegrationPending;
  final String? message;

  const ImageSearchResult({
    this.items = const [],
    this.status,
    this.extractedTerms = const [],
    this.manualSearchSuggested = false,
    this.isIntegrationPending = false,
    this.message,
  });
}

/// Guided search and filter options populated strictly from backend/catalogue data.
class SearchDiscoveryOptions {
  final List<Map<String, dynamic>> categories;
  final List<String> vehicleModels;
  final List<String> equipmentModels;
  final List<String> applicationTypes;
  final List<String> industrySegments;
  final List<Product> catalogProducts;

  const SearchDiscoveryOptions({
    this.categories = const [],
    this.vehicleModels = const [],
    this.equipmentModels = const [],
    this.applicationTypes = const [],
    this.industrySegments = const [],
    this.catalogProducts = const [],
  });

  List<String> get categoryNames => categories
      .map((c) => c['name']?.toString().trim() ?? '')
      .where((name) => name.isNotEmpty)
      .toList();

  String? categoryIdForName(String? name) {
    if (name == null || name.isEmpty) return null;
    for (final c in categories) {
      if (c['name']?.toString() == name) {
        final id = c['id']?.toString() ?? '';
        final slug = c['slug']?.toString() ?? '';
        return id.isNotEmpty ? id : slug;
      }
    }
    return null;
  }

  String? categoryNameForId(String? idOrSlug) {
    if (idOrSlug == null || idOrSlug.isEmpty) return null;
    for (final c in categories) {
      if (c['id']?.toString() == idOrSlug || c['slug']?.toString() == idOrSlug) {
        return c['name']?.toString();
      }
    }
    return null;
  }

  List<Product> _productsMatching({
    String? categoryName,
    String? applicationType,
    String? equipmentModel,
    String? vehicleModel,
    String? industrySegment,
  }) {
    final catId = categoryIdForName(categoryName);
    return catalogProducts.where((p) {
      if (p.isDiscontinued) return false;
      if (categoryName != null && categoryName.isNotEmpty) {
        final matchesCat = p.categoryName.toLowerCase() == categoryName.toLowerCase() ||
            (catId != null && p.category == catId);
        if (!matchesCat) return false;
      }
      if (applicationType != null && applicationType.isNotEmpty) {
        final target = applicationType.toLowerCase();
        if (!p.applications.any((a) => a.toLowerCase() == target)) return false;
      }
      if (equipmentModel != null && equipmentModel.isNotEmpty) {
        final target = equipmentModel.toLowerCase();
        if (!p.compatibleEquipment.any((e) => e.toLowerCase() == target)) {
          return false;
        }
      }
      if (vehicleModel != null && vehicleModel.isNotEmpty) {
        final val = _specValue(p, ['vehicle model', 'vehicle']);
        if (val == null || val.toLowerCase() != vehicleModel.toLowerCase()) {
          return false;
        }
      }
      if (industrySegment != null && industrySegment.isNotEmpty) {
        final val = _specValue(p, ['industry segment', 'industry']);
        if (val == null || val.toLowerCase() != industrySegment.toLowerCase()) {
          return false;
        }
      }
      return true;
    }).toList();
  }

  List<String> availableApplicationTypes({
    String? categoryName,
    String? industrySegment,
    String? vehicleModel,
  }) {
    if (catalogProducts.isEmpty ||
        (categoryName == null && industrySegment == null && vehicleModel == null)) {
      return applicationTypes;
    }
    final matching = _productsMatching(
      categoryName: categoryName,
      industrySegment: industrySegment,
      vehicleModel: vehicleModel,
    );
    final set = <String>{};
    for (final p in matching) {
      for (final a in p.applications) {
        if (a.trim().isNotEmpty) set.add(a.trim());
      }
    }
    if (set.isEmpty && categoryName == null && industrySegment == null && vehicleModel == null) {
      return applicationTypes;
    }
    return set.toList()..sort();
  }

  List<String> availableEquipmentModels({
    String? categoryName,
    String? applicationType,
    String? vehicleModel,
    String? industrySegment,
  }) {
    if (catalogProducts.isEmpty ||
        (categoryName == null &&
            applicationType == null &&
            vehicleModel == null &&
            industrySegment == null)) {
      return equipmentModels;
    }
    final matching = _productsMatching(
      categoryName: categoryName,
      applicationType: applicationType,
      vehicleModel: vehicleModel,
      industrySegment: industrySegment,
    );
    final set = <String>{};
    for (final p in matching) {
      for (final e in p.compatibleEquipment) {
        if (e.trim().isNotEmpty) set.add(e.trim());
      }
    }
    return set.toList()..sort();
  }

  List<String> availableVehicleModels({
    String? categoryName,
    String? applicationType,
    String? industrySegment,
  }) {
    if (catalogProducts.isEmpty ||
        (categoryName == null && applicationType == null && industrySegment == null)) {
      return vehicleModels;
    }
    final matching = _productsMatching(
      categoryName: categoryName,
      applicationType: applicationType,
      industrySegment: industrySegment,
    );
    final set = <String>{};
    for (final p in matching) {
      final v = _specValue(p, ['vehicle model', 'vehicle']);
      if (v != null && v.isNotEmpty) set.add(v);
    }
    return set.toList()..sort();
  }

  List<String> availableIndustrySegments({
    String? categoryName,
    String? applicationType,
  }) {
    if (catalogProducts.isEmpty ||
        (categoryName == null && applicationType == null)) {
      return industrySegments;
    }
    final matching = _productsMatching(
      categoryName: categoryName,
      applicationType: applicationType,
    );
    final set = <String>{};
    for (final p in matching) {
      final v = _specValue(p, ['industry segment', 'industry']);
      if (v != null && v.isNotEmpty) set.add(v);
    }
    return set.toList()..sort();
  }

  static String? _specValue(Product p, List<String> keys) {
    for (final entry in p.specifications.entries) {
      if (keys.contains(entry.key.toLowerCase().trim())) {
        final v = entry.value.trim();
        if (v.isNotEmpty && v.toUpperCase() != 'N/A') return v;
      }
    }
    return null;
  }

  static bool productMatchesCriteria(Product p, SearchFilterCriteria criteria) {
    if (p.isDiscontinued) return false;
    if (criteria.categories.isNotEmpty) {
      final matchesCat = criteria.categories.any(
        (c) =>
            c.toLowerCase() == p.category.toLowerCase() ||
            c.toLowerCase() == p.categoryName.toLowerCase(),
      );
      if (!matchesCat) return false;
    }
    if (criteria.applicationTypes.isNotEmpty) {
      final lowerApps = p.applications.map((a) => a.toLowerCase().trim()).toSet();
      final matchesApp = criteria.applicationTypes.any(
        (a) => lowerApps.contains(a.toLowerCase().trim()),
      );
      if (!matchesApp) return false;
    }
    if (criteria.equipmentModels.isNotEmpty) {
      final lowerEq = p.compatibleEquipment.map((e) => e.toLowerCase().trim()).toSet();
      final matchesEq = criteria.equipmentModels.any(
        (e) => lowerEq.contains(e.toLowerCase().trim()),
      );
      if (!matchesEq) return false;
    }
    if (criteria.vehicleModels.isNotEmpty) {
      final v = _specValue(p, ['vehicle model', 'vehicle'])?.toLowerCase();
      if (v == null ||
          !criteria.vehicleModels.any((m) => m.toLowerCase().trim() == v)) {
        return false;
      }
    }
    if (criteria.industrySegments.isNotEmpty) {
      final ind = _specValue(p, ['industry segment', 'industry'])?.toLowerCase();
      if (ind == null ||
          !criteria.industrySegments.any((s) => s.toLowerCase().trim() == ind)) {
        return false;
      }
    }
    return true;
  }
}
