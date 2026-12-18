import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:open_filex/open_filex.dart';
import 'package:share_plus/share_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';

import '../core/api/api_client.dart';
import '../models/document.dart';
import '../repositories/document_repository.dart';
import 'local_file_helper.dart';

enum DownloadTaskState {
  idle,
  downloading,
  downloaded,
  failed,
}

class DownloadedDocumentEntry {
  final String docId;
  final String title;
  final String type;
  final String category;
  final String format;
  final String version;
  final String fileSize;
  final String language;
  final String description;
  final String? productId;
  final int pages;
  final String date;
  final DocumentAccessLevel accessLevel;
  final String localPath;
  final String fileName;
  final String? mimeType;
  final int sizeBytes;
  final DateTime downloadedAt;

  const DownloadedDocumentEntry({
    required this.docId,
    required this.title,
    required this.type,
    required this.category,
    required this.format,
    required this.version,
    required this.fileSize,
    required this.language,
    required this.description,
    required this.productId,
    required this.pages,
    required this.date,
    required this.accessLevel,
    required this.localPath,
    required this.fileName,
    required this.sizeBytes,
    required this.downloadedAt,
    this.mimeType,
  });

  Document toDocument() {
    return Document(
      id: docId,
      title: title,
      type: type,
      category: category,
      fileSize: fileSize,
      format: format,
      date: date,
      version: version,
      description: description,
      productId: productId,
      pages: pages,
      language: language,
      isDownloaded: true,
      accessLevel: accessLevel,
      fileName: fileName,
      mimeType: mimeType,
      fileSizeBytes: sizeBytes,
    );
  }

  Map<String, dynamic> toJson() => {
        'docId': docId,
        'title': title,
        'type': type,
        'category': category,
        'format': format,
        'version': version,
        'fileSize': fileSize,
        'language': language,
        'description': description,
        'productId': productId,
        'pages': pages,
        'date': date,
        'accessLevel': accessLevel.name,
        'localPath': localPath,
        'fileName': fileName,
        'mimeType': mimeType,
        'sizeBytes': sizeBytes,
        'downloadedAt': downloadedAt.toIso8601String(),
      };

  factory DownloadedDocumentEntry.fromJson(Map<String, dynamic> json) {
    return DownloadedDocumentEntry(
      docId: json['docId']?.toString() ?? '',
      title: json['title']?.toString() ?? '',
      type: json['type']?.toString() ?? 'Datasheet',
      category: json['category']?.toString() ?? 'brochures',
      format: json['format']?.toString() ?? 'PDF',
      version: json['version']?.toString() ?? '1.0',
      fileSize: json['fileSize']?.toString() ?? '1.0 MB',
      language: json['language']?.toString() ?? 'EN',
      description: json['description']?.toString() ?? '',
      productId: json['productId']?.toString(),
      pages: (json['pages'] is num) ? (json['pages'] as num).toInt() : 4,
      date: json['date']?.toString() ?? '2026',
      accessLevel:
          DocumentAccessLevel.fromString(json['accessLevel']?.toString()),
      localPath: json['localPath']?.toString() ?? '',
      fileName: json['fileName']?.toString() ?? 'document.pdf',
      mimeType: json['mimeType']?.toString(),
      sizeBytes:
          (json['sizeBytes'] is num) ? (json['sizeBytes'] as num).toInt() : 0,
      downloadedAt: DateTime.tryParse(json['downloadedAt']?.toString() ?? '') ??
          DateTime.now(),
    );
  }
}

class DocumentDownloadProgress {
  final DownloadTaskState state;
  final double? progress;
  final int receivedBytes;
  final int? totalBytes;
  final String? errorMessage;
  final bool isNetworkError;

  const DocumentDownloadProgress({
    this.state = DownloadTaskState.idle,
    this.progress,
    this.receivedBytes = 0,
    this.totalBytes,
    this.errorMessage,
    this.isNetworkError = false,
  });
}

class DocumentDownloadResult {
  final bool success;
  final bool alreadyExisted;
  final bool isNetworkError;
  final String? localPath;
  final String message;

