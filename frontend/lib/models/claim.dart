import 'dart:typed_data';

import 'document.dart';

enum ClaimStatus {
  submitted,
  underReview,
  informationRequested,
  approved,
  rejected,
  resolved,
  unknown;

  String get label {
    switch (this) {
      case ClaimStatus.submitted:
        return 'Submitted';
      case ClaimStatus.underReview:
        return 'Under Review';
      case ClaimStatus.informationRequested:
        return 'Information Requested';
      case ClaimStatus.approved:
        return 'Approved';
      case ClaimStatus.rejected:
        return 'Rejected';
      case ClaimStatus.resolved:
        return 'Resolved';
      case ClaimStatus.unknown:
        return 'Status Update';
    }
  }

  bool get isHistorical =>
      this == ClaimStatus.approved ||
      this == ClaimStatus.rejected ||
      this == ClaimStatus.resolved;

  static ClaimStatus fromString(String? raw) {
    final normalized = (raw ?? '')
        .trim()
        .toLowerCase()
        .replaceAll('_', ' ')
        .replaceAll('-', ' ');
    if (normalized == 'submitted') return ClaimStatus.submitted;
    if (normalized == 'under review' || normalized == 'in review') {
      return ClaimStatus.underReview;
    }
    if (normalized == 'information requested' ||
        normalized == 'info requested' ||
        normalized == 'action required') {
      return ClaimStatus.informationRequested;
    }
    if (normalized == 'approved') return ClaimStatus.approved;
    if (normalized == 'rejected' || normalized == 'declined') {
      return ClaimStatus.rejected;
    }
    if (normalized == 'resolved' || normalized == 'closed') {
      return ClaimStatus.resolved;
    }
    return ClaimStatus.unknown;
  }
}

enum ClaimAttachmentKind {
  photo,
  invoice;

  String get apiKey =>
      this == ClaimAttachmentKind.photo ? 'PHOTO' : 'INVOICE';
}

class PickedClaimAttachment {
  final Uint8List bytes;
  final String fileName;
  final String extension;
  final String? mimeType;
  final ClaimAttachmentKind kind;
  final double? uploadProgress;
  final String? uploadError;

  const PickedClaimAttachment({
    required this.bytes,
    required this.fileName,
    required this.extension,
    this.mimeType,
    required this.kind,
    this.uploadProgress,
    this.uploadError,
  });

  int get sizeBytes => bytes.length;

  String get formattedSize {
    final kb = bytes.length / 1024;
    if (kb >= 1024) {
      return '${(kb / 1024).toStringAsFixed(1)} MB';
    }
    if (kb >= 1) {
      return '${kb.toStringAsFixed(0)} KB';
    }
    return '${bytes.length} B';
  }

  PickedClaimAttachment copyWith({
    double? uploadProgress,
    String? uploadError,
    bool clearError = false,
  }) {
    return PickedClaimAttachment(
      bytes: bytes,
      fileName: fileName,
      extension: extension,
      mimeType: mimeType,
      kind: kind,
      uploadProgress: uploadProgress ?? this.uploadProgress,
      uploadError: clearError ? null : (uploadError ?? this.uploadError),
    );
  }
}

class ClaimAttachment {
  final String id;
  final String fileName;
  final ClaimAttachmentKind kind;
  final String? fileUrl;
  final String? previewUrl;
  final String? mimeType;
  final int? fileSizeBytes;
  final String fileSize;
  final String? uploadedAt;

  const ClaimAttachment({
    required this.id,
    required this.fileName,
    required this.kind,
    this.fileUrl,
    this.previewUrl,
    this.mimeType,
    this.fileSizeBytes,
    this.fileSize = '—',
    this.uploadedAt,
  });

  bool get hasUrl => fileUrl != null && fileUrl!.trim().isNotEmpty;

