import '../core/api/api_client.dart';
import '../models/app_role.dart';

/// Access level required to view and download a document.
enum DocumentAccessLevel {
  public,
  dealer,
  distributor,
  employee,
  oem,
  admin;

  String get label {
    switch (this) {
      case DocumentAccessLevel.public:
        return 'Public';
      case DocumentAccessLevel.dealer:
        return 'Dealer Only';
      case DocumentAccessLevel.distributor:
        return 'Distributor Only';
      case DocumentAccessLevel.employee:
        return 'Employee Only';
      case DocumentAccessLevel.oem:
        return 'OEM Partner Only';
      case DocumentAccessLevel.admin:
        return 'Admin Only';
    }
  }

  /// Check whether an [AppRole] is authorized to access this document level.
  bool isAuthorized(AppRole role) {
    if (this == DocumentAccessLevel.public) return true;
    if (role == AppRole.admin) return true;

    switch (this) {
      case DocumentAccessLevel.dealer:
        return role == AppRole.dealer;
      case DocumentAccessLevel.distributor:
        return role == AppRole.distributor;
      case DocumentAccessLevel.employee:
        return role == AppRole.employee;
      case DocumentAccessLevel.oem:
        return role == AppRole.oemPartner;
      case DocumentAccessLevel.admin:
        return role == AppRole.admin;
      case DocumentAccessLevel.public:
        return true;
    }
  }

  static DocumentAccessLevel fromString(String? value) {
    switch (value?.toLowerCase().trim()) {
      case 'dealer':
        return DocumentAccessLevel.dealer;
      case 'distributor':
        return DocumentAccessLevel.distributor;
      case 'employee':
      case 'internal':
        return DocumentAccessLevel.employee;
      case 'oem':
      case 'oem_partner':
        return DocumentAccessLevel.oem;
      case 'admin':
        return DocumentAccessLevel.admin;
      case 'public':
      default:
        return DocumentAccessLevel.public;
    }
  }
}

class Document {
  final String id;
  final String title;
  final String type;
  final String category;
  final String fileSize;
  final String format;
  final String date;
  final String version;
  final String description;
  final String? productId;
  final int pages;
  final String language;
  final bool isDownloaded;
  final DocumentAccessLevel accessLevel;
  final String? downloadUrl;
  final bool isOfflineDownloadable;
  final String? fileName;
  final String? mimeType;
  final int? fileSizeBytes;

  const Document({
    required this.id,
    required this.title,
    required this.type,
    required this.category,
    required this.fileSize,
    required this.format,
    required this.date,
    required this.version,
    required this.description,
    required this.productId,
    required this.pages,
    required this.language,
    required this.isDownloaded,
    this.accessLevel = DocumentAccessLevel.public,
    this.downloadUrl,
    this.isOfflineDownloadable = true,
    this.fileName,
    this.mimeType,
    this.fileSizeBytes,
  });

  bool get isPublic => accessLevel == DocumentAccessLevel.public;

  bool get isVideo {
    final fmt = format.trim().toUpperCase();
    final t = type.trim().toUpperCase();
    final mime = (mimeType ?? '').trim().toLowerCase();
    final url = (downloadUrl ?? '').trim().toLowerCase();
    final name = (fileName ?? '').trim().toLowerCase();
    return fmt == 'VIDEO' ||
        t == 'VIDEO' ||
        t.contains('VIDEO') ||
        mime.contains('video') ||
        _hasVideoExtension(url) ||
        _hasVideoExtension(name);
  }

  bool get isPdf {
    if (isVideo) return false;
    final fmt = format.trim().toUpperCase();
    final mime = (mimeType ?? '').trim().toLowerCase();
    final url = (downloadUrl ?? '').trim().toLowerCase();
    final name = (fileName ?? '').trim().toLowerCase();
    return fmt == 'PDF' ||
        mime.contains('pdf') ||
        url.contains('.pdf') ||
        name.endsWith('.pdf');
  }