  const DocumentDownloadResult({
    required this.success,
    required this.message,
    this.alreadyExisted = false,
    this.isNetworkError = false,
    this.localPath,
  });
}

class DocumentActionResult {
  final bool success;
  final bool openedOffline;
  final bool missingLocalFile;
  final bool isNetworkError;
  final String message;

  const DocumentActionResult({
    required this.success,
    required this.message,
    this.openedOffline = false,
    this.missingLocalFile = false,
    this.isNetworkError = false,
  });
}

class OpenLocalFileOutcome {
  final bool success;
  final bool noAppFound;
  final bool fileMissing;
  final String message;

  const OpenLocalFileOutcome({
    required this.success,
    required this.message,
    this.noAppFound = false,
    this.fileMissing = false,
  });
}

class ShareDocumentOutcome {
  final bool success;
  final bool dismissed;
  final String message;

  const ShareDocumentOutcome({
    required this.success,
    required this.message,
    this.dismissed = false,
  });
}

/// Platform bridge for opening and sharing local/remote files cleanly across
/// Android, iOS, Web, and unit/widget tests.
abstract class DocumentPlatformActions {
  Future<OpenLocalFileOutcome> openLocalFile(
    String path, {
    String? mimeType,
  });

  Future<bool> openRemoteUrl(Uri uri);

  Future<ShareDocumentOutcome> shareLocalFile(
    String path, {
    required String title,
    String? mimeType,
  });

  Future<ShareDocumentOutcome> shareLink(
    String url, {
    required String title,
  });
}

class DefaultDocumentPlatformActions implements DocumentPlatformActions {
  const DefaultDocumentPlatformActions();

  @override
  Future<OpenLocalFileOutcome> openLocalFile(
    String path, {
    String? mimeType,
  }) async {
    if (kIsWeb) {
      return const OpenLocalFileOutcome(
        success: false,
        message: 'Opening local files directly is not supported in a web browser.',
      );
    }
    try {
      final result = await OpenFilex.open(path, type: mimeType);
      switch (result.type) {
        case ResultType.done:
          return const OpenLocalFileOutcome(
            success: true,
            message: 'Document opened.',
          );
        case ResultType.noAppToOpen:
          return OpenLocalFileOutcome(
            success: false,
            noAppFound: true,
            message: result.message.isNotEmpty
                ? result.message
                : 'No compatible app found on this device to open this file.',
          );
        case ResultType.fileNotFound:
          return OpenLocalFileOutcome(
            success: false,
            fileMissing: true,
            message: result.message.isNotEmpty
                ? result.message
                : 'Saved file was not found on this device.',
          );
        case ResultType.permissionDenied:
          return OpenLocalFileOutcome(
            success: false,
            message: result.message.isNotEmpty
                ? result.message
                : 'Permission denied while attempting to open this document.',
          );
        case ResultType.error:
          return OpenLocalFileOutcome(
            success: false,
            message: result.message.isNotEmpty
                ? result.message
                : 'Could not open this document file.',
          );
      }
    } catch (e) {
      return OpenLocalFileOutcome(
        success: false,
        message: 'Failed to open local document: $e',
      );
    }
  }

  @override
  Future<bool> openRemoteUrl(Uri uri) async {
    try {
      if (await canLaunchUrl(uri)) {
        return await launchUrl(uri, mode: LaunchMode.externalApplication);
      }
      return false;
    } catch (_) {
      return false;
    }
  }

  @override
  Future<ShareDocumentOutcome> shareLocalFile(
    String path, {
    required String title,
    String? mimeType,
  }) async {
    try {
      final result = await SharePlus.instance.share(
        ShareParams(
          files: [XFile(path, mimeType: mimeType)],
          text: title,
          subject: title,
        ),
      );
      if (result.status == ShareResultStatus.dismissed) {
        return const ShareDocumentOutcome(
          success: true,
          dismissed: true,
          message: 'Share dismissed.',
        );
      }
      if (result.status == ShareResultStatus.unavailable) {
        return const ShareDocumentOutcome(
          success: false,
          message: 'Sharing is unavailable on this device.',
        );
      }
      return const ShareDocumentOutcome(
        success: true,
        message: 'Document shared.',
      );
    } catch (e) {
      return ShareDocumentOutcome(
        success: false,
        message: 'Could not share document: $e',
      );
    }
  }