  Document toDocument() {
    final dotIdx = fileName.lastIndexOf('.');
    final ext = (dotIdx != -1 && dotIdx < fileName.length - 1)
        ? fileName.substring(dotIdx + 1).toUpperCase()
        : (kind == ClaimAttachmentKind.photo ? 'JPG' : 'PDF');
    return Document(
      id: 'claim_att_$id',
      title: fileName,
      type: kind == ClaimAttachmentKind.photo ? 'Claim Photo' : 'Claim Invoice',
      category: 'claims',
      fileSize: fileSize,
      format: ext,
      date: uploadedAt ?? '',
      version: '1.0',
      description: 'Claim supporting attachment',
      productId: null,
      pages: 1,
      language: 'EN',
      isDownloaded: false,
      downloadUrl: fileUrl,
      fileName: fileName,
      mimeType: mimeType,
      fileSizeBytes: fileSizeBytes,
    );
  }

  factory ClaimAttachment.fromJson(
    Map<String, dynamic> json, {
    required ClaimAttachmentKind fallbackKind,
    int index = 0,
  }) {
    final rawKind = (json['kind'] ?? json['type'] ?? '').toString().toLowerCase();
    final kind = rawKind.contains('invoice') || rawKind.contains('doc')
        ? ClaimAttachmentKind.invoice
        : (rawKind.contains('photo') || rawKind.contains('image')
            ? ClaimAttachmentKind.photo
            : fallbackKind);

    final rawBytes = json['file_size_bytes'] ?? json['size_bytes'];
    final int? parsedBytes = rawBytes is num ? rawBytes.toInt() : null;
    final String sizeLabel;
    if (parsedBytes != null && parsedBytes > 0) {
      sizeLabel = parsedBytes >= 1048576
          ? '${(parsedBytes / 1048576).toStringAsFixed(1)} MB'
          : '${(parsedBytes / 1024).toStringAsFixed(0)} KB';
    } else {
      sizeLabel = json['file_size']?.toString() ?? '—';
    }

    return ClaimAttachment(
      id: (json['id'] ?? 'att_$index').toString(),
      fileName:
          (json['file_name'] ?? json['filename'] ?? json['name'] ?? 'Attachment')
              .toString(),
      kind: kind,
      fileUrl: (json['file_url'] ?? json['download_url'] ?? json['url'])
          ?.toString(),
      previewUrl: (json['preview_url'] ?? json['thumbnail_url'])?.toString(),
      mimeType: json['mime_type']?.toString(),
      fileSizeBytes: parsedBytes,
      fileSize: sizeLabel,
      uploadedAt: json['uploaded_at']?.toString(),
    );
  }
}

class ClaimStatusHistoryItem {
  final ClaimStatus status;
  final String statusLabel;
  final String? timestamp;
  final String? note;
  final String? updatedBy;

  const ClaimStatusHistoryItem({
    required this.status,
    required this.statusLabel,
    this.timestamp,
    this.note,
    this.updatedBy,
  });

  factory ClaimStatusHistoryItem.fromJson(Map<String, dynamic> json) {
    final rawStatus = (json['status'] ?? '').toString().trim();
    final parsed = ClaimStatus.fromString(rawStatus);
    return ClaimStatusHistoryItem(
      status: parsed,
      statusLabel: rawStatus.isNotEmpty ? rawStatus : parsed.label,
      timestamp: (json['timestamp'] ?? json['created_at'] ?? json['updated_at'])
          ?.toString(),
      note: (json['note'] ?? json['explanation'] ?? json['comment'])?.toString(),
      updatedBy: json['updated_by']?.toString(),
    );
  }
}

class ClaimMessage {
  final String id;
  final String senderName;
  final String senderRole;
  final bool isFromCurrentUser;
  final String body;
  final String? sentAt;

  const ClaimMessage({
    required this.id,
    required this.senderName,
    required this.senderRole,
    required this.isFromCurrentUser,
    required this.body,
    this.sentAt,
  });

