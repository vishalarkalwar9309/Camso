import 'product_availability.dart';

class Product {
  final String id, name, pid, category, categoryName, size, description, image;
  final String plyRating, treadDepth, loadIndex, maxLoad, maxSpeed;
  final List<String> features, applications, compatibleEquipment;
  final Map<String, String> specifications;
  final Map<String, String> specTypes;
  final List<String> images;
  final ProductAvailability? availability;
  final String? pidDocumentId;
  final String? pidDocumentUrl;
  final bool isNew, isFeatured, isDiscontinued;
  final double rating;
  final int reviewCount;

  const Product({
    required this.id,
    required this.name,
    required this.pid,
    required this.category,
    required this.categoryName,
    required this.size,
    required this.plyRating,
    required this.treadDepth,
    required this.loadIndex,
    required this.maxLoad,
    required this.maxSpeed,
    required this.description,
    required this.features,
    required this.applications,
    required this.compatibleEquipment,
    required this.specifications,
    this.specTypes = const {},
    this.images = const [],
    this.availability,
    this.pidDocumentId,
    this.pidDocumentUrl,
    required this.image,
    required this.isNew,
    required this.isFeatured,
    this.isDiscontinued = false,
    required this.rating,
    required this.reviewCount,
  });

  List<String> get galleryImages {
    if (images.isNotEmpty) return images;
    if (image.trim().isNotEmpty) return [image];
    return const [];
  }

  bool get isTrackProduct {
    final hay = '${category.toLowerCase()} ${categoryName.toLowerCase()} ${name.toLowerCase()}';
    return hay.contains('track') || hay.contains('excavator');
  }

  bool get isTireProduct => !isTrackProduct;

  static const Set<String> _dimensionSpecKeys = {
    'size',
    'overall diameter',
    'section width',
    'rim diameter',
    'tread depth',
    'tread width',
    'static radius',
    'weight',
    'rim flange',
    'width',
    'pitch',
    'links',
    'track length',
    'lugs per track',
    'sag',
    'pad width',
  };

  static const Set<String> _performanceSpecKeys = {
    'load index',
    'max load',
    'max speed',
  };

  Map<String, String> get dimensionSpecs {
    final result = <String, String>{};
    specifications.forEach((key, value) {
      final type = specTypes[key]?.toUpperCase();
      if (type == 'DIMENSION' ||
          (type == null && _dimensionSpecKeys.contains(key.toLowerCase().trim()))) {
        result[key] = value;
      }
    });
    if (result.isEmpty) {
      if (_hasMeaningfulValue(size) && size != 'Standard') {
        result['Size'] = size;
      }
      if (_hasMeaningfulValue(treadDepth)) {
        result['Tread Depth'] = treadDepth;
      }
    }
    return result;
  }

  Map<String, String> get performanceSpecs {
    final result = <String, String>{};
    specifications.forEach((key, value) {
      final type = specTypes[key]?.toUpperCase();
      if (type == 'PERFORMANCE' ||
          (type == null && _performanceSpecKeys.contains(key.toLowerCase().trim()))) {
        result[key] = value;
      }
    });
    if (!result.containsKey('Load Index') && _hasMeaningfulValue(loadIndex)) {
      result['Load Index'] = loadIndex;
    }
    if (!result.containsKey('Max Load') && _hasMeaningfulValue(maxLoad)) {
      result['Max Load'] = maxLoad;
    }
    if (!result.containsKey('Max Speed') && _hasMeaningfulValue(maxSpeed)) {
      result['Max Speed'] = maxSpeed;
    }
    return result;
  }

  Map<String, String> get technicalSpecs {
    final result = <String, String>{};
    specifications.forEach((key, value) {
      final type = specTypes[key]?.toUpperCase();
      if (type == 'SPECIFICATION' ||
          (type == null &&
              !_dimensionSpecKeys.contains(key.toLowerCase().trim()) &&
              !_performanceSpecKeys.contains(key.toLowerCase().trim()))) {
        result[key] = value;
      }
    });
    if (result.isEmpty && _hasMeaningfulValue(plyRating)) {
      result['Ply Rating'] = plyRating;
    }
    return result;
  }