  @override
  Future<ShareDocumentOutcome> shareLink(
    String url, {
    required String title,
  }) async {
    try {
      final result = await SharePlus.instance.share(
        ShareParams(
          text: '$title\n$url',
          subject: title,
        ),
      );
      if (result.status == ShareResultStatus.unavailable) {
        return const ShareDocumentOutcome(
          success: false,
          message: 'Sharing is unavailable on this device.',
        );
      }
      return ShareDocumentOutcome(
        success: true,
        dismissed: result.status == ShareResultStatus.dismissed,
        message: 'Document link shared.',
      );
    } catch (e) {
      return ShareDocumentOutcome(
        success: false,
        message: 'Could not share document: $e',
      );
    }
  }
}

/// Unified Document Download, Offline Storage, Open, and Share Service.
class DocumentDownloadService extends ChangeNotifier {
  static const String _prefsKey = 'camso_offline_documents_v1';

  final LocalDocumentStorage _storage;
  final DocumentPlatformActions _platformActions;
  final http.Client Function()? _httpClientFactory;
  final Future<SharedPreferences> Function() _prefsProvider;

  final Map<String, DownloadedDocumentEntry> _entries = {};
  final Map<String, DocumentDownloadProgress> _progressMap = {};
  final Map<String, Future<DocumentDownloadResult>> _inFlight = {};
  final Set<String> _openingIds = {};
  final Set<String> _missingLocalIds = {};
  bool _initialized = false;

  DocumentDownloadService({
    LocalDocumentStorage? storage,
    DocumentPlatformActions? platformActions,
    http.Client Function()? httpClientFactory,
    Future<SharedPreferences> Function()? prefsProvider,
  })  : _storage = storage ?? createLocalDocumentStorage(),
        _platformActions =
            platformActions ?? const DefaultDocumentPlatformActions(),
        _httpClientFactory = httpClientFactory,
        _prefsProvider = prefsProvider ?? SharedPreferences.getInstance;

  bool get isInitialized => _initialized;
  bool get isLocalStorageSupported => _storage.isSupported;

  List<DownloadedDocumentEntry> get downloadedEntries {
    final list = _entries.values.toList()
      ..sort((a, b) => b.downloadedAt.compareTo(a.downloadedAt));
    return list;
  }

  List<Document> get offlineSavedDocuments =>
      downloadedEntries.map((e) => e.toDocument()).toList();

  int get downloadedCount => _entries.length;

  bool isDownloaded(String docId) => _entries.containsKey(docId);

  bool isDownloading(String docId) =>
      _progressMap[docId]?.state == DownloadTaskState.downloading;

  bool isOpening(String docId) => _openingIds.contains(docId);

  bool isMissingOnDisk(String docId) => _missingLocalIds.contains(docId);

  DownloadedDocumentEntry? getDownloadedEntry(String docId) => _entries[docId];

  DocumentDownloadProgress progressStateFor(String docId) {
    if (_progressMap.containsKey(docId)) {
      return _progressMap[docId]!;
    }
    if (_entries.containsKey(docId)) {
      return const DocumentDownloadProgress(
        state: DownloadTaskState.downloaded,
        progress: 1.0,
      );
    }
    return const DocumentDownloadProgress();
  }

  /// Loads persisted download metadata and verifies files exist on disk.
  Future<void> init() async {
    try {
      final prefs = await _prefsProvider();
      final raw = prefs.getString(_prefsKey);
      _entries.clear();
      _missingLocalIds.clear();

      if (raw != null && raw.isNotEmpty) {
        final decoded = jsonDecode(raw);
        if (decoded is Map) {
          for (final kv in decoded.entries) {
            if (kv.value is Map) {
              final entry = DownloadedDocumentEntry.fromJson(
                Map<String, dynamic>.from(kv.value as Map),
              );
              if (entry.docId.isNotEmpty && entry.localPath.isNotEmpty) {
                if (!_storage.isSupported) {
                  continue;
                }
                final valid =
                    await _storage.fileExistsAndNonEmpty(entry.localPath);
                if (valid) {
                  _entries[entry.docId] = entry;
                } else {
                  _missingLocalIds.add(entry.docId);
                }
              }
            }
          }
          await _persistEntries(prefs: prefs);
        }
      }
    } catch (_) {
      // Never crash app startup if preferences are unavailable
    } finally {
      _initialized = true;
      notifyListeners();
    }
  }

