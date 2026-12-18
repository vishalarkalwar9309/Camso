import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';

import '../models/claim.dart';
import 'search_media_service.dart';

enum ClaimAttachmentFailureReason {
  permissionDenied,
  invalidFile,
  limitExceeded,
  unavailable,
  unknown,
}

class ClaimAttachmentException implements Exception {
  final ClaimAttachmentFailureReason reason;
  final String message;

  const ClaimAttachmentException(this.reason, this.message);

  @override
  String toString() => message;
}

abstract class ClaimAttachmentPicker {
  Future<PickedClaimAttachment?> pickPhoto(
    ImageSource source, {
    ClaimConfig? config,
  });

  Future<List<PickedClaimAttachment>> pickMultiplePhotos({
    ClaimConfig? config,
  });

  Future<PickedClaimAttachment?> pickInvoiceDocument({
    ClaimConfig? config,
  });
}

/// Reuses [ImagePickerService] / `image_picker` cleanly without introducing
/// unconfigured external dependencies, while respecting backend-supplied [ClaimConfig]
/// extension & size constraints when provided.
class DeviceClaimAttachmentPicker implements ClaimAttachmentPicker {
  final ImagePickerService _imagePickerService;
  final ImagePicker _rawPicker;

  DeviceClaimAttachmentPicker({
    ImagePickerService? imagePickerService,
    ImagePicker? rawPicker,
  })  : _imagePickerService = imagePickerService ?? DeviceImagePickerService(),
        _rawPicker = rawPicker ?? ImagePicker();

  String _extensionOf(String filename) {
    final dot = filename.lastIndexOf('.');
    if (dot == -1 || dot >= filename.length - 1) return '';
    return filename.substring(dot + 1).trim().toLowerCase();
  }

  void _validateAgainstConfig({
    required String fileName,
    required int byteLength,
    required ClaimAttachmentKind kind,
    ClaimConfig? config,
  }) {
    if (byteLength <= 0) {
      throw const ClaimAttachmentException(
        ClaimAttachmentFailureReason.invalidFile,
        'The selected file is empty or unreadable.',
      );
    }

    final ext = _extensionOf(fileName);
    if (config == null) return;

    final allowedExts = kind == ClaimAttachmentKind.photo
        ? config.allowedPhotoExtensions
        : config.allowedInvoiceExtensions;
    if (allowedExts != null &&
        allowedExts.isNotEmpty &&
        (ext.isEmpty || !allowedExts.contains(ext))) {
      throw ClaimAttachmentException(
        ClaimAttachmentFailureReason.invalidFile,
        'Unsupported file type${ext.isNotEmpty ? ' (.$ext)' : ''}. Supported types: ${allowedExts.map((e) => '.$e').join(', ')}',
      );
    }

    final maxBytes = kind == ClaimAttachmentKind.photo
        ? config.maxPhotoSizeBytes
        : config.maxInvoiceSizeBytes;
    if (maxBytes != null && maxBytes > 0 && byteLength > maxBytes) {
      final maxMb = (maxBytes / (1024 * 1024)).toStringAsFixed(1);
      throw ClaimAttachmentException(
        ClaimAttachmentFailureReason.limitExceeded,
        'Selected file exceeds the maximum allowed size ($maxMb MB).',
      );
    }
  }

  @override
  Future<PickedClaimAttachment?> pickPhoto(
    ImageSource source, {
    ClaimConfig? config,
  }) async {
    try {
      final picked = await _imagePickerService.pickImage(source);
      if (picked == null) return null;

      _validateAgainstConfig(
        fileName: picked.filename,
        byteLength: picked.bytes.length,
        kind: ClaimAttachmentKind.photo,
        config: config,
      );

      final ext = _extensionOf(picked.filename);
      return PickedClaimAttachment(
        bytes: picked.bytes,
        fileName: picked.filename,
        extension: ext.isNotEmpty ? ext : 'jpg',
        kind: ClaimAttachmentKind.photo,
      );
    } on ImagePickException catch (e) {
      final reason = switch (e.reason) {
        ImagePickFailureReason.permissionDenied =>
          ClaimAttachmentFailureReason.permissionDenied,
        ImagePickFailureReason.invalidFile =>
          ClaimAttachmentFailureReason.invalidFile,
        ImagePickFailureReason.unavailable =>
          ClaimAttachmentFailureReason.unavailable,
        ImagePickFailureReason.unknown => ClaimAttachmentFailureReason.unknown,
      };
      throw ClaimAttachmentException(reason, e.message);
    }
  }

  @override
  Future<List<PickedClaimAttachment>> pickMultiplePhotos({
    ClaimConfig? config,
  }) async {
    try {
      final files = await _rawPicker.pickMultiImage(
        maxWidth: 1600,
        maxHeight: 1600,
        imageQuality: 85,
      );
      if (files.isEmpty) return [];

      final results = <PickedClaimAttachment>[];
      for (final file in files) {
        final name =
            file.name.trim().isNotEmpty ? file.name.trim() : 'claim_photo.jpg';
        final bytes = await file.readAsBytes();
        _validateAgainstConfig(
          fileName: name,
          byteLength: bytes.length,
          kind: ClaimAttachmentKind.photo,
          config: config,
        );
        final ext = _extensionOf(name);
        results.add(
          PickedClaimAttachment(
            bytes: bytes,
            fileName: name,
            extension: ext.isNotEmpty ? ext : 'jpg',
            kind: ClaimAttachmentKind.photo,
          ),
        );
      }
      return results;
    } on ClaimAttachmentException {
      rethrow;
    } on PlatformException catch (e) {
      final code = e.code.toLowerCase();
      if (code.contains('permission') || code.contains('denied')) {
        throw const ClaimAttachmentException(
          ClaimAttachmentFailureReason.permissionDenied,
          'Photo library permission was denied. Enable it in device settings to attach photographs.',
        );
      }
      throw ClaimAttachmentException(
        ClaimAttachmentFailureReason.unknown,
        e.message ?? 'Unable to select photographs.',
      );
    } catch (e) {
      throw ClaimAttachmentException(
        ClaimAttachmentFailureReason.unknown,
        'Unable to select photographs: $e',
      );
    }
  }

  @override
  Future<PickedClaimAttachment?> pickInvoiceDocument({
    ClaimConfig? config,
  }) async {
    try {
      final file = await _rawPicker.pickMedia();
      if (file == null) return null;

      final name = file.name.trim().isNotEmpty ? file.name.trim() : 'invoice';
      final bytes = await file.readAsBytes();
      _validateAgainstConfig(
        fileName: name,
        byteLength: bytes.length,
        kind: ClaimAttachmentKind.invoice,
        config: config,
      );
      final ext = _extensionOf(name);
      return PickedClaimAttachment(
        bytes: bytes,
        fileName: name,
        extension: ext,
        mimeType: file.mimeType,
        kind: ClaimAttachmentKind.invoice,
      );
    } on ClaimAttachmentException {
      rethrow;
    } on PlatformException catch (e) {
      final code = e.code.toLowerCase();
      if (code.contains('permission') || code.contains('denied')) {
        throw const ClaimAttachmentException(
          ClaimAttachmentFailureReason.permissionDenied,
          'Storage/media permission was denied. Enable access in device settings to attach invoices.',
        );
      }
      throw ClaimAttachmentException(
        ClaimAttachmentFailureReason.unknown,
        e.message ?? 'Unable to select invoice document.',
      );
    } catch (e) {
      throw ClaimAttachmentException(
        ClaimAttachmentFailureReason.unknown,
        'Unable to select invoice document: $e',
      );
    }
  }
}