  static bool _hasMeaningfulValue(String value) {
    final trimmed = value.trim();
    return trimmed.isNotEmpty && trimmed.toUpperCase() != 'N/A';
  }

  Product copyWith({
    String? id,
    String? name,
    String? pid,
    String? category,
    String? categoryName,
    String? size,
    String? plyRating,
    String? treadDepth,
    String? loadIndex,
    String? maxLoad,
    String? maxSpeed,
    String? description,
    List<String>? features,
    List<String>? applications,
    List<String>? compatibleEquipment,
    Map<String, String>? specifications,
    Map<String, String>? specTypes,
    List<String>? images,
    ProductAvailability? availability,
    String? pidDocumentId,
    String? pidDocumentUrl,
    String? image,
    bool? isNew,
    bool? isFeatured,
    bool? isDiscontinued,
    double? rating,
    int? reviewCount,
  }) {
    return Product(
      id: id ?? this.id,
      name: name ?? this.name,
      pid: pid ?? this.pid,
      category: category ?? this.category,
      categoryName: categoryName ?? this.categoryName,
      size: size ?? this.size,
      plyRating: plyRating ?? this.plyRating,
      treadDepth: treadDepth ?? this.treadDepth,
      loadIndex: loadIndex ?? this.loadIndex,
      maxLoad: maxLoad ?? this.maxLoad,
      maxSpeed: maxSpeed ?? this.maxSpeed,
      description: description ?? this.description,
      features: features ?? this.features,
      applications: applications ?? this.applications,
      compatibleEquipment: compatibleEquipment ?? this.compatibleEquipment,
      specifications: specifications ?? this.specifications,
      specTypes: specTypes ?? this.specTypes,
      images: images ?? this.images,
      availability: availability ?? this.availability,
      pidDocumentId: pidDocumentId ?? this.pidDocumentId,
      pidDocumentUrl: pidDocumentUrl ?? this.pidDocumentUrl,
      image: image ?? this.image,
      isNew: isNew ?? this.isNew,
      isFeatured: isFeatured ?? this.isFeatured,
      isDiscontinued: isDiscontinued ?? this.isDiscontinued,
      rating: rating ?? this.rating,
      reviewCount: reviewCount ?? this.reviewCount,
    );
  }

