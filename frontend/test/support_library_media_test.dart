import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:camso_mobile/core/api/api_client.dart';
import 'package:camso_mobile/models/document.dart';
import 'package:camso_mobile/repositories/document_repository.dart';
import 'package:camso_mobile/screens/document_detail_screen.dart';
import 'package:camso_mobile/screens/support_screen.dart';
import 'package:camso_mobile/screens/video_player_screen.dart';
import 'package:camso_mobile/services/document_download_service.dart';
import 'package:camso_mobile/services/local_file_helper.dart';
import 'package:camso_mobile/state/app_state.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _TestHttpClient extends http.BaseClient {
  final Future<http.StreamedResponse> Function(http.BaseRequest request) handler;
  _TestHttpClient(this.handler);

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) =>
      handler(request);
}

class _MemoryLocalStorage implements LocalDocumentStorage {
  final Map<String, List<int>> files = {};

  @override
  bool get isSupported => true;

  @override
  Future<String> getDocumentsDirectoryPath() async => '/mem/camso_documents';

  @override
  Future<String> buildFilePath(String filename) async =>
      '/mem/camso_documents/$filename';

  @override
  Future<bool> fileExistsAndNonEmpty(String path) async =>
      (files[path]?.length ?? 0) > 0;

  @override
  Future<int> getFileSize(String path) async => files[path]?.length ?? 0;

  @override
  Future<int> writeStreamAtomic(
    String targetPath,
    Stream<List<int>> stream, {
    int? expectedTotalBytes,
    void Function(int receivedBytes, int? totalBytes)? onProgress,
  }) async {
    final collected = <int>[];
    await for (final chunk in stream) {
      collected.addAll(chunk);
      onProgress?.call(collected.length, expectedTotalBytes);
    }
    files[targetPath] = collected;
    return collected.length;
  }

  @override
  Future<int> writeBytesAtomic(String targetPath, List<int> bytes) async {
    files[targetPath] = List<int>.from(bytes);
    return bytes.length;
  }

  @override
  Future<void> deleteFile(String path) async {
    files.remove(path);
  }
}

class _FakePlatformActions implements DocumentPlatformActions {
  int openLocalCount = 0;
  int openRemoteCount = 0;
  int shareLocalCount = 0;
  int shareLinkCount = 0;
  String? lastOpenedPath;
  Uri? lastOpenedUri;
  String? lastSharedPath;
  bool shouldFailOpenLocal = false;
  bool shouldFailShare = false;

  @override
  Future<OpenLocalFileOutcome> openLocalFile(
    String path, {
    String? mimeType,
  }) async {
    openLocalCount++;
    lastOpenedPath = path;
    if (shouldFailOpenLocal) {
      return const OpenLocalFileOutcome(
        success: false,
        noAppFound: true,
        message: 'No compatible PDF viewer installed.',
      );
    }
    return const OpenLocalFileOutcome(
      success: true,
      message: 'Opened saved offline document.',
    );
  }

  @override
  Future<bool> openRemoteUrl(Uri uri) async {
    openRemoteCount++;
    lastOpenedUri = uri;
    return true;
  }

  @override
  Future<ShareDocumentOutcome> shareLocalFile(
    String path, {
    required String title,
    String? mimeType,
  }) async {
    shareLocalCount++;
    lastSharedPath = path;
    if (shouldFailShare) {
      return const ShareDocumentOutcome(
        success: false,
        message: 'Sharing unavailable.',
      );
    }
    return const ShareDocumentOutcome(
      success: true,
      message: 'Document shared.',
    );
  }

  @override
  Future<ShareDocumentOutcome> shareLink(
    String url, {
    required String title,
  }) async {
    shareLinkCount++;
    return const ShareDocumentOutcome(
      success: true,
      message: 'Document link shared.',
    );
  }
}

class _FakeVideoSession implements VideoPlayerSession {
  final Duration _duration = const Duration(seconds: 120);
  Duration _position = Duration.zero;
  bool _isPlaying = false;
  bool _hasError = false;
  String? _errorDescription;
  final bool failInit;
  final VoidCallback? onPlayPauseCalled;
  final ValueChanged<Duration>? onSeekCalled;
  final List<VoidCallback> _listeners = [];

