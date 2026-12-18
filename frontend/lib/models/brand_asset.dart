import 'document.dart';

enum AssetCategory {
  logos,
  marketing,
  campaigns,
  launchKits,
  presentations;

  String get label {
    switch (this) {
      case AssetCategory.logos:
        return 'Logos';
      case AssetCategory.marketing:
        return 'Marketing Assets';
      case AssetCategory.campaigns:
        return 'Campaign Material';
      case AssetCategory.launchKits:
        return 'Launch Kits';
      case AssetCategory.presentations:
        return 'Sales Presentations';
    }
  }

  String get apiKey {
    switch (this) {
      case AssetCategory.logos:
        return 'LOGOS';
      case AssetCategory.marketing:
        return 'MARKETING';
      case AssetCategory.campaigns:
        return 'CAMPAIGN';
      case AssetCategory.launchKits:
        return 'LAUNCH_KIT';
      case AssetCategory.presentations:
        return 'PRESENTATION';
    }
  }

  static AssetCategory fromString(String? raw) {
    final normalized = (raw ?? '').trim().toLowerCase();
    if (normalized.contains('logo')) return AssetCategory.logos;
    if (normalized.contains('campaign')) return AssetCategory.campaigns;
    if (normalized.contains('launch') || normalized.contains('kit')) {
      return AssetCategory.launchKits;
    }
    if (normalized.contains('present') ||
        normalized.contains('deck') ||
        normalized.contains('ppt')) {
      return AssetCategory.presentations;
    }
    return AssetCategory.marketing;
  }
}

class AssetVariant {
  final String id;
  final String label;
  final String format;
  final String fileSize;
  final int? fileSizeBytes;
  final String? mimeType;
  final String? fileName;
  final String? downloadUrl;
  final String? previewUrl;

  const AssetVariant({
    required this.id,
    required this.label,
    required this.format,
    required this.fileSize,
    this.fileSizeBytes,
    this.mimeType,
    this.fileName,
    this.downloadUrl,
    this.previewUrl,
  });

  bool get isAvailable =>
      downloadUrl != null && downloadUrl!.trim().isNotEmpty;

  Document toDocument({
    required String parentAssetId,
    required String parentTitle,
    required AssetCategory category,
  }) {
    return Document(
      id: 'asset_${parentAssetId}_var_$id',
      title: '$parentTitle ($label)',
      type: '${category.label} · $format',
      category: category.name,
      fileSize: fileSize,
      format: format,
      date: '2026',
      version: '1.0',
      description: 'Variant: $label',
      productId: null,
      pages: 1,
      language: 'EN',
      isDownloaded: false,
      downloadUrl: downloadUrl,
      fileName: fileName,
      mimeType: mimeType,
      fileSizeBytes: fileSizeBytes,
    );
  }

  factory AssetVariant.fromJson(Map<String, dynamic> json) {
    final bytes = json['file_size_bytes'] ?? json['size_bytes'];
    final int? parsedBytes = bytes is num ? bytes.toInt() : null;
    final format = (json['format'] ?? json['file_type'] ?? 'FILE')
        .toString()
        .toUpperCase();
    return AssetVariant(
      id: json['id']?.toString() ?? format.toLowerCase(),
      label: (json['label'] ?? json['variant'] ?? format).toString(),
      format: format,
      fileSize: BrandAsset.formatBytes(
        parsedBytes,
        fallback: json['fileSize']?.toString() ?? '—',
      ),
      fileSizeBytes: parsedBytes,
      mimeType: json['mime_type']?.toString(),
      fileName: (json['file_name'] ?? json['filename'])?.toString(),
      downloadUrl:
          (json['download_url'] ?? json['downloadUrl'] ?? json['url'])
              ?.toString(),
      previewUrl: (json['preview_url'] ?? json['previewUrl'])?.toString(),
    );
  }
}

class LaunchKitItem {
  final String id;
  final String title;
  final String type;
  final String format;
  final String fileSize;
  final int? fileSizeBytes;
  final String? mimeType;
  final String? fileName;
  final String? downloadUrl;
  final String? previewUrl;
  final bool isAuthorized;

  const LaunchKitItem({
    required this.id,
    required this.title,
    required this.type,
    required this.format,
    required this.fileSize,
    this.fileSizeBytes,
    this.mimeType,
    this.fileName,
    this.downloadUrl,
    this.previewUrl,
    this.isAuthorized = true,
  });