  static bool _hasVideoExtension(String value) {
    if (value.isEmpty) return false;
    final clean = value.split('?').first;
    return clean.endsWith('.mp4') ||
        clean.endsWith('.mov') ||
        clean.endsWith('.m3u8') ||
        clean.endsWith('.webm') ||
        clean.endsWith('.avi') ||
        clean.endsWith('.mkv');
  }

  Document copyWith({
    String? id,
    String? title,
    String? type,
    String? category,
    String? fileSize,
    String? format,
    String? date,
    String? version,
    String? description,
    String? productId,
    int? pages,
    String? language,
    bool? isDownloaded,
    DocumentAccessLevel? accessLevel,
    String? downloadUrl,
    bool? isOfflineDownloadable,
    String? fileName,
    String? mimeType,
    int? fileSizeBytes,
  }) {
    return Document(
      id: id ?? this.id,
      title: title ?? this.title,
      type: type ?? this.type,
      category: category ?? this.category,
      fileSize: fileSize ?? this.fileSize,
      format: format ?? this.format,
      date: date ?? this.date,
      version: version ?? this.version,
      description: description ?? this.description,
      productId: productId ?? this.productId,
      pages: pages ?? this.pages,
      language: language ?? this.language,
      isDownloaded: isDownloaded ?? this.isDownloaded,
      accessLevel: accessLevel ?? this.accessLevel,
      downloadUrl: downloadUrl ?? this.downloadUrl,
      isOfflineDownloadable:
          isOfflineDownloadable ?? this.isOfflineDownloadable,
      fileName: fileName ?? this.fileName,
      mimeType: mimeType ?? this.mimeType,
      fileSizeBytes: fileSizeBytes ?? this.fileSizeBytes,
    );
  }

  factory Document.fromJson(Map<String, dynamic> json) {
    // Inspect nested backend files relation if present
    Map<String, dynamic>? primaryFile;
    Map<String, dynamic>? mediaAsset;
    if (json['files'] is List && (json['files'] as List).isNotEmpty) {
      final rawFiles = (json['files'] as List).whereType<Map>();
      if (rawFiles.isNotEmpty) {
        primaryFile = Map<String, dynamic>.from(rawFiles.first);
        if (primaryFile['media_asset'] is Map) {
          mediaAsset = Map<String, dynamic>.from(primaryFile['media_asset'] as Map);
        }
      }
    }

    final rawSizeBytes = json['file_size_bytes'] ??
        json['size_bytes'] ??
        mediaAsset?['size_bytes'];
    final int? parsedSizeBytes =
        rawSizeBytes is num ? rawSizeBytes.toInt() : null;

    String sizeStr = '1.2 MB';
    if (parsedSizeBytes != null && parsedSizeBytes > 0) {
      if (parsedSizeBytes >= 1024 * 1024) {
        sizeStr = '${(parsedSizeBytes / (1024 * 1024)).toStringAsFixed(1)} MB';
      } else {
        sizeStr = '${(parsedSizeBytes / 1024).toStringAsFixed(0)} KB';
      }
    } else if (json['fileSize'] != null) {
      sizeStr = json['fileSize'].toString();
    }

    final rawDocType =
        (json['document_type'] ?? json['type'])?.toString().trim();
    final resolvedType = _readableDocumentType(rawDocType);
    final resolvedCategory = _resolveCategory(
      explicitCategory: json['category']?.toString(),
      rawDocType: rawDocType,
      readableType: resolvedType,
    );

    final resolvedMime =
        (json['mime_type'] ?? mediaAsset?['mime_type'])?.toString();
    final resolvedUrl = json['url']?.toString() ??
        json['downloadUrl']?.toString() ??
        json['download_url']?.toString() ??
        mediaAsset?['url']?.toString() ??
        (json['id'] != null
            ? '${ApiClient.baseUrl}/documents/${json['id']}/download'
            : null);
    final resolvedFileName = (json['file_name'] ??
            json['filename'] ??
            mediaAsset?['filename'])
        ?.toString();

    String fmt = 'PDF';
    final mime = (resolvedMime ?? '').toLowerCase();
    final docTypeUpper = (rawDocType ?? '').toUpperCase();
    if (mime.contains('video') ||
        docTypeUpper == 'VIDEO' ||
        _hasVideoExtension((resolvedUrl ?? '').toLowerCase()) ||
        _hasVideoExtension((resolvedFileName ?? '').toLowerCase())) {
      fmt = 'VIDEO';
    } else if (mime.contains('pdf')) {
      fmt = 'PDF';
    } else if (mime.contains('image')) {
      fmt = 'IMG';
    } else if (json['format'] != null) {
      fmt = json['format'].toString();
    }

    final derivedAccess = _resolveAccessLevel(
      explicitAccess:
          json['access_level']?.toString() ?? json['accessLevel']?.toString(),
      docTypeUpper: docTypeUpper,
    );

    return Document(
      id: json['id']?.toString() ?? '',
      title: json['title']?.toString() ?? '',
      type: resolvedType,
      category: resolvedCategory,
      fileSize: sizeStr,
      format: fmt,
      date: json['created_at']?.toString().split('T').first ??
          json['date']?.toString() ??
          '2026',
      version: json['version']?.toString() ?? '1.0',
      description: json['description']?.toString() ?? '',
      productId: json['product_id']?.toString() ?? json['productId']?.toString(),
      pages: (json['pages'] is num) ? (json['pages'] as num).toInt() : 4,
      language: json['language']?.toString() ??
          primaryFile?['language_code']?.toString().toUpperCase() ??
          'EN',
      isDownloaded: json['isDownloaded'] == true,
      accessLevel: derivedAccess,
      downloadUrl: resolvedUrl,
      isOfflineDownloadable: json['isOfflineDownloadable'] != false,
      fileName: resolvedFileName,
      mimeType: resolvedMime,
      fileSizeBytes: parsedSizeBytes,
    );
  }