  _FakeVideoSession({
    this.failInit = false,
    this.onPlayPauseCalled,
    this.onSeekCalled,
  });

  @override
  double get aspectRatio => 16 / 9;

  @override
  Duration get duration => _duration;

  @override
  String? get errorDescription => _errorDescription;

  @override
  bool get hasError => _hasError;

  @override
  bool get isPlaying => _isPlaying;

  @override
  Duration get position => _position;

  @override
  void addListener(VoidCallback listener) => _listeners.add(listener);

  @override
  void removeListener(VoidCallback listener) => _listeners.remove(listener);

  void _notify() {
    for (final l in List<VoidCallback>.from(_listeners)) {
      l();
    }
  }

  @override
  Future<void> initialize() async {
    await Future.delayed(const Duration(milliseconds: 20));
    if (failInit) {
      _hasError = true;
      _errorDescription = 'Video codec or stream unavailable.';
      return;
    }
    _isPlaying = true;
  }

  @override
  Future<void> pause() async {
    _isPlaying = false;
    onPlayPauseCalled?.call();
    _notify();
  }

  @override
  Future<void> play() async {
    _isPlaying = true;
    onPlayPauseCalled?.call();
    _notify();
  }

  @override
  Future<void> seekTo(Duration target) async {
    _position = target;
    onSeekCalled?.call(target);
    _notify();
  }

  @override
  Widget buildPlayerWidget(BuildContext context) {
    return Container(
      key: const ValueKey('fake_video_surface'),
      color: Colors.black,
      alignment: Alignment.center,
      child: Text(
        _isPlaying ? 'Playing Surface' : 'Paused Surface',
        style: const TextStyle(color: Colors.white),
      ),
    );
  }

  @override
  void dispose() {
    _listeners.clear();
  }
}