  bool get isAvailable =>
      downloadUrl != null && downloadUrl!.trim().isNotEmpty;

  Document toDocument({required String parentKitId}) {
    return Document(
      id: 'asset_${parentKitId}_kit_$id',
      title: title,
      type: type,
      category: AssetCategory.launchKits.name,
      fileSize: fileSize,
      format: format,
      date: '2026',
      version: '1.0',
      description: 'Included resource in launch kit',
      productId: null,
      pages: 1,
      language: 'EN',
      isDownloaded: false,
      downloadUrl: downloadUrl,
      fileName: fileName,
      mimeType: mimeType,
      fileSizeBytes: fileSizeBytes,
    );
  }

  factory LaunchKitItem.fromJson(Map<String, dynamic> json) {
    final bytes = json['file_size_bytes'] ?? json['size_bytes'];
    final int? parsedBytes = bytes is num ? bytes.toInt() : null;
    final format = (json['format'] ?? json['file_type'] ?? 'FILE')
        .toString()
        .toUpperCase();
    return LaunchKitItem(
      id: json['id']?.toString() ?? '',
      title: (json['title'] ?? json['name'] ?? '').toString(),
      type: (json['type'] ?? 'Kit Resource').toString(),
      format: format,
      fileSize: BrandAsset.formatBytes(
        parsedBytes,
        fallback: json['fileSize']?.toString() ?? '—',
      ),
      fileSizeBytes: parsedBytes,
      mimeType: json['mime_type']?.toString(),
      fileName: (json['file_name'] ?? json['filename'])?.toString(),
      downloadUrl:
          (json['download_url'] ?? json['downloadUrl'] ?? json['url'])
              ?.toString(),
      previewUrl: (json['preview_url'] ?? json['previewUrl'])?.toString(),
      isAuthorized:
          json['is_authorized'] != false && json['isAuthorized'] != false,
    );
  }
}

class BrandAsset {
  final String id;
  final String title;
  final String description;
  final AssetCategory category;
  final String categoryLabel;
  final String format;
  final String fileSize;
  final int? fileSizeBytes;
  final String? mimeType;
  final String? fileName;
  final String? downloadUrl;
  final String? previewUrl;
  final String? thumbnailUrl;
  final String? campaignName;
  final String? kitGroup;
  final String version;
  final String updatedAt;
  final bool isAuthorized;
  final String? accessLabel;
  final List<AssetVariant> variants;
  final List<LaunchKitItem> kitItems;
  final String? bundleDownloadUrl;

  const BrandAsset({
    required this.id,
    required this.title,
    required this.description,
    required this.category,
    required this.categoryLabel,
    required this.format,
    required this.fileSize,
    this.fileSizeBytes,
    this.mimeType,
    this.fileName,
    this.downloadUrl,
    this.previewUrl,
    this.thumbnailUrl,
    this.campaignName,
    this.kitGroup,
    this.version = '1.0',
    this.updatedAt = '',
    this.isAuthorized = true,
    this.accessLabel,
    this.variants = const [],
    this.kitItems = const [],
    this.bundleDownloadUrl,
  });

  bool get isAvailable =>
      (downloadUrl != null && downloadUrl!.trim().isNotEmpty) ||
      variants.any((v) => v.isAvailable);

  bool get hasBundleDownload =>
      bundleDownloadUrl != null && bundleDownloadUrl!.trim().isNotEmpty;

  String? get effectivePreviewUrl {
    if (previewUrl != null && previewUrl!.trim().isNotEmpty) {
      return previewUrl;
    }
    if (thumbnailUrl != null && thumbnailUrl!.trim().isNotEmpty) {
      return thumbnailUrl;
    }
    for (final v in variants) {
      if (v.previewUrl != null && v.previewUrl!.trim().isNotEmpty) {
        return v.previewUrl;
      }
    }
    return null;
  }

  bool get isUnsupportedPreviewFormat {
    final fmt = format.toUpperCase();
    return fmt == 'EPS' || fmt == 'AI' || fmt == 'INDD' || fmt == 'ZIP';
  }