  factory ClaimMessage.fromJson(Map<String, dynamic> json, int index) {
    final role =
        (json['sender_role'] ?? json['sender_type'] ?? '').toString().trim();
    final normalizedRole = role.toLowerCase();
    final explicitSelf = json['is_from_user'] ?? json['is_self'];
    final bool isSelf = explicitSelf is bool
        ? explicitSelf
        : (normalizedRole == 'dealer' ||
            normalizedRole == 'distributor' ||
            normalizedRole == 'user' ||
            normalizedRole == 'customer');

    return ClaimMessage(
      id: (json['id'] ?? 'msg_$index').toString(),
      senderName: (json['sender_name'] ??
              (isSelf ? 'You' : 'CEAT Administrator'))
          .toString(),
      senderRole: role.isNotEmpty
          ? role
          : (isSelf ? 'Dealer / Partner' : 'CEAT Admin'),
      isFromCurrentUser: isSelf,
      body: (json['body'] ?? json['message'] ?? json['text'] ?? '').toString(),
      sentAt: (json['sent_at'] ?? json['created_at'] ?? json['timestamp'])
          ?.toString(),
    );
  }
}

class ClaimConfig {
  final bool allowMultiplePhotos;
  final int? maxPhotos;
  final List<String>? allowedPhotoExtensions;
  final int? maxPhotoSizeBytes;
  final List<String>? allowedInvoiceExtensions;
  final int? maxInvoiceSizeBytes;
  final Set<String>? requiredFields;
  final bool allowReplies;

  const ClaimConfig({
    this.allowMultiplePhotos = true,
    this.maxPhotos,
    this.allowedPhotoExtensions,
    this.maxPhotoSizeBytes,
    this.allowedInvoiceExtensions,
    this.maxInvoiceSizeBytes,
    this.requiredFields,
    this.allowReplies = true,
  });

  bool isFieldRequired(String fieldKey, {bool defaultValue = false}) {
    if (requiredFields == null) return defaultValue;
    return requiredFields!.contains(fieldKey);
  }

  factory ClaimConfig.fromJson(Map<String, dynamic> json) {
    List<String>? parseList(dynamic raw) {
      if (raw is! List) return null;
      return raw
          .map((e) => e.toString().trim().toLowerCase().replaceAll('.', ''))
          .where((e) => e.isNotEmpty)
          .toList();
    }

    final rawReq = json['required_fields'];
    final Set<String>? reqSet = rawReq is List
        ? rawReq.map((e) => e.toString().trim()).toSet()
        : null;

    return ClaimConfig(
      allowMultiplePhotos: json['allow_multiple_photos'] != false,
      maxPhotos:
          json['max_photos'] is num ? (json['max_photos'] as num).toInt() : null,
      allowedPhotoExtensions: parseList(json['allowed_photo_extensions']),
      maxPhotoSizeBytes: json['max_photo_size_bytes'] is num
          ? (json['max_photo_size_bytes'] as num).toInt()
          : null,
      allowedInvoiceExtensions: parseList(json['allowed_invoice_extensions']),
      maxInvoiceSizeBytes: json['max_invoice_size_bytes'] is num
          ? (json['max_invoice_size_bytes'] as num).toInt()
          : null,
      requiredFields: reqSet,
      allowReplies: json['allow_replies'] != false,
    );
  }
}

class Claim {
  final String id;
  final String claimReference;
  final String? productId;
  final String productName;
  final String? productCode;
  final String? serialNumber;
  final String? invoiceNumber;
  final String description;
  final String? submittedAt;
  final String? updatedAt;
  final ClaimStatus status;
  final String statusLabel;
  final String? statusExplanation;
  final String? outcomeSummary;
  final String? ownerUserId;
  final List<ClaimAttachment> photos;
  final List<ClaimAttachment> invoices;
  final List<ClaimStatusHistoryItem> statusHistory;
  final List<ClaimMessage> messages;
  final bool allowReplies;

  const Claim({
    required this.id,
    required this.claimReference,
    this.productId,
    required this.productName,
    this.productCode,
    this.serialNumber,
    this.invoiceNumber,
    this.description = '',
    this.submittedAt,
    this.updatedAt,
    required this.status,
    required this.statusLabel,
    this.statusExplanation,
    this.outcomeSummary,
    this.ownerUserId,
    this.photos = const [],
    this.invoices = const [],
    this.statusHistory = const [],
    this.messages = const [],
    this.allowReplies = true,
  });