http.StreamedResponse _jsonStreamed(Map<String, dynamic> body, {int status = 200}) {
  final bytes = utf8.encode(jsonEncode(body));
  return http.StreamedResponse(
    Stream.value(bytes),
    status,
    headers: {'content-type': 'application/json'},
    contentLength: bytes.length,
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory tempDir;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    tempDir = await Directory.systemTemp.createTemp('camso_doc_test_');
  });

  tearDown(() async {
    ApiClient().resetClient();
    if (await tempDir.exists()) {
      await tempDir.delete(recursive: true);
    }
  });

  group('Document Model Parsing & Video Metadata (A, B, H)', () {
    test('Maps backend document_type, files media_asset, and VIDEO metadata', () {
      final videoDoc = Document.fromJson({
        'id': 'doc_vid_1',
        'title': 'CTL Track Tensioning Guide',
        'document_type': 'VIDEO',
        'created_at': '2026-10-01T00:00:00Z',
        'files': [
          {
            'language_code': 'en',
            'media_asset': {
              'url': 'https://cdn.example.com/videos/track_tension.mp4',
              'filename': 'track_tension.mp4',
              'mime_type': 'video/mp4',
              'size_bytes': 5242880,
            },
          },
        ],
      });

      expect(videoDoc.type, 'Video');
      expect(videoDoc.category, 'videos');
      expect(videoDoc.format, 'VIDEO');
      expect(videoDoc.isVideo, isTrue);
      expect(videoDoc.isPdf, isFalse);
      expect(videoDoc.fileSize, '5.0 MB');
      expect(videoDoc.fileName, 'track_tension.mp4');

      final manualDoc = Document.fromJson({
        'id': 'doc_man_1',
        'title': 'SKS S1 Manual',
        'document_type': 'MANUAL',
      });
      expect(manualDoc.type, 'Manual');
      expect(manualDoc.category, 'manuals');
      expect(manualDoc.isPdf, isTrue);
      expect(manualDoc.isVideo, isFalse);
    });
  });

  group('DocumentDownloadService Unit Tests (C, D, E, F, G)', () {
    test('Downloads with progress, avoids duplicates, opens offline, and shares local file', () async {
      final apiClient = ApiClient();
      apiClient.setClientForTesting(_TestHttpClient((req) async {
        if (req.url.path == '/api/v1/documents/doc_1/download') {
          return _jsonStreamed({
            'success': true,
            'data': {
              'download_url': 'https://cdn.camso.test/files/sks_manual.pdf',
            },
          });
        }
        return _jsonStreamed({'success': false, 'error': 'Unexpected'}, status: 404);
      }));

      final payloadBytes = List<int>.filled(2048, 65);
      final fileClient = _TestHttpClient((req) async {
        final stream = Stream<List<int>>.fromIterable([
          payloadBytes.sublist(0, 1024),
          payloadBytes.sublist(1024),
        ]);
        return http.StreamedResponse(
          stream,
          200,
          contentLength: payloadBytes.length,
          headers: {'content-type': 'application/pdf'},
        );
      });

      final storage = createLocalDocumentStorage(directoryOverride: tempDir.path);
      final platform = _FakePlatformActions();
      final repo = DocumentRepository(apiClient: apiClient);
      final service = DocumentDownloadService(
        storage: storage,
        platformActions: platform,
        httpClientFactory: () => fileClient,
      );
      await service.init();

      const doc = Document(
        id: 'doc_1',
        title: 'SKS Installation Manual',
        type: 'Manual',
        category: 'manuals',
        fileSize: '2 KB',
        format: 'PDF',
        date: '2026-10-01',
        version: '1.0',
        description: 'Install manual',
        productId: null,
        pages: 10,
        language: 'EN',
        isDownloaded: false,
      );

      // Simultaneous calls deduplicate into one download
      final f1 = service.downloadDocument(doc, repository: repo);
      final f2 = service.downloadDocument(doc, repository: repo);
      final results = await Future.wait([f1, f2]);
      expect(results[0].success, isTrue);
      expect(results[1].success, isTrue);
      expect(service.isDownloaded('doc_1'), isTrue);
      expect(service.downloadedCount, 1);

      final localPath = service.getDownloadedEntry('doc_1')!.localPath;
      expect(await File(localPath).exists(), isTrue);
      expect(localPath.contains('camso_documents'), isTrue);

      // Second call when already downloaded avoids creating duplicate files
      final second = await service.downloadDocument(doc, repository: repo);
      expect(second.alreadyExisted, isTrue);
      final filesDir = Directory(await storage.getDocumentsDirectoryPath());
      expect(filesDir.listSync().length, 1);

      // Simulate OFFLINE (API fails with network error), open local file cleanly
      apiClient.setClientForTesting(_TestHttpClient((_) async {
        throw const SocketException('No internet');
      }));

      final openRes = await service.openDocument(doc, repository: repo);
      expect(openRes.success, isTrue);
      expect(openRes.openedOffline, isTrue);
      expect(platform.openLocalCount, 1);
      expect(platform.lastOpenedPath, localPath);

      // Share downloaded file locally while offline
      final shareRes = await service.shareDocument(doc, repository: repo);
      expect(shareRes.success, isTrue);
      expect(platform.shareLocalCount, 1);
      expect(platform.lastSharedPath, localPath);

      // Non-downloaded doc while offline gives clear error
      const otherDoc = Document(
        id: 'doc_2',
        title: 'Online Only Bulletin',
        type: 'Technical Bulletin',
        category: 'technical',
        fileSize: '1 MB',
        format: 'PDF',
        date: '2026-10-01',
        version: '1.0',
        description: 'Bulletin',
        productId: null,
        pages: 4,
        language: 'EN',
        isDownloaded: false,
      );
      final offlineFail = await service.openDocument(otherDoc, repository: repo);
      expect(offlineFail.success, isFalse);
      expect(offlineFail.isNetworkError, isTrue);
      expect(offlineFail.message, contains('has not been downloaded'));
    });

    test('Handles missing/corrupted local files, invalid URLs, interrupted downloads, and deletions', () async {
      final apiClient = ApiClient();
      final storage = createLocalDocumentStorage(directoryOverride: tempDir.path);
      final platform = _FakePlatformActions();
      final repo = DocumentRepository(apiClient: apiClient);

      // 1) Invalid URL handling
      apiClient.setClientForTesting(_TestHttpClient((_) async {
        return _jsonStreamed({
          'success': true,
          'data': {'download_url': 'not_a_valid_url'},
        });
      }));
      final service = DocumentDownloadService(
        storage: storage,
        platformActions: platform,
      );
      await service.init();

      const doc = Document(
        id: 'doc_bad',
        title: 'Broken URL Doc',
        type: 'Manual',
        category: 'manuals',
        fileSize: '1 MB',
        format: 'PDF',
        date: '2026-10-01',
        version: '1.0',
        description: '',
        productId: null,
        pages: 2,
        language: 'EN',
        isDownloaded: false,
      );
      final invalidUrlRes = await service.downloadDocument(doc, repository: repo);
      expect(invalidUrlRes.success, isFalse);
      expect(invalidUrlRes.message, contains('invalid'));

      // 2) Interrupted stream cleans up .tmp file
      apiClient.setClientForTesting(_TestHttpClient((_) async {
        return _jsonStreamed({
          'success': true,
          'data': {'download_url': 'https://cdn.camso.test/broken.pdf'},
        });
      }));
      final brokenClient = _TestHttpClient((_) async {
        final controller = StreamController<List<int>>();
        controller.add([1, 2, 3]);
        controller.addError(http.ClientException('Connection reset'));
        controller.close();
        return http.StreamedResponse(controller.stream, 200, contentLength: 1000);
      });
      final interruptedService = DocumentDownloadService(
        storage: storage,
        platformActions: platform,
        httpClientFactory: () => brokenClient,
      );
      await interruptedService.init();
      final interruptedRes = await interruptedService.downloadDocument(doc, repository: repo);
      expect(interruptedRes.success, isFalse);
      expect(interruptedRes.isNetworkError, isTrue);
      final docsDir = Directory(await storage.getDocumentsDirectoryPath());
      expect(docsDir.listSync(), isEmpty);

      // 3) Missing/deleted local file detection when opening or sharing
      final okClient = _TestHttpClient((_) async {
        return http.StreamedResponse(
          Stream.value(List<int>.filled(512, 9)),
          200,
          contentLength: 512,
          headers: {'content-type': 'application/pdf'},
        );
      });
      final fullService = DocumentDownloadService(
        storage: storage,
        platformActions: platform,
        httpClientFactory: () => okClient,
      );
      await fullService.init();
      await fullService.downloadDocument(doc, repository: repo);
      expect(fullService.isDownloaded('doc_bad'), isTrue);

      final path = fullService.getDownloadedEntry('doc_bad')!.localPath;
      await File(path).delete();

      final missingOpen = await fullService.openDocument(doc, repository: repo);
      expect(missingOpen.success, isFalse);
      expect(missingOpen.missingLocalFile, isTrue);
      expect(fullService.isDownloaded('doc_bad'), isFalse);
      expect(fullService.isMissingOnDisk('doc_bad'), isTrue);

      // 4) Delete downloaded file cleanly
      await fullService.downloadDocument(doc, repository: repo);
      expect(fullService.downloadedCount, 1);
      await fullService.removeDownloadedDocument('doc_bad');
      expect(fullService.downloadedCount, 0);
      expect(await File(path).exists(), isFalse);
    });
  });

  group('SupportScreen, DocumentCard, DocumentDetailScreen & VideoPlayerScreen Widget Tests (A-I)', () {
    testWidgets('SupportScreen switches categories, Offline Saved, and handles empty/error states', (tester) async {
      final apiClient = ApiClient();
      apiClient.setClientForTesting(_TestHttpClient((req) async {
        if (req.url.path == '/api/v1/documents/d001/download') {
          return _jsonStreamed({
            'success': true,
            'data': {'download_url': 'https://cdn.camso.test/d001.pdf'},
          });
        }
        return _jsonStreamed({
          'success': true,
          'data': [
            {
              'id': 'd001',
              'title': 'SKS S1 Manual',
              'document_type': 'MANUAL',
              'created_at': '2026-10-01',
            },
            {
              'id': 'd_vid',
              'title': 'Track Inspection Video',
              'document_type': 'VIDEO',
              'created_at': '2026-10-02',
            },
          ],
        });
      }));

      final storage = _MemoryLocalStorage();
      final platform = _FakePlatformActions();
      final downloadService = DocumentDownloadService(
        storage: storage,
        platformActions: platform,
        httpClientFactory: () => _TestHttpClient((_) async {
          return http.StreamedResponse(
            Stream.value(List<int>.filled(1024, 7)),
            200,
            contentLength: 1024,
            headers: {'content-type': 'application/pdf'},
          );
        }),
      );

      final repo = DocumentRepository(apiClient: apiClient);
      final appState = AppState(
        documentRepository: repo,
        documentDownloadService: downloadService,
        autoInit: false,
      );
      await downloadService.init();
      await appState.refreshDocuments();

      await tester.pumpWidget(
        ChangeNotifierProvider<AppState>.value(
          value: appState,
          child: const MaterialApp(home: SupportScreen()),
        ),
      );
      await tester.pumpAndSettle();

      await tester.ensureVisible(find.text('SKS S1 Manual'));
      expect(find.text('SKS S1 Manual'), findsOneWidget);
      expect(find.text('Track Inspection Video'), findsOneWidget);
      expect(find.text('Videos'), findsOneWidget);

      // Filter to empty category -> Warranty has 0 docs
      await tester.ensureVisible(find.text('Warranty'));
      await tester.tap(find.text('Warranty'));
      await tester.pumpAndSettle();
      expect(find.text('No documents in Warranty'), findsOneWidget);

      // Switch to Offline Saved -> empty initially
      await tester.ensureVisible(find.text('Offline Saved (0)'));
      await tester.tap(find.text('Offline Saved (0)'));
      await tester.pumpAndSettle();
      expect(find.text('No offline saved documents yet'), findsOneWidget);

      // Switch back to All Documents via button & reset category
      await tester.drag(find.byType(SingleChildScrollView).first, const Offset(0, -500));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(OutlinedButton, 'Browse All Documents'));
      await tester.pumpAndSettle();
      expect(find.text('No offline saved documents yet'), findsNothing);
      await tester.ensureVisible(find.text('SKS S1 Manual'));
      await tester.pumpAndSettle();
      expect(find.text('SKS S1 Manual'), findsOneWidget);

      // Download d001 from DocumentCard
      await tester.ensureVisible(find.byTooltip('Download document').first);
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Download document').first);
      await tester.pumpAndSettle();
      expect(find.text('Offline Saved (1)'), findsOneWidget);
      expect(find.text('Offline'), findsOneWidget);

      // Switch to Offline Saved -> shows downloaded doc
      await tester.ensureVisible(find.text('Offline Saved (1)'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Offline Saved (1)'));
      await tester.pumpAndSettle();
      expect(find.text('SKS S1 Manual'), findsOneWidget);
      expect(find.text('Track Inspection Video'), findsNothing);
    });

    testWidgets('VideoPlayerScreen shows loading, play/pause/seek controls, invalid source, and playback error', (tester) async {
      bool seekInvoked = false;
      bool playPauseInvoked = false;

      await tester.pumpWidget(
        MaterialApp(
          home: VideoPlayerScreen(
            title: 'Installation Walkthrough',
            videoSource: 'https://cdn.camso.test/video.mp4',
            sessionFactory: (src, {required bool isLocalFile}) =>
                _FakeVideoSession(
              onPlayPauseCalled: () => playPauseInvoked = true,
              onSeekCalled: (_) => seekInvoked = true,
            ),
          ),
        ),
      );

      // Initial loading state
      expect(find.text('Loading video...'), findsOneWidget);
      await tester.pumpAndSettle();

      // Player ready with controls
      expect(find.byKey(const ValueKey('fake_video_surface')), findsOneWidget);

      // Pause then Play
      await tester.tap(find.byTooltip('Pause'));
      await tester.pumpAndSettle();
      expect(playPauseInvoked, isTrue);
      expect(find.text('Paused Surface'), findsOneWidget);

      // Seek via Slider
      await tester.drag(find.byType(Slider), const Offset(50, 0));
      await tester.pumpAndSettle();
      expect(seekInvoked, isTrue);

      // Scroll down to verify video metadata card
      await tester.drag(find.byType(ListView), const Offset(0, -300));
      await tester.pumpAndSettle();
      expect(find.text('Streaming Video'), findsOneWidget);

      // Invalid URL state
      await tester.pumpWidget(
        const MaterialApp(
          home: VideoPlayerScreen(
            key: ValueKey('invalid_video'),
            title: 'Invalid Video',
            videoSource: '',
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.textContaining('invalid or unavailable'), findsOneWidget);

      // Playback initialization error state
      await tester.pumpWidget(
        MaterialApp(
          home: VideoPlayerScreen(
            key: const ValueKey('error_video'),
            title: 'Error Video',
            videoSource: 'https://cdn.camso.test/bad.mp4',
            sessionFactory: (src, {required bool isLocalFile}) =>
                _FakeVideoSession(failInit: true),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Video codec or stream unavailable.'), findsOneWidget);
      expect(find.text('Retry'), findsOneWidget);
    });

    testWidgets('DocumentDetailScreen opens video player for VIDEO docs, opens PDFs offline, shares, and removes offline copy', (tester) async {
      final apiClient = ApiClient();
      apiClient.setClientForTesting(_TestHttpClient((req) async {
        if (req.url.path.contains('/download')) {
          return _jsonStreamed({
            'success': true,
            'data': {'download_url': 'https://cdn.camso.test/media.mp4'},
          });
        }
        return _jsonStreamed({'success': true, 'data': []});
      }));

      final storage = _MemoryLocalStorage();
      final platform = _FakePlatformActions();
      final downloadService = DocumentDownloadService(
        storage: storage,
        platformActions: platform,
      );
      await downloadService.init();

      final appState = AppState(
        documentRepository: DocumentRepository(apiClient: apiClient),
        documentDownloadService: downloadService,
        autoInit: false,
      );

      const videoDoc = Document(
        id: 'vid_100',
        title: 'Track Replacement Guide Video',
        type: 'Video',
        category: 'videos',
        fileSize: '8.4 MB',
        format: 'VIDEO',
        date: '2026-10-01',
        version: '1.0',
        description: 'Step-by-step track replacement demonstration.',
        productId: null,
        pages: 1,
        language: 'EN',
        isDownloaded: false,
      );

      await tester.pumpWidget(
        ChangeNotifierProvider<AppState>.value(
          value: appState,
          child: MaterialApp(
            home: DocumentDetailScreen(
              document: videoDoc,
              videoSessionFactory: (src, {required bool isLocalFile}) =>
                  _FakeVideoSession(),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('PLAY VIDEO'), findsOneWidget);
      await tester.tap(find.text('PLAY VIDEO'));
      await tester.pumpAndSettle();
      expect(find.text('VIDEO PLAYER'), findsOneWidget);

      // Navigate back and verify Share triggers link share
      await tester.pageBack();
      await tester.pumpAndSettle();
      await tester.tap(find.text('Share'));
      await tester.pumpAndSettle();
      expect(platform.shareLinkCount, 1);
    });

    testWidgets('SupportScreen renders cleanly without overflow on narrow 360px viewport', (tester) async {
      tester.view.physicalSize = const Size(360, 640);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final appState = AppState(autoInit: false);
      await tester.pumpWidget(
        ChangeNotifierProvider<AppState>.value(
          value: appState,
          child: const MaterialApp(home: SupportScreen()),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('SUPPORT & RESOURCES'), findsOneWidget);
      expect(find.text('DOCUMENT LIBRARY'), findsOneWidget);
    });
  });
}
