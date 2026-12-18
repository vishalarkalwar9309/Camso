import '../core/api/api_client.dart';
import '../models/product.dart';
import '../repositories/product_repository.dart';

class DiscoveryException implements Exception {
  final String message;
  final int? statusCode;

  const DiscoveryException(this.message, {this.statusCode});

  @override
  String toString() => message;
}

class SelectorResult<T> {
  final List<T> items;
  final bool isCompatibilityMatrixPending;
  final String? integrationNotice;

  const SelectorResult({
    required this.items,
    this.isCompatibilityMatrixPending = false,
    this.integrationNotice,
  });
}

class ProductSelectorCriteria {
  final String? productType; // 'tires', 'tracks', or null
  final String? categoryId;
  final String? application;
  final String? equipmentModel;
  final String? size;

  const ProductSelectorCriteria({
    this.productType,
    this.categoryId,
    this.application,
    this.equipmentModel,
    this.size,
  });
}

class ReverseTrackCriteria {
  final String? equipmentModel;
  final String? width;
  final String? pitch;
  final String? links;
  final String? partNumberOrSize;

  const ReverseTrackCriteria({
    this.equipmentModel,
    this.width,
    this.pitch,
    this.links,
    this.partNumberOrSize,
  });
}

class RubberPadCriteria {
  final String? equipmentModel;
  final String? padWidth;
  final String? shoeType;
  final String? attachmentQuery;

  const RubberPadCriteria({
    this.equipmentModel,
    this.padWidth,
    this.shoeType,
    this.attachmentQuery,
  });
}

class SelectorCatalogOptions {
  final List<Map<String, dynamic>> categories;
  final List<String> applications;
  final List<String> equipmentModels;
  final List<String> sizes;
  final List<String> trackWidths;
  final List<String> trackPitches;
  final List<String> trackLinks;
  final List<String> padWidths;
  final List<String> shoeTypes;

  const SelectorCatalogOptions({
    this.categories = const [],
    this.applications = const [],
    this.equipmentModels = const [],
    this.sizes = const [],
    this.trackWidths = const [],
    this.trackPitches = const [],
    this.trackLinks = const [],
    this.padWidths = const [],
    this.shoeTypes = const [],
  });
}

/// Isolated frontend discovery and selector contract service.
///
/// Attempts agreed selector endpoints when available on the backend, and
/// otherwise matches strictly against literal attributes present in the
/// catalogue returned by [ProductRepository] without fabricating compatibility
/// rules or cross-reference mappings.
class ProductDiscoveryService {
  final ProductRepository _productRepository;
  final ApiClient _apiClient;

  ProductDiscoveryService({
    ProductRepository? productRepository,
    ApiClient? apiClient,
  })  : _productRepository = productRepository ?? ProductRepository(),
        _apiClient = apiClient ?? ApiClient();

  /// Load available attribute options strictly from live catalogue data.
  Future<SelectorCatalogOptions> loadCatalogOptions() async {
    try {
      final results = await Future.wait([
        _productRepository.getCategories(),
        _productRepository.getProducts(pageSize: 100),
      ]);

      final categories = results[0] as List<Map<String, dynamic>>;
      final products = results[1] as List<Product>;

      final apps = <String>{};
      final equipment = <String>{};
      final sizes = <String>{};
      final widths = <String>{};
      final pitches = <String>{};
      final links = <String>{};
      final padWidths = <String>{};
      final shoeTypes = <String>{};

      for (final p in products) {
        if (p.isDiscontinued) continue;
        for (final a in p.applications) {
          if (a.trim().isNotEmpty) apps.add(a.trim());
        }
        for (final eq in p.compatibleEquipment) {
          if (eq.trim().isNotEmpty) equipment.add(eq.trim());
        }
        if (p.size.trim().isNotEmpty && p.size != 'Standard') {
          sizes.add(p.size.trim());
        }
        p.specifications.forEach((k, v) {
          final key = k.toLowerCase().trim();
          final val = v.trim();
          if (val.isEmpty) return;
          if (key == 'width' && p.isTrackProduct) widths.add(val);
          if (key == 'pitch') pitches.add(val);
          if (key == 'links') links.add(val);
          if (key == 'pad width') padWidths.add(val);
          if (key == 'shoe type') shoeTypes.add(val);
        });
      }

      List<String> sorted(Set<String> s) => s.toList()..sort();

      return SelectorCatalogOptions(
        categories: categories,
        applications: sorted(apps),
        equipmentModels: sorted(equipment),
        sizes: sorted(sizes),
        trackWidths: sorted(widths),
        trackPitches: sorted(pitches),
        trackLinks: sorted(links),
        padWidths: sorted(padWidths),
        shoeTypes: sorted(shoeTypes),
      );
    } on ProductException catch (e) {
      throw DiscoveryException(e.message, statusCode: e.statusCode);
    } catch (e) {
      throw DiscoveryException('Unable to load selector options: $e');
    }
  }