  factory Product.fromJson(Map<String, dynamic> json) {
    final specs = <String, String>{};
    final specTypeMap = <String, String>{};
    if (json['specifications'] is List) {
      for (final s in (json['specifications'] as List)) {
        if (s is Map) {
          final k = s['spec_key'] ?? s['key'] ?? s['specKey'] ?? s['name'];
          final v = s['spec_value'] ?? s['value'] ?? s['specValue'];
          if (k != null && v != null) {
            final keyStr = k.toString().trim();
            final vStr = v.toString().trim();
            final unit = s['unit']?.toString().trim() ?? '';
            final valStr = (unit.isNotEmpty && !vStr.toLowerCase().endsWith(unit.toLowerCase()))
                ? '$vStr $unit'.trim()
                : vStr;
            specs[keyStr] = valStr;
            final rawType = s['spec_type'] ?? s['specType'];
            if (rawType != null && rawType.toString().trim().isNotEmpty) {
              specTypeMap[keyStr] = rawType.toString().trim().toUpperCase();
            }
          }
        }
      }
    } else if (json['specifications'] is Map) {
      (json['specifications'] as Map).forEach((k, v) {
        if (k != null && v != null) {
          specs[k.toString().trim()] = v.toString().trim();
        }
      });
    }

    final imageUrls = <String>[];
    if (json['images'] is List && (json['images'] as List).isNotEmpty) {
      final rawImages = List<dynamic>.from(json['images'] as List);
      rawImages.sort((a, b) {
        final aPrimary = a is Map && a['is_primary'] == true ? 0 : 1;
        final bPrimary = b is Map && b['is_primary'] == true ? 0 : 1;
        if (aPrimary != bPrimary) return aPrimary.compareTo(bPrimary);
        final aOrder = a is Map && a['sort_order'] is num ? (a['sort_order'] as num).toInt() : 0;
        final bOrder = b is Map && b['sort_order'] is num ? (b['sort_order'] as num).toInt() : 0;
        return aOrder.compareTo(bOrder);
      });
      for (final item in rawImages) {
        if (item is Map && item['url'] != null && item['url'].toString().trim().isNotEmpty) {
          imageUrls.add(item['url'].toString().trim());
        } else if (item is String && item.trim().isNotEmpty) {
          imageUrls.add(item.trim());
        }
      }
    }
    if (imageUrls.isEmpty) {
      if (json['image'] is Map && json['image']['url'] != null) {
        final u = json['image']['url'].toString().trim();
        if (u.isNotEmpty) imageUrls.add(u);
      } else if (json['image'] != null && json['image'].toString().trim().isNotEmpty) {
        imageUrls.add(json['image'].toString().trim());
      }
    }
    final img = imageUrls.isNotEmpty ? imageUrls.first : '';

    String? getSpec(List<String> candidateKeys) {
      for (final ck in candidateKeys) {
        for (final entry in specs.entries) {
          final normalizedEntry = entry.key.toLowerCase().replaceAll(RegExp(r'[\s_\-]+'), '');
          final normalizedCandidate = ck.toLowerCase().replaceAll(RegExp(r'[\s_\-]+'), '');
          if (normalizedEntry == normalizedCandidate) {
            return entry.value;
          }
        }
      }
      return null;
    }

    ProductAvailability? parsedAvailability;
    if (json['availability'] is Map) {
      parsedAvailability = ProductAvailability.tryFromJson(
        Map<String, dynamic>.from(json['availability'] as Map),
      );
    } else {
      parsedAvailability = ProductAvailability.tryFromJson(json);
    }

    return Product(
      id: json['id']?.toString() ?? '',
      name: json['name']?.toString() ?? '',
      pid: json['pid']?.toString() ?? '',
      category: json['category_id']?.toString() ??
          (json['category'] is Map
              ? (json['category']['id']?.toString() ?? json['category']['slug']?.toString() ?? '')
              : json['category']?.toString() ?? ''),
      categoryName: json['category'] is Map
          ? (json['category']['name']?.toString() ?? '')
          : (json['categoryName']?.toString() ?? ''),
      size: getSpec(['Size', 'size', 'tire_size']) ?? json['size']?.toString() ?? 'Standard',
      plyRating: getSpec(['Ply Rating', 'ply_rating', 'plyRating']) ?? json['plyRating']?.toString() ?? 'N/A',
      treadDepth: getSpec(['Tread Depth', 'tread_depth', 'treadDepth']) ?? json['treadDepth']?.toString() ?? 'N/A',
      loadIndex: getSpec(['Load Index', 'load_index', 'loadIndex']) ?? json['loadIndex']?.toString() ?? 'N/A',
      maxLoad: getSpec(['Max Load', 'max_load', 'maxLoad']) ?? json['maxLoad']?.toString() ?? 'N/A',
      maxSpeed: getSpec(['Max Speed', 'max_speed', 'maxSpeed']) ?? json['maxSpeed']?.toString() ?? 'N/A',
      description: json['description']?.toString() ?? '',
      features: (json['features'] is List) ? List<String>.from(json['features']) : const [],
      applications: (json['applications'] is List) ? List<String>.from(json['applications']) : const [],
      compatibleEquipment: (json['compatibleEquipment'] is List)
          ? List<String>.from(json['compatibleEquipment'])
          : const [],
      specifications: specs,
      specTypes: specTypeMap,
      images: imageUrls,
      availability: parsedAvailability,
      pidDocumentId: json['pid_document_id']?.toString() ?? json['pidDocumentId']?.toString(),
      pidDocumentUrl: json['pid_document_url']?.toString() ?? json['pidDocumentUrl']?.toString(),
      image: img.isNotEmpty ? img : 'assets/images/camso_default.png',
      isNew: json['isNew'] == true || json['is_new'] == true,
      isFeatured: json['isFeatured'] == true || json['is_featured'] == true,
      isDiscontinued: json['is_active'] == false || json['isDiscontinued'] == true,
      rating: (json['rating'] is num) ? (json['rating'] as num).toDouble() : 4.8,
      reviewCount: (json['reviewCount'] is num) ? (json['reviewCount'] as num).toInt() : 12,
    );
  }
}