  static DocumentAccessLevel _resolveAccessLevel({
    String? explicitAccess,
    required String docTypeUpper,
  }) {
    if (explicitAccess != null && explicitAccess.trim().isNotEmpty) {
      return DocumentAccessLevel.fromString(explicitAccess);
    }
    return DocumentAccessLevel.public;
  }

  static String _readableDocumentType(String? raw) {
    if (raw == null || raw.isEmpty) return 'Datasheet';
    switch (raw.toUpperCase()) {
      case 'CATALOGUE':
        return 'Catalogue';
      case 'BROCHURE':
        return 'Brochure';
      case 'MANUAL':
        return 'Manual';
      case 'TECHNICAL_GUIDE':
        return 'Technical Guide';
      case 'BULLETIN':
        return 'Technical Bulletin';
      case 'WARRANTY':
        return 'Warranty Document';
      case 'VIDEO':
        return 'Video';
      default:
        return raw;
    }
  }

  static String _resolveCategory({
    String? explicitCategory,
    String? rawDocType,
    required String readableType,
  }) {
    final trimmed = explicitCategory?.trim() ?? '';
    if (trimmed.isNotEmpty) {
      return trimmed;
    }
    final upper = (rawDocType ?? readableType).toUpperCase();
    if (upper.contains('VIDEO')) return 'videos';
    if (upper.contains('MANUAL')) return 'manuals';
    if (upper.contains('MAINTENANCE')) return 'maintenance';
    if (upper.contains('WARRANTY')) return 'warranty';
    if (upper.contains('TECHNICAL') || upper.contains('BULLETIN')) {
      return 'technical';
    }
    if (upper.contains('CATALOGUE') ||
        upper.contains('CATALOG') ||
        upper.contains('BROCHURE')) {
      return 'brochures';
    }
    return 'General';
  }
}