import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:speech_to_text/speech_to_text.dart' as stt;

enum VoiceInitStatus {
  ready,
  permissionDenied,
  unavailable,
}

abstract class VoiceSearchService {
  bool get isListening;

  Future<VoiceInitStatus> initialize({
    void Function(String status)? onStatus,
    void Function(String error)? onError,
  });

  Future<void> startListening({
    required void Function(String recognizedWords, bool isFinal) onResult,
  });

  Future<void> stopListening();

  Future<void> cancelListening();
}

class SpeechToTextVoiceSearchService implements VoiceSearchService {
  final stt.SpeechToText _speech = stt.SpeechToText();
  bool _initialized = false;

  @override
  bool get isListening => _speech.isListening;

  @override
  Future<VoiceInitStatus> initialize({
    void Function(String status)? onStatus,
    void Function(String error)? onError,
  }) async {
    try {
      final available = await _speech.initialize(
        onStatus: onStatus,
        onError: (err) {
          onError?.call(err.errorMsg);
        },
      );
      _initialized = available;
      if (!available) {
        final hasPerm = await _speech.hasPermission;
        if (!hasPerm) return VoiceInitStatus.permissionDenied;
        return VoiceInitStatus.unavailable;
      }
      return VoiceInitStatus.ready;
    } on PlatformException catch (e) {
      final code = e.code.toLowerCase();
      if (code.contains('permission') || code.contains('denied')) {
        return VoiceInitStatus.permissionDenied;
      }
      return VoiceInitStatus.unavailable;
    } catch (_) {
      return VoiceInitStatus.unavailable;
    }
  }

  @override
  Future<void> startListening({
    required void Function(String recognizedWords, bool isFinal) onResult,
  }) async {
    if (!_initialized) return;
    await _speech.listen(
      onResult: (result) {
        onResult(result.recognizedWords, result.finalResult);
      },
      listenOptions: stt.SpeechListenOptions(
        partialResults: true,
        cancelOnError: true,
      ),
    );
  }

  @override
  Future<void> stopListening() async {
    if (_speech.isListening) {
      await _speech.stop();
    }
  }

  @override
  Future<void> cancelListening() async {
    if (_speech.isListening) {
      await _speech.cancel();
    }
  }
}

enum ImagePickFailureReason {
  permissionDenied,
  invalidFile,
  unavailable,
  unknown,
}

class ImagePickException implements Exception {
  final ImagePickFailureReason reason;
  final String message;

  const ImagePickException(this.reason, this.message);

  @override
  String toString() => message;
}

class PickedSearchImage {
  final Uint8List bytes;
  final String filename;

  const PickedSearchImage({
    required this.bytes,
    required this.filename,
  });

  String get formattedSize {
    final kb = bytes.length / 1024;
    if (kb >= 1024) {
      return '${(kb / 1024).toStringAsFixed(1)} MB';
    }
    return '${kb.toStringAsFixed(0)} KB';
  }
}

abstract class ImagePickerService {
  Future<PickedSearchImage?> pickImage(ImageSource source);
}

class DeviceImagePickerService implements ImagePickerService {
  static const int _maxImageBytes = 15 * 1024 * 1024; // 15 MB
  static const Set<String> _allowedExtensions = {
    'jpg',
    'jpeg',
    'png',
    'webp',
    'gif',
    'bmp',
    'heic',
    'heif',
  };

  final ImagePicker _picker = ImagePicker();

  @override
  Future<PickedSearchImage?> pickImage(ImageSource source) async {
    try {
      final XFile? file = await _picker.pickImage(
        source: source,
        maxWidth: 1600,
        maxHeight: 1600,
        imageQuality: 85,
      );
      if (file == null) return null;

      final name = file.name.trim().isNotEmpty ? file.name.trim() : 'search_image.jpg';
      final dotIndex = name.lastIndexOf('.');
      if (dotIndex != -1 && dotIndex < name.length - 1) {
        final ext = name.substring(dotIndex + 1).toLowerCase();
        if (!_allowedExtensions.contains(ext)) {
          throw const ImagePickException(
            ImagePickFailureReason.invalidFile,
            'Unsupported image format. Please choose a JPG, PNG, or WEBP image.',
          );
        }
      }

      final bytes = await file.readAsBytes();
      if (bytes.isEmpty) {
        throw const ImagePickException(
          ImagePickFailureReason.invalidFile,
          'The selected image file is empty or unreadable.',
        );
      }
      if (bytes.length > _maxImageBytes) {
        throw const ImagePickException(
          ImagePickFailureReason.invalidFile,
          'Image is too large (max 15 MB). Please choose a smaller image.',
        );
      }

      return PickedSearchImage(bytes: bytes, filename: name);
    } on ImagePickException {
      rethrow;
    } on PlatformException catch (e) {
      final code = e.code.toLowerCase();
      final msg = (e.message ?? '').toLowerCase();
      if (code.contains('access_denied') ||
          code.contains('permission') ||
          msg.contains('permission') ||
          msg.contains('denied')) {
        final target = source == ImageSource.camera ? 'Camera' : 'Photo library';
        throw ImagePickException(
          ImagePickFailureReason.permissionDenied,
          '$target permission was denied. Enable it in device settings to use image search.',
        );
      }
      if (code.contains('no_available_camera') || code.contains('camera')) {
        throw const ImagePickException(
          ImagePickFailureReason.unavailable,
          'Camera is not available on this device. Try selecting an image from the gallery.',
        );
      }
      throw ImagePickException(
        ImagePickFailureReason.unknown,
        e.message ?? 'Unable to select image.',
      );
    } catch (e) {
      throw ImagePickException(
        ImagePickFailureReason.unknown,
        'Unable to select image: $e',
      );
    }
  }
}
