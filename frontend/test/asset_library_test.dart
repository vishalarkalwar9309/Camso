import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:camso_mobile/core/api/api_client.dart';
import 'package:camso_mobile/models/brand_asset.dart';
import 'package:camso_mobile/repositories/asset_repository.dart';
import 'package:camso_mobile/repositories/document_repository.dart';
import 'package:camso_mobile/screens/asset_detail_screen.dart';
import 'package:camso_mobile/screens/asset_library_screen.dart';
import 'package:camso_mobile/screens/support_screen.dart';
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
  int shareLocalCount = 0;
  String? lastOpenedPath;
  String? lastSharedPath;

  @override
  Future<OpenLocalFileOutcome> openLocalFile(
    String path, {
    String? mimeType,
  }) async {
    openLocalCount++;
    lastOpenedPath = path;
    return const OpenLocalFileOutcome(
      success: true,
      message: 'Opened offline asset.',
    );
  }

  @override
  Future<bool> openRemoteUrl(Uri uri) async => true;

  @override
  Future<ShareDocumentOutcome> shareLocalFile(
    String path, {
    required String title,
    String? mimeType,
  }) async {
    shareLocalCount++;
    lastSharedPath = path;
    return const ShareDocumentOutcome(
      success: true,
      message: 'Asset shared.',
    );
  }

  @override
  Future<ShareDocumentOutcome> shareLink(
    String url, {
    required String title,
  }) async =>
      const ShareDocumentOutcome(success: true, message: 'Link shared.');
}

http.StreamedResponse _jsonStreamed(
  Map<String, dynamic> body, {
  int status = 200,
}) {
  final bytes = utf8.encode(jsonEncode(body));
  return http.StreamedResponse(
    Stream.value(bytes),
    status,
    headers: {'content-type': 'application/json'},
    contentLength: bytes.length,
  );
}