  /// Product Selector (Feature E).
  Future<SelectorResult<Product>> selectProducts(
    ProductSelectorCriteria criteria,
  ) async {
    try {
      final apiRes = await _trySelectorEndpoint(
        '/selectors/products',
        {
          if (criteria.productType != null && criteria.productType!.isNotEmpty)
            'product_type': criteria.productType!,
          if (criteria.categoryId != null && criteria.categoryId!.isNotEmpty)
            'category': criteria.categoryId!,
          if (criteria.application != null && criteria.application!.isNotEmpty)
            'application': criteria.application!,
          if (criteria.equipmentModel != null && criteria.equipmentModel!.isNotEmpty)
            'equipment': criteria.equipmentModel!,
          if (criteria.size != null && criteria.size!.isNotEmpty)
            'size': criteria.size!,
        },
      );
      if (apiRes != null) {
        return SelectorResult(items: apiRes);
      }

      final products = await _productRepository.getProducts(
        categoryId: criteria.categoryId,
        pageSize: 100,
      );

      final matches = products.where((p) {
        if (p.isDiscontinued) return false;
        if (criteria.productType == 'tires' && !p.isTireProduct) return false;
        if (criteria.productType == 'tracks' && !p.isTrackProduct) return false;
        if (criteria.application != null && criteria.application!.isNotEmpty) {
          final target = criteria.application!.toLowerCase();
          final hasApp = p.applications.any((a) => a.toLowerCase() == target);
          if (!hasApp) return false;
        }
        if (criteria.equipmentModel != null && criteria.equipmentModel!.isNotEmpty) {
          final target = criteria.equipmentModel!.toLowerCase().trim();
          final hasEq = p.compatibleEquipment.any(
            (e) => e.toLowerCase().contains(target),
          );
          if (!hasEq) return false;
        }
        if (criteria.size != null && criteria.size!.isNotEmpty) {
          final target = criteria.size!.toLowerCase().trim();
          if (!p.size.toLowerCase().contains(target)) return false;
        }
        return true;
      }).toList();

      return SelectorResult(
        items: matches,
        isCompatibilityMatrixPending: true,
        integrationNotice:
            'Showing catalogue items matching available product attributes. '
            'Full OEM engineering compatibility rules will activate once the '
            'selector backend service is connected.',
      );
    } on DiscoveryException {
      rethrow;
    } on ProductException catch (e) {
      throw DiscoveryException(e.message, statusCode: e.statusCode);
    } catch (e) {
      throw DiscoveryException('Product selector failed: $e');
    }
  }

  /// Reverse Track Selector (Feature F).
  Future<SelectorResult<Product>> findReplacementTracks(
    ReverseTrackCriteria criteria,
  ) async {
    try {
      final apiRes = await _trySelectorEndpoint(
        '/selectors/reverse-track',
        {
          if (criteria.equipmentModel != null && criteria.equipmentModel!.isNotEmpty)
            'equipment': criteria.equipmentModel!,
          if (criteria.width != null && criteria.width!.isNotEmpty)
            'width': criteria.width!,
          if (criteria.pitch != null && criteria.pitch!.isNotEmpty)
            'pitch': criteria.pitch!,
          if (criteria.links != null && criteria.links!.isNotEmpty)
            'links': criteria.links!,
          if (criteria.partNumberOrSize != null && criteria.partNumberOrSize!.isNotEmpty)
            'q': criteria.partNumberOrSize!,
        },
      );
      if (apiRes != null) {
        return SelectorResult(items: apiRes);
      }

      final products = await _productRepository.getProducts(pageSize: 100);
      final matches = products.where((p) {
        if (p.isDiscontinued || !p.isTrackProduct) return false;

        if (criteria.equipmentModel != null && criteria.equipmentModel!.isNotEmpty) {
          final target = criteria.equipmentModel!.toLowerCase().trim();
          final hasEq = p.compatibleEquipment.any(
            (e) => e.toLowerCase().contains(target),
          );
          if (!hasEq) return false;
        }

        if (criteria.width != null && criteria.width!.isNotEmpty) {
          if (!_matchesSpecValue(p, ['width'], criteria.width!)) return false;
        }

        if (criteria.pitch != null && criteria.pitch!.isNotEmpty) {
          if (!_matchesSpecValue(p, ['pitch'], criteria.pitch!)) return false;
        }

        if (criteria.links != null && criteria.links!.isNotEmpty) {
          if (!_matchesSpecValue(p, ['links'], criteria.links!)) return false;
        }

        if (criteria.partNumberOrSize != null && criteria.partNumberOrSize!.trim().isNotEmpty) {
          final q = criteria.partNumberOrSize!.trim().toLowerCase();
          final match = p.pid.toLowerCase().contains(q) ||
              p.size.toLowerCase().contains(q) ||
              p.name.toLowerCase().contains(q);
          if (!match) return false;
        }

        return true;
      }).toList();

      return SelectorResult(
        items: matches,
        isCompatibilityMatrixPending: true,
        integrationNotice:
            'Showing track products matching literal catalogue dimensions, PID, '
            'or equipment tags. Full OEM replacement cross-reference mappings '
            'are pending backend integration.',
      );
    } on DiscoveryException {
      rethrow;
    } on ProductException catch (e) {
      throw DiscoveryException(e.message, statusCode: e.statusCode);
    } catch (e) {
      throw DiscoveryException('Reverse track lookup failed: $e');
    }
  }