  Future<void> _persistEntries({SharedPreferences? prefs}) async {
    try {
      final p = prefs ?? await _prefsProvider();
      final map = {
        for (final e in _entries.entries) e.key: e.value.toJson(),
      };
      await p.setString(_prefsKey, jsonEncode(map));
    } catch (_) {}
  }

  /// Verifies that the saved local file for [docId] still exists and is non-empty.
  Future<bool> verifyLocalFile(String docId) async {
    final entry = _entries[docId];
    if (entry == null) return false;
    if (!_storage.isSupported) return false;

    final exists = await _storage.fileExistsAndNonEmpty(entry.localPath);
    if (!exists) {
      _entries.remove(docId);
      _missingLocalIds.add(docId);
      _progressMap[docId] = const DocumentDownloadProgress(
        state: DownloadTaskState.failed,
        errorMessage: 'Saved local file is missing or corrupted.',
      );
      await _persistEntries();
      notifyListeners();
      return false;
    }
    _missingLocalIds.remove(docId);
    return true;
  }

  /// Downloads [doc] to cross-platform app-local storage, reporting progress and
  /// deduplicating repeated concurrent triggers and local files.
  ///
  /// When [resolveUrlOverride] is provided (for example for Brand Assets),
  /// it is used instead of [DocumentRepository.downloadDocument].
  Future<DocumentDownloadResult> downloadDocument(
    Document doc, {
    required DocumentRepository repository,
    bool canDownload = true,
    bool overwriteExisting = false,
    Future<String> Function()? resolveUrlOverride,
  }) async {
    if (!canDownload) {
      return const DocumentDownloadResult(
        success: false,
        message: 'You are not authorized to download this file.',
      );
    }

    if (!doc.isOfflineDownloadable) {
      return const DocumentDownloadResult(
        success: false,
        message: 'Offline download is disabled for this item.',
      );
    }

    final existingFuture = _inFlight[doc.id];
    if (existingFuture != null) {
      return existingFuture;
    }

    if (!overwriteExisting && isDownloaded(doc.id)) {
      final valid = await verifyLocalFile(doc.id);
      if (valid) {
        final existing = _entries[doc.id]!;
        return DocumentDownloadResult(
          success: true,
          alreadyExisted: true,
          localPath: existing.localPath,
          message: '"${doc.title}" is already saved for offline access.',
        );
      }
    }

    final task = _executeDownload(
      doc,
      repository: repository,
      resolveUrlOverride: resolveUrlOverride,
    );
    _inFlight[doc.id] = task;
    try {
      return await task;
    } finally {
      _inFlight.remove(doc.id);
    }
  }