List<Map<String, dynamic>> _sampleApiAssets() => [
      {
        'id': 'logo_primary',
        'title': 'CAMSO Primary Lockup Logo',
        'description': 'Official horizontal CAMSO wordmark and emblem.',
        'category': 'LOGOS',
        'format': 'SVG',
        'file_size_bytes': 48200,
        'download_url': 'https://cdn.camso.test/logos/camso-lockup.svg',
        'is_authorized': true,
        'variants': [
          {
            'id': 'v_svg',
            'label': 'Vector SVG (Full Color)',
            'format': 'SVG',
            'file_size_bytes': 48200,
            'file_name': 'camso-lockup.svg',
            'download_url': 'https://cdn.camso.test/logos/camso-lockup.svg',
          },
          {
            'id': 'v_png',
            'label': 'High-Res PNG (Transparent)',
            'format': 'PNG',
            'file_size_bytes': 192400,
            'file_name': 'camso-lockup.png',
            'download_url': 'https://cdn.camso.test/logos/camso-lockup.png',
          },
        ],
      },
      {
        'id': 'mkt_brochure',
        'title': 'Dealer Showroom POS Poster',
        'description': 'Print-ready A1 poster for authorized partners.',
        'category': 'MARKETING',
        'format': 'EPS',
        'file_size_bytes': 3145728,
        'is_authorized': false,
        'access_label': 'Authorized Dealers Only',
      },
      {
        'id': 'cmp_spring',
        'title': 'Spring Construction Drive Hero Banner',
        'description': 'Co-branded dealer digital campaign banner.',
        'category': 'CAMPAIGN',
        'campaign_name': 'Spring Construction Drive 2026',
        'format': 'PDF',
        'file_size_bytes': 1024000,
        'download_url': 'https://cdn.camso.test/campaigns/spring-hero.pdf',
      },
      {
        'id': 'kit_sks',
        'title': 'SKS S1 Skid Steer Launch Kit',
        'description': 'Complete go-to-market pack for SKS S1 tire rollout.',
        'category': 'LAUNCH_KIT',
        'kit_group': 'Compact Tire Launches',
        'format': 'ZIP',
        'file_size_bytes': 5242880,
        'bundle_download_url': 'https://cdn.camso.test/kits/sks-s1-kit.zip',
        'kit_items': [
          {
            'id': 'kit_item_sheet',
            'title': 'SKS S1 Dealer Spec Sheet',
            'type': 'Datasheet',
            'format': 'PDF',
            'file_size_bytes': 512000,
            'download_url': 'https://cdn.camso.test/kits/sks-s1-spec.pdf',
          },
        ],
      },
      {
        'id': 'deck_2026',
        'title': '2026 Compact Construction Sales Deck',
        'description': 'Customer-facing pitch deck covering tires and tracks.',
        'category': 'PRESENTATION',
        'format': 'PPTX',
        'file_size_bytes': 4194304,
        'file_name': 'camso-sales-2026.pptx',
        'download_url': 'https://cdn.camso.test/decks/camso-sales-2026.pptx',
      },
      {
        'id': 'deck_unavail',
        'title': 'Upcoming Track Value Deck',
        'description': 'Draft presentation pending final media link.',
        'category': 'PRESENTATION',
        'format': 'PPTX',
        'file_size_bytes': 0,
      },
    ];

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory tempDir;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    tempDir = await Directory.systemTemp.createTemp('camso_asset_test_');
  });

  tearDown(() async {
    ApiClient().resetClient();
    if (await tempDir.exists()) {
      await tempDir.delete(recursive: true);
    }
  });

  group('BrandAsset Model & Cross-Platform File Handling', () {
    test('Maps categories, variants, kit items, and preserves asset extensions on disk', () async {
      final assets = _sampleApiAssets().map(BrandAsset.fromJson).toList();
      expect(assets[0].category, AssetCategory.logos);
      expect(assets[0].variants.length, 2);
      expect(assets[1].isAuthorized, isFalse);
      expect(assets[1].isUnsupportedPreviewFormat, isTrue);
      expect(assets[2].campaignName, 'Spring Construction Drive 2026');
      expect(assets[3].hasBundleDownload, isTrue);
      expect(assets[3].kitItems.length, 1);

      final storage = createLocalDocumentStorage(directoryOverride: tempDir.path);
      final docRepo = DocumentRepository(apiClient: ApiClient());
      final service = DocumentDownloadService(
        storage: storage,
        platformActions: _FakePlatformActions(),
        httpClientFactory: () => _TestHttpClient((_) async {
          return http.StreamedResponse(
            Stream.value(List<int>.filled(256, 3)),
            200,
            contentLength: 256,
          );
        }),
      );
      await service.init();

      final deckDoc = assets[4].toDocument();
      final outcome = await service.downloadDocument(
        deckDoc,
        repository: docRepo,
        resolveUrlOverride: () async => assets[4].downloadUrl!,
      );
      expect(outcome.success, isTrue);
      expect(outcome.localPath, endsWith('.pptx'));
      expect(await File(outcome.localPath!).exists(), isTrue);
    });
  });

  group('Asset Library Widget & Navigation Tests', () {
    testWidgets('Navigates from SupportScreen quick nav to AssetLibraryScreen', (tester) async {
      final apiClient = ApiClient();
      apiClient.setClientForTesting(_TestHttpClient((req) async {
        if (req.url.path == '/api/v1/assets' ||
            req.url.path == '/api/v1/content/asset-library') {
          return _jsonStreamed({'message': 'Not found'}, status: 404);
        }
        return _jsonStreamed({'success': true, 'data': []});
      }));

      final storage = _MemoryLocalStorage();
      final service = DocumentDownloadService(
        storage: storage,
        platformActions: _FakePlatformActions(),
      );
      await service.init();

      final appState = AppState(
        documentDownloadService: service,
        autoInit: false,
      );

      await tester.pumpWidget(
        ChangeNotifierProvider<AppState>.value(
          value: appState,
          child: const MaterialApp(home: SupportScreen()),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Asset Library'));
      await tester.pumpAndSettle();

      expect(find.byType(AssetLibraryScreen), findsOneWidget);
      expect(find.text('ASSET LIBRARY'), findsOneWidget);
      expect(
        find.text('Asset Library awaiting backend integration'),
        findsOneWidget,
      );
    });

    testWidgets('Displays error state with retry and filters categories & search', (tester) async {
      var failOnce = true;
      final apiClient = ApiClient();
      apiClient.setClientForTesting(_TestHttpClient((req) async {
        if (failOnce) {
          failOnce = false;
          return _jsonStreamed({'message': 'Server error'}, status: 500);
        }
        return _jsonStreamed({'success': true, 'data': _sampleApiAssets()});
      }));

      final storage = _MemoryLocalStorage();
      final service = DocumentDownloadService(
        storage: storage,
        platformActions: _FakePlatformActions(),
      );
      await service.init();
      final appState = AppState(
        documentDownloadService: service,
        autoInit: false,
      );
      final repo = AssetRepository(apiClient: apiClient);

      await tester.pumpWidget(
        ChangeNotifierProvider<AppState>.value(
          value: appState,
          child: MaterialApp(
            home: AssetLibraryScreen(
              assetRepository: repo,
              downloadService: service,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Retry'), findsOneWidget);
      await tester.tap(find.text('Retry'));
      await tester.pumpAndSettle();

      expect(find.text('CAMSO Primary Lockup Logo'), findsOneWidget);
      await tester.drag(find.byType(ListView), const Offset(0, -450));
      await tester.pumpAndSettle();
      expect(find.text('2026 Compact Construction Sales Deck'), findsOneWidget);

      // Category tab: Logos
      await tester.tap(find.text('Logos'));
      await tester.pumpAndSettle();
      expect(
        find.text('Official public-facing CAMSO brand logos in approved formats.'),
        findsOneWidget,
      );
      expect(find.text('CAMSO Primary Lockup Logo'), findsOneWidget);
      expect(find.text('2026 Compact Construction Sales Deck'), findsNothing);

      // Category tab: Campaign Material groups by campaignName
      await tester.tap(find.text('Campaign Material'));
      await tester.pumpAndSettle();
      expect(find.text('SPRING CONSTRUCTION DRIVE 2026'), findsOneWidget);
      expect(find.text('Spring Construction Drive Hero Banner'), findsOneWidget);

      // Category tab: Launch Kits groups by kitGroup
      await tester.tap(find.text('Launch Kits'));
      await tester.pumpAndSettle();
      expect(find.text('COMPACT TIRE LAUNCHES'), findsOneWidget);
      expect(find.text('SKS S1 Skid Steer Launch Kit'), findsOneWidget);

      // Category tab: Sales Presentations + search query
      await tester.ensureVisible(find.text('Sales Presentations'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Sales Presentations'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'Upcoming');
      await tester.pumpAndSettle();
      expect(find.text('Upcoming Track Value Deck'), findsOneWidget);
      expect(find.text('2026 Compact Construction Sales Deck'), findsNothing);
    });

    testWidgets('AssetDetailScreen handles variants, kit bundle, download/open/share, restricted & unavailable states', (tester) async {
      final apiClient = ApiClient();
      apiClient.setClientForTesting(_TestHttpClient((req) async {
        if (req.url.path.startsWith('/api/v1/assets/') &&
            req.url.path.endsWith('/download')) {
          return _jsonStreamed({
            'success': true,
            'data': {'download_url': 'https://cdn.camso.test/assets/kit.zip'},
          });
        }
        return _jsonStreamed({'success': true, 'data': []});
      }));
      final repo = AssetRepository(apiClient: apiClient);

      final storage = _MemoryLocalStorage();
      final platform = _FakePlatformActions();
      final downloadCompleter = Completer<void>();

      final service = DocumentDownloadService(
        storage: storage,
        platformActions: platform,
        httpClientFactory: () => _TestHttpClient((_) async {
          final controller = StreamController<List<int>>();
          controller.add(List<int>.filled(512, 1));
          unawaited(
            downloadCompleter.future.then((_) async {
              if (!controller.isClosed) {
                controller.add(List<int>.filled(512, 2));
                await controller.close();
              }
            }),
          );
          return http.StreamedResponse(
            controller.stream,
            200,
            contentLength: 1024,
          );
        }),
      );
      await service.init();
      final appState = AppState(
        documentDownloadService: service,
        autoInit: false,
      );

      final assets = _sampleApiAssets().map(BrandAsset.fromJson).toList();

      // 1) Launch Kit with bundle download & included items
      await tester.pumpWidget(
        ChangeNotifierProvider<AppState>.value(
          value: appState,
          child: MaterialApp(
            home: AssetDetailScreen(
              asset: assets[3],
              assetRepository: repo,
              downloadService: service,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('SKS S1 Skid Steer Launch Kit'), findsOneWidget);
      expect(find.text('INCLUDED KIT RESOURCES (1)'), findsOneWidget);
      expect(find.text('SKS S1 Dealer Spec Sheet'), findsOneWidget);
      expect(find.text('DOWNLOAD COMPLETE KIT'), findsOneWidget);

      await tester.tap(find.text('DOWNLOAD COMPLETE KIT'));
      await tester.pump();
      expect(find.text('DOWNLOADING...'), findsOneWidget);

      // Duplicate download attempt prevented while in progress
      expect(
        service.isDownloading(assets[3].toDocument(useBundle: true).id),
        isTrue,
      );

      downloadCompleter.complete();
      await tester.pumpAndSettle();

      expect(find.text('OPEN ASSET'), findsOneWidget);
      expect(find.text('Saved on device. Ready to open or share.'), findsOneWidget);

      await tester.drag(find.byType(ListView), const Offset(0, -180));
      await tester.pumpAndSettle();

      await tester.tap(find.text('OPEN ASSET'));
      await tester.pumpAndSettle();
      expect(platform.openLocalCount, 1);

      await tester.ensureVisible(find.text('Share'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Share'));
      await tester.pumpAndSettle();
      expect(platform.shareLocalCount, 1);

      // 2) Logo asset variants
      await tester.pumpWidget(
        ChangeNotifierProvider<AppState>.value(
          value: appState,
          child: MaterialApp(
            home: AssetDetailScreen(
              asset: assets[0],
              assetRepository: repo,
              downloadService: service,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('AVAILABLE FORMATS & VARIANTS'), findsOneWidget);
      expect(find.text('Vector SVG (Full Color)'), findsOneWidget);
      expect(find.text('High-Res PNG (Transparent)'), findsOneWidget);

      // 3) Restricted & unsupported preview asset (EPS)
      await tester.pumpWidget(
        ChangeNotifierProvider<AppState>.value(
          value: appState,
          child: MaterialApp(
            home: AssetDetailScreen(
              asset: assets[1],
              assetRepository: repo,
              downloadService: service,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(
        find.text('Preview unsupported for EPS — download to view'),
        findsOneWidget,
      );
      expect(
        find.textContaining('Restricted asset (Authorized Dealers Only)'),
        findsOneWidget,
      );

      // 4) Unavailable file asset
      await tester.pumpWidget(
        ChangeNotifierProvider<AppState>.value(
          value: appState,
          child: MaterialApp(
            home: AssetDetailScreen(
              asset: assets[5],
              assetRepository: repo,
              downloadService: service,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(
        find.text('Download file is currently unavailable for this asset.'),
        findsOneWidget,
      );
    });
  });
}