  /// Rubber Pad Selector (Feature G).
  Future<SelectorResult<Product>> findRubberPads(
    RubberPadCriteria criteria,
  ) async {
    try {
      final apiRes = await _trySelectorEndpoint(
        '/selectors/rubber-pads',
        {
          if (criteria.equipmentModel != null && criteria.equipmentModel!.isNotEmpty)
            'equipment': criteria.equipmentModel!,
          if (criteria.padWidth != null && criteria.padWidth!.isNotEmpty)
            'pad_width': criteria.padWidth!,
          if (criteria.shoeType != null && criteria.shoeType!.isNotEmpty)
            'shoe_type': criteria.shoeType!,
          if (criteria.attachmentQuery != null && criteria.attachmentQuery!.isNotEmpty)
            'q': criteria.attachmentQuery!,
        },
      );
      if (apiRes != null) {
        return SelectorResult(items: apiRes);
      }

      final products = await _productRepository.getProducts(pageSize: 100);
      final matches = products.where((p) {
        if (p.isDiscontinued) return false;

        final hasPadAttribute = p.categoryName.toLowerCase().contains('pad') ||
            p.name.toLowerCase().contains('pad') ||
            p.features.any((f) => f.toLowerCase().contains('rubber pad')) ||
            p.specifications.keys.any((k) => k.toLowerCase().contains('pad'));
        if (!hasPadAttribute) return false;

        if (criteria.equipmentModel != null && criteria.equipmentModel!.isNotEmpty) {
          final target = criteria.equipmentModel!.toLowerCase().trim();
          final hasEq = p.compatibleEquipment.any(
            (e) => e.toLowerCase().contains(target),
          );
          if (!hasEq) return false;
        }

        if (criteria.padWidth != null && criteria.padWidth!.isNotEmpty) {
          if (!_matchesSpecValue(p, ['pad width', 'width'], criteria.padWidth!)) {
            return false;
          }
        }

        if (criteria.shoeType != null && criteria.shoeType!.isNotEmpty) {
          if (!_matchesSpecValue(p, ['shoe type'], criteria.shoeType!)) {
            return false;
          }
        }

        if (criteria.attachmentQuery != null && criteria.attachmentQuery!.trim().isNotEmpty) {
          final q = criteria.attachmentQuery!.trim().toLowerCase();
          final text = '${p.name} ${p.pid} ${p.description} ${p.features.join(' ')} ${p.specifications.values.join(' ')}'.toLowerCase();
          if (!text.contains(q)) return false;
        }

        return true;
      }).toList();

      return SelectorResult(
        items: matches,
        isCompatibilityMatrixPending: true,
        integrationNotice:
            'Dedicated rubber pad SKUs and bolt-pattern compatibility rules '
            'require backend selector integration. Results shown reflect only '
            'existing catalogue items with rubber pad attributes.',
      );
    } on DiscoveryException {
      rethrow;
    } on ProductException catch (e) {
      throw DiscoveryException(e.message, statusCode: e.statusCode);
    } catch (e) {
      throw DiscoveryException('Rubber pad lookup failed: $e');
    }
  }

  Future<List<Product>?> _trySelectorEndpoint(
    String path,
    Map<String, String> queryParams,
  ) async {
    final res = await _apiClient.get(
      path,
      queryParams: queryParams,
      timeout: const Duration(seconds: 6),
    );

    if (res.isSuccess && res.data != null) {
      final rawList = res.data is List
          ? res.data as List
          : (res.data is Map && res.data['items'] is List)
              ? res.data['items'] as List
              : (res.data is Map && res.data['products'] is List)
                  ? res.data['products'] as List
                  : null;
      if (rawList != null) {
        return rawList
            .whereType<Map>()
            .map((e) => Product.fromJson(Map<String, dynamic>.from(e)))
            .toList();
      }
    }

    if (res.statusCode == 404 || res.statusCode == 501) {
      return null;
    }

    // If the selector endpoint itself returned an explicit 5xx/network error,
    // allow falling back to ProductRepository only if not configured; otherwise
    // let ProductRepository handle live server connectivity errors.
    return null;
  }

  bool _matchesSpecValue(
    Product product,
    List<String> keys,
    String expected,
  ) {
    final target = _normalizeMeasure(expected);
    for (final entry in product.specifications.entries) {
      final k = entry.key.toLowerCase().trim();
      if (keys.contains(k)) {
        final v = _normalizeMeasure(entry.value);
        if (v == target || v.contains(target)) {
          return true;
        }
      }
    }
    return false;
  }

  String _normalizeMeasure(String value) =>
      value.toLowerCase().replaceAll(RegExp(r'\s+'), '').replaceAll('mm', '');
}