  Future<DocumentDownloadResult> _executeDownload(
    Document doc, {
    required DocumentRepository repository,
    Future<String> Function()? resolveUrlOverride,
  }) async {
    _missingLocalIds.remove(doc.id);
    _progressMap[doc.id] = const DocumentDownloadProgress(
      state: DownloadTaskState.downloading,
      progress: null,
    );
    notifyListeners();

    String resolvedUrl;
    try {
      resolvedUrl = resolveUrlOverride != null
          ? await resolveUrlOverride()
          : await repository.downloadDocument(doc.id);
    } on DocumentException catch (e) {
      final msg = e.isNetworkError || e.statusCode == 0 || e.statusCode == 408
          ? 'No internet connection. Connect to the internet to download "${doc.title}".'
          : e.message;
      _setFailed(
        doc.id,
        msg,
        isNetworkError: e.isNetworkError || e.statusCode == 0 || e.statusCode == 408,
      );
      return DocumentDownloadResult(
        success: false,
        isNetworkError: e.isNetworkError || e.statusCode == 0 || e.statusCode == 408,
        message: msg,
      );
    } catch (e) {
      final text = e.toString();
      final looksNetwork = text.toLowerCase().contains('network') ||
          text.toLowerCase().contains('socket') ||
          text.toLowerCase().contains('connection') ||
          text.toLowerCase().contains('timed out');
      final msg = text.isNotEmpty ? text : 'Could not resolve download URL.';
      _setFailed(doc.id, msg, isNetworkError: looksNetwork);
      return DocumentDownloadResult(
        success: false,
        isNetworkError: looksNetwork,
        message: msg,
      );
    }

    final uri = _parseValidHttpUri(resolvedUrl);
    if (uri == null) {
      const msg = 'Document download URL is invalid or unavailable.';
      _setFailed(doc.id, msg);
      return const DocumentDownloadResult(success: false, message: msg);
    }

    if (!_storage.isSupported) {
      const msg =
          'Offline file saving requires Android or iOS local storage. Opening online instead is recommended on Web.';
      _setFailed(doc.id, msg);
      return const DocumentDownloadResult(success: false, message: msg);
    }

    final client = _httpClientFactory?.call() ?? http.Client();
    final shouldCloseClient = _httpClientFactory == null;

    try {
      final request = http.Request('GET', uri);
      final token = ApiClient().authToken;
      if (token != null &&
          token.isNotEmpty &&
          uri.toString().startsWith(ApiClient.baseUrl)) {
        request.headers['Authorization'] = 'Bearer $token';
      }

      final streamedResponse = await client
          .send(request)
          .timeout(const Duration(seconds: 30));

      if (streamedResponse.statusCode < 200 ||
          streamedResponse.statusCode >= 300) {
        final msg =
            'Download failed with server status ${streamedResponse.statusCode}.';
        _setFailed(doc.id, msg);
        return DocumentDownloadResult(success: false, message: msg);
      }

      final totalBytes = streamedResponse.contentLength != null &&
              streamedResponse.contentLength! > 0
          ? streamedResponse.contentLength
          : null;

      final responseMime =
          streamedResponse.headers['content-type']?.split(';').first.trim();
      final effectiveMime = (responseMime != null && responseMime.isNotEmpty)
          ? responseMime
          : doc.mimeType;

      final safeFileName = _buildDeterministicFileName(
        doc,
        uri: uri,
        mimeType: effectiveMime,
      );
      final targetPath = await _storage.buildFilePath(safeFileName);

      // Clean any previous file for this document ID at a different path to prevent duplicates
      final oldPath = _entries[doc.id]?.localPath;
      if (oldPath != null && oldPath != targetPath) {
        await _storage.deleteFile(oldPath);
      }

      DateTime lastEmit = DateTime.fromMillisecondsSinceEpoch(0);
      final writtenBytes = await _storage.writeStreamAtomic(
        targetPath,
        streamedResponse.stream,
        expectedTotalBytes: totalBytes,
        onProgress: (received, total) {
          final now = DateTime.now();
          final fraction =
              (total != null && total > 0) ? (received / total).clamp(0.0, 1.0) : null;
          if (now.difference(lastEmit).inMilliseconds >= 80 ||
              (fraction != null && fraction >= 1.0)) {
            lastEmit = now;
            _progressMap[doc.id] = DocumentDownloadProgress(
              state: DownloadTaskState.downloading,
              progress: fraction,
              receivedBytes: received,
              totalBytes: total,
            );
            notifyListeners();
          }
        },
      );

      final verified = await _storage.fileExistsAndNonEmpty(targetPath);
      if (!verified) {
        const msg = 'Downloaded file could not be verified on device storage.';
        _setFailed(doc.id, msg);
        return const DocumentDownloadResult(success: false, message: msg);
      }

      final entry = DownloadedDocumentEntry(
        docId: doc.id,
        title: doc.title,
        type: doc.type,
        category: doc.category,
        format: doc.format,
        version: doc.version,
        fileSize: _formatBytes(writtenBytes, fallback: doc.fileSize),
        language: doc.language,
        description: doc.description,
        productId: doc.productId,
        pages: doc.pages,
        date: doc.date,
        accessLevel: doc.accessLevel,
        localPath: targetPath,
        fileName: safeFileName,
        mimeType: effectiveMime,
        sizeBytes: writtenBytes,
        downloadedAt: DateTime.now(),
      );

      _entries[doc.id] = entry;
      _missingLocalIds.remove(doc.id);
      _progressMap[doc.id] = DocumentDownloadProgress(
        state: DownloadTaskState.downloaded,
        progress: 1.0,
        receivedBytes: writtenBytes,
        totalBytes: writtenBytes,
      );
      await _persistEntries();
      notifyListeners();

      return DocumentDownloadResult(
        success: true,
        localPath: targetPath,
        message: 'Downloaded "${doc.title}" (${entry.fileSize}) for offline access.',
      );
    } on TimeoutException {
      const msg = 'Download timed out. Please check your internet connection.';
      _setFailed(doc.id, msg, isNetworkError: true);
      return const DocumentDownloadResult(
        success: false,
        isNetworkError: true,
        message: msg,
      );
    } on http.ClientException catch (e) {
      final msg = 'Download interrupted: ${e.message}';
      _setFailed(doc.id, msg, isNetworkError: true);
      return DocumentDownloadResult(
        success: false,
        isNetworkError: true,
        message: msg,
      );
    } catch (e) {
      final text = e.toString();
      final looksNetwork = text.toLowerCase().contains('socket') ||
          text.toLowerCase().contains('network') ||
          text.toLowerCase().contains('connection');
      final msg = looksNetwork
          ? 'Download failed due to a network interruption. Please retry.'
          : 'Download failed: $e';
      _setFailed(doc.id, msg, isNetworkError: looksNetwork);
      return DocumentDownloadResult(
        success: false,
        isNetworkError: looksNetwork,
        message: msg,
      );
    } finally {
      if (shouldCloseClient) {
        client.close();
      }
    }
  }