  Document toDocument({bool useBundle = false}) {
    final targetUrl =
        useBundle && hasBundleDownload ? bundleDownloadUrl : downloadUrl;
    final resolvedFormat = useBundle ? 'ZIP' : format;
    return Document(
      id: useBundle ? 'asset_${id}_bundle' : 'asset_$id',
      title: useBundle ? '$title (Complete Kit)' : title,
      type: categoryLabel,
      category: category.name,
      fileSize: fileSize,
      format: resolvedFormat,
      date: updatedAt.isNotEmpty ? updatedAt : '2026',
      version: version,
      description: description,
      productId: null,
      pages: 1,
      language: 'EN',
      isDownloaded: false,
      downloadUrl: targetUrl,
      fileName: fileName,
      mimeType: useBundle ? 'application/zip' : mimeType,
      fileSizeBytes: fileSizeBytes,
    );
  }

  factory BrandAsset.fromJson(Map<String, dynamic> json) {
    final rawCat =
        (json['category'] ?? json['asset_type'] ?? json['type'])?.toString();
    final cat = AssetCategory.fromString(rawCat);
    final rawBytes = json['file_size_bytes'] ?? json['size_bytes'];
    final int? parsedBytes = rawBytes is num ? rawBytes.toInt() : null;

    final rawMime = json['mime_type']?.toString();
    final rawFmt = (json['format'] ?? json['file_type'])?.toString();
    String fmt = (rawFmt != null && rawFmt.trim().isNotEmpty)
        ? rawFmt.trim().toUpperCase()
        : _inferFormatFromMime(rawMime);

    final rawVariants = json['variants'] ?? json['formats'];
    final variants = rawVariants is List
        ? rawVariants
            .whereType<Map>()
            .map((e) => AssetVariant.fromJson(Map<String, dynamic>.from(e)))
            .toList()
        : const <AssetVariant>[];

    final rawKitItems = json['items'] ?? json['kit_items'] ?? json['files'];
    final kitItems = rawKitItems is List
        ? rawKitItems
            .whereType<Map>()
            .map((e) => LaunchKitItem.fromJson(Map<String, dynamic>.from(e)))
            .toList()
        : const <LaunchKitItem>[];

    return BrandAsset(
      id: json['id']?.toString() ?? '',
      title: (json['title'] ?? json['name'] ?? '').toString(),
      description: (json['description'] ?? '').toString(),
      category: cat,
      categoryLabel:
          (json['category_label']?.toString().trim().isNotEmpty == true)
              ? json['category_label'].toString().trim()
              : cat.label,
      format: fmt,
      fileSize: formatBytes(
        parsedBytes,
        fallback: json['fileSize']?.toString() ?? '—',
      ),
      fileSizeBytes: parsedBytes,
      mimeType: rawMime,
      fileName: (json['file_name'] ?? json['filename'])?.toString(),
      downloadUrl:
          (json['download_url'] ?? json['downloadUrl'] ?? json['url'])
              ?.toString(),
      previewUrl: (json['preview_url'] ?? json['previewUrl'])?.toString(),
      thumbnailUrl:
          (json['thumbnail_url'] ?? json['thumbnailUrl'])?.toString(),
      campaignName:
          (json['campaign_name'] ?? json['campaign'])?.toString().trim(),
      kitGroup: (json['kit_group'] ??
              json['launch_name'] ??
              json['product_name'])
          ?.toString()
          .trim(),
      version: json['version']?.toString() ?? '1.0',
      updatedAt: (json['updated_at'] ?? json['created_at'] ?? '')
          .toString()
          .split('T')
          .first,
      isAuthorized:
          json['is_authorized'] != false && json['isAuthorized'] != false,
      accessLabel: (json['access_label'] ?? json['access_level'])?.toString(),
      variants: variants,
      kitItems: kitItems,
      bundleDownloadUrl:
          (json['bundle_download_url'] ?? json['kit_download_url'])
              ?.toString(),
    );
  }

  static String _inferFormatFromMime(String? mime) {
    final m = (mime ?? '').toLowerCase();
    if (m.contains('pdf')) return 'PDF';
    if (m.contains('svg')) return 'SVG';
    if (m.contains('png')) return 'PNG';
    if (m.contains('jpeg') || m.contains('jpg')) return 'JPG';
    if (m.contains('presentation') || m.contains('powerpoint')) return 'PPTX';
    if (m.contains('zip')) return 'ZIP';
    if (m.contains('video')) return 'VIDEO';
    return 'FILE';
  }

  static String formatBytes(int? bytes, {required String fallback}) {
    if (bytes == null || bytes <= 0) return fallback;
    if (bytes >= 1024 * 1024) {
      return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
    }
    if (bytes >= 1024) {
      return '${(bytes / 1024).toStringAsFixed(0)} KB';
    }
    return '$bytes B';
  }
}