  Claim copyWith({
    List<ClaimMessage>? messages,
    List<ClaimAttachment>? photos,
    List<ClaimAttachment>? invoices,
    ClaimStatus? status,
    String? statusLabel,
  }) {
    return Claim(
      id: id,
      claimReference: claimReference,
      productId: productId,
      productName: productName,
      productCode: productCode,
      serialNumber: serialNumber,
      invoiceNumber: invoiceNumber,
      description: description,
      submittedAt: submittedAt,
      updatedAt: updatedAt,
      status: status ?? this.status,
      statusLabel: statusLabel ?? this.statusLabel,
      statusExplanation: statusExplanation,
      outcomeSummary: outcomeSummary,
      ownerUserId: ownerUserId,
      photos: photos ?? this.photos,
      invoices: invoices ?? this.invoices,
      statusHistory: statusHistory,
      messages: messages ?? this.messages,
      allowReplies: allowReplies,
    );
  }

  factory Claim.fromJson(Map<String, dynamic> json) {
    final rawStatus = (json['status'] ?? 'Submitted').toString().trim();
    final parsedStatus = ClaimStatus.fromString(rawStatus);

    final rawPhotos = json['photos'] ?? json['photographs'];
    final photos = rawPhotos is List
        ? [
            for (int i = 0; i < rawPhotos.length; i++)
              if (rawPhotos[i] is Map)
                ClaimAttachment.fromJson(
                  Map<String, dynamic>.from(rawPhotos[i] as Map),
                  fallbackKind: ClaimAttachmentKind.photo,
                  index: i,
                ),
          ]
        : <ClaimAttachment>[];

    final rawInvoices = json['invoices'] ?? json['documents'];
    final invoices = rawInvoices is List
        ? [
            for (int i = 0; i < rawInvoices.length; i++)
              if (rawInvoices[i] is Map)
                ClaimAttachment.fromJson(
                  Map<String, dynamic>.from(rawInvoices[i] as Map),
                  fallbackKind: ClaimAttachmentKind.invoice,
                  index: i,
                ),
          ]
        : <ClaimAttachment>[];

    final rawHistory = json['status_history'] ?? json['history'];
    final history = rawHistory is List
        ? [
            for (final item in rawHistory)
              if (item is Map)
                ClaimStatusHistoryItem.fromJson(
                  Map<String, dynamic>.from(item),
                ),
          ]
        : <ClaimStatusHistoryItem>[];

    final rawMessages = json['messages'] ?? json['communication'];
    final messages = rawMessages is List
        ? [
            for (int i = 0; i < rawMessages.length; i++)
              if (rawMessages[i] is Map)
                ClaimMessage.fromJson(
                  Map<String, dynamic>.from(rawMessages[i] as Map),
                  i,
                ),
          ]
        : <ClaimMessage>[];

    return Claim(
      id: (json['id'] ?? '').toString(),
      claimReference: (json['claim_reference'] ??
              json['reference'] ??
              json['code'] ??
              json['id'] ??
              'Claim')
          .toString(),
      productId: json['product_id']?.toString(),
      productName: (json['product_name'] ??
              json['product_title'] ??
              json['title'] ??
              'Product')
          .toString(),
      productCode:
          (json['product_code'] ?? json['sku'] ?? json['part_number'])
              ?.toString(),
      serialNumber:
          (json['serial_number'] ?? json['lot_number'])?.toString(),
      invoiceNumber: json['invoice_number']?.toString(),
      description: (json['description'] ?? json['issue_description'] ?? '')
          .toString(),
      submittedAt: (json['submitted_at'] ?? json['created_at'])?.toString(),
      updatedAt: json['updated_at']?.toString(),
      status: parsedStatus,
      statusLabel: rawStatus.isNotEmpty ? rawStatus : parsedStatus.label,
      statusExplanation:
          (json['status_explanation'] ?? json['status_note'])?.toString(),
      outcomeSummary:
          (json['outcome_summary'] ?? json['outcome'] ?? json['resolution'])
              ?.toString(),
      ownerUserId:
          (json['owner_user_id'] ?? json['user_id'] ?? json['submitted_by_id'])
              ?.toString(),
      photos: photos,
      invoices: invoices,
      statusHistory: history,
      messages: messages,
      allowReplies: json['allow_replies'] != false,
    );
  }
}