  /// Resolves the best playback source (local file first, or validated online URL)
  /// for a VIDEO document.
  Future<({bool isOffline, String? sourceUrl, String? errorMessage, bool isNetworkError})>
      resolveVideoSource(
    Document doc, {
    required DocumentRepository repository,
    bool canView = true,
  }) async {
    if (!canView) {
      return (
        isOffline: false,
        sourceUrl: null,
        errorMessage: 'Access restricted. Please sign in to watch this video.',
        isNetworkError: false,
      );
    }

    final hadRecord = _entries.containsKey(doc.id);
    if (hadRecord) {
      final valid = await verifyLocalFile(doc.id);
      if (valid) {
        return (
          isOffline: true,
          sourceUrl: _entries[doc.id]!.localPath,
          errorMessage: null,
          isNetworkError: false,
        );
      }
    }

    try {
      final resolved = await repository.downloadDocument(doc.id);
      final uri = _parseValidHttpUri(resolved);
      if (uri == null) {
        return (
          isOffline: false,
          sourceUrl: null,
          errorMessage: 'Video source URL is invalid or unavailable.',
          isNetworkError: false,
        );
      }
      return (
        isOffline: false,
        sourceUrl: uri.toString(),
        errorMessage: null,
        isNetworkError: false,
      );
    } on DocumentException catch (e) {
      final isNet =
          e.isNetworkError || e.statusCode == 0 || e.statusCode == 408;
      if (isNet) {
        final msg = hadRecord
            ? 'Offline video file is missing and no internet connection is available.'
            : 'This video has not been downloaded for offline viewing and no internet connection is available.';
        return (
          isOffline: false,
          sourceUrl: null,
          errorMessage: msg,
          isNetworkError: true,
        );
      }
      // Fallback to explicit external URL on document only if non-API direct media URL
      final fallback = _parseValidHttpUri(doc.downloadUrl);
      if (fallback != null && !fallback.toString().startsWith(ApiClient.baseUrl)) {
        return (
          isOffline: false,
          sourceUrl: fallback.toString(),
          errorMessage: null,
          isNetworkError: false,
        );
      }
      return (
        isOffline: false,
        sourceUrl: null,
        errorMessage: e.message,
        isNetworkError: false,
      );
    } catch (e) {
      return (
        isOffline: false,
        sourceUrl: null,
        errorMessage: 'Could not load video source: $e',
        isNetworkError: false,
      );
    }
  }

  /// Opens a non-video document: checks offline local file first (no network needed),
  /// handles missing/corrupted local files gracefully, and falls back to online opening.
  Future<DocumentActionResult> openDocument(
    Document doc, {
    required DocumentRepository repository,
    bool canView = true,
    Future<String> Function()? resolveUrlOverride,
  }) async {
    if (!canView) {
      return const DocumentActionResult(
        success: false,
        message: 'Access restricted. Please sign in with an authorized account.',
      );
    }

    _openingIds.add(doc.id);
    notifyListeners();

    try {
      final hadRecord = _entries.containsKey(doc.id);
      if (hadRecord) {
        final valid = await verifyLocalFile(doc.id);
        if (valid) {
          final entry = _entries[doc.id]!;
          final outcome = await _platformActions.openLocalFile(
            entry.localPath,
            mimeType: entry.mimeType,
          );
          if (outcome.success) {
            return const DocumentActionResult(
              success: true,
              openedOffline: true,
              message: 'Opened saved offline document.',
            );
          }
          if (outcome.fileMissing) {
            _entries.remove(doc.id);
            _missingLocalIds.add(doc.id);
            await _persistEntries();
          }
          return DocumentActionResult(
            success: false,
            missingLocalFile: outcome.fileMissing,
            message: outcome.message,
          );
        } else {
          return const DocumentActionResult(
            success: false,
            missingLocalFile: true,
            message:
                'Local document file is missing or corrupted. Connect to the internet to re-download it.',
          );
        }
      }

      // Not downloaded yet: attempt online resolution
      String resolvedUrl;
      try {
        resolvedUrl = resolveUrlOverride != null
            ? await resolveUrlOverride()
            : await repository.downloadDocument(doc.id);
      } on DocumentException catch (e) {
        final isNet =
            e.isNetworkError || e.statusCode == 0 || e.statusCode == 408;
        return DocumentActionResult(
          success: false,
          isNetworkError: isNet,
          message: isNet
              ? 'This document has not been downloaded for offline access and no internet connection is available.'
              : e.message,
        );
      } catch (e) {
        return DocumentActionResult(
          success: false,
          message: e.toString(),
        );
      }

      final uri = _parseValidHttpUri(resolvedUrl);
      if (uri == null) {
        return const DocumentActionResult(
          success: false,
          message: 'Document URL is invalid or unavailable.',
        );
      }

      final launched = await _platformActions.openRemoteUrl(uri);
      if (!launched) {
        return DocumentActionResult(
          success: false,
          message:
              'Document retrieved, but no viewer could be launched for URL: $resolvedUrl',
        );
      }

      return const DocumentActionResult(
        success: true,
        openedOffline: false,
        message: 'Authorized document opened in viewer.',
      );
    } finally {
      _openingIds.remove(doc.id);
      notifyListeners();
    }
  }

  /// Shares the local file if downloaded & verified, or the authorized online link.
  Future<DocumentActionResult> shareDocument(
    Document doc, {
    required DocumentRepository repository,
    bool canView = true,
    Future<String> Function()? resolveUrlOverride,
  }) async {
    if (!canView) {
      return const DocumentActionResult(
        success: false,
        message: 'Access restricted. Authorized access is required to share this document.',
      );
    }

    final hadRecord = _entries.containsKey(doc.id);
    if (hadRecord) {
      final valid = await verifyLocalFile(doc.id);
      if (!valid) {
        return const DocumentActionResult(
          success: false,
          missingLocalFile: true,
          message:
              'Cannot share: the downloaded local file is missing or corrupted.',
        );
      }
      final entry = _entries[doc.id]!;
      final outcome = await _platformActions.shareLocalFile(
        entry.localPath,
        title: doc.title,
        mimeType: entry.mimeType,
      );
      return DocumentActionResult(
        success: outcome.success,
        message: outcome.message,
      );
    }

    // Share online link if available
    try {
      final resolvedUrl = resolveUrlOverride != null
          ? await resolveUrlOverride()
          : await repository.downloadDocument(doc.id);
      final uri = _parseValidHttpUri(resolvedUrl);
      if (uri == null) {
        return const DocumentActionResult(
          success: false,
          message: 'Document link is unavailable for sharing.',
        );
      }
      final outcome = await _platformActions.shareLink(
        uri.toString(),
        title: doc.title,
      );
      return DocumentActionResult(
        success: outcome.success,
        message: outcome.message,
      );
    } on DocumentException catch (e) {
      final isNet =
          e.isNetworkError || e.statusCode == 0 || e.statusCode == 408;
      return DocumentActionResult(
        success: false,
        isNetworkError: isNet,
        message: isNet
            ? 'Cannot share while offline unless the document is downloaded first.'
            : e.message,
      );
    }
  }

  /// Removes a downloaded document from local storage and updates the Offline Saved list.
  Future<void> removeDownloadedDocument(String docId) async {
    final existing = _entries.remove(docId);
    _missingLocalIds.remove(docId);
    _progressMap.remove(docId);
    if (existing != null && _storage.isSupported) {
      await _storage.deleteFile(existing.localPath);
    }
    await _persistEntries();
    notifyListeners();
  }

  void _setFailed(String docId, String message, {bool isNetworkError = false}) {
    _progressMap[docId] = DocumentDownloadProgress(
      state: DownloadTaskState.failed,
      errorMessage: message,
      isNetworkError: isNetworkError,
    );
    notifyListeners();
  }

  static Uri? _parseValidHttpUri(String? raw) {
    if (raw == null || raw.trim().isEmpty) return null;
    final uri = Uri.tryParse(raw.trim());
    if (uri == null) return null;
    if ((uri.scheme != 'http' && uri.scheme != 'https') || uri.host.isEmpty) {
      return null;
    }
    return uri;
  }

  static String _buildDeterministicFileName(
    Document doc, {
    required Uri uri,
    String? mimeType,
  }) {
    final safeId = doc.id
        .replaceAll(RegExp(r'[^a-zA-Z0-9_-]'), '_')
        .replaceAll(RegExp(r'_+'), '_');
    final prefix = safeId.isNotEmpty ? safeId : 'doc';

    String ext = '';
    final candidateName = doc.fileName ??
        (uri.pathSegments.isNotEmpty ? uri.pathSegments.last : '');
    final dotIdx = candidateName.lastIndexOf('.');
    if (dotIdx > 0 && dotIdx < candidateName.length - 1) {
      final rawExt = candidateName.substring(dotIdx).toLowerCase();
      if (RegExp(r'^\.[a-z0-9]{2,5}$').hasMatch(rawExt)) {
        ext = rawExt;
      }
    }

    if (ext.isEmpty) {
      final mime = (mimeType ?? '').toLowerCase();
      final fmtLower = doc.format.trim().toLowerCase();
      if (mime.contains('pdf') || doc.isPdf) {
        ext = '.pdf';
      } else if (mime.contains('mp4') || doc.isVideo) {
        ext = '.mp4';
      } else if (mime.contains('svg')) {
        ext = '.svg';
      } else if (mime.contains('png')) {
        ext = '.png';
      } else if (mime.contains('jpeg') || mime.contains('jpg')) {
        ext = '.jpg';
      } else if (mime.contains('presentation') || mime.contains('powerpoint')) {
        ext = '.pptx';
      } else if (mime.contains('zip')) {
        ext = '.zip';
      } else if (RegExp(r'^[a-z0-9]{2,5}$').hasMatch(fmtLower) &&
          fmtLower != 'img') {
        ext = '.$fmtLower';
      } else {
        ext = '.pdf';
      }
    }

    return '${prefix}_camso$ext';
  }

  static String _formatBytes(int bytes, {required String fallback}) {
    if (bytes <= 0) return fallback;
    if (bytes >= 1024 * 1024) {
      return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
    }
    if (bytes >= 1024) {
      return '${(bytes / 1024).toStringAsFixed(0)} KB';
    }
    return '$bytes B';
  }
}
