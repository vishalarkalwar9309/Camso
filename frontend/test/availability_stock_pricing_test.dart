import 'dart:async';
import 'dart:convert';

import 'package:camso_mobile/core/api/api_client.dart';
import 'package:camso_mobile/models/product.dart';
import 'package:camso_mobile/models/product_availability.dart';
import 'package:camso_mobile/repositories/document_repository.dart';
import 'package:camso_mobile/repositories/product_repository.dart';
import 'package:camso_mobile/repositories/stock_pricing_repository.dart';
import 'package:camso_mobile/screens/dealer_stock_report_screen.dart';
import 'package:camso_mobile/screens/distributor_pricing_screen.dart';
import 'package:camso_mobile/screens/distributor_support_screen.dart';
import 'package:camso_mobile/screens/pricing_detail_screen.dart';
import 'package:camso_mobile/screens/product_availability_screen.dart';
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
  Future<String> getDocumentsDirectoryPath() async => '/mem/camso_docs';

  @override
  Future<String> buildFilePath(String filename) async =>
      '/mem/camso_docs/$filename';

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
  Future<void> deleteFile(String path) async => files.remove(path);
}

class _FakePlatformActions implements DocumentPlatformActions {
  int openLocalCount = 0;
  int shareLocalCount = 0;

  @override
  Future<OpenLocalFileOutcome> openLocalFile(
    String path, {
    String? mimeType,
  }) async {
    openLocalCount++;
    return const OpenLocalFileOutcome(success: true, message: 'Opened file');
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
    return const ShareDocumentOutcome(success: true, message: 'Shared file');
  }

  @override
  Future<ShareDocumentOutcome> shareLink(
    String url, {
    required String title,
  }) async =>
      const ShareDocumentOutcome(success: true, message: 'Shared link');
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

Product _sampleProduct() => const Product(
      id: 'prod_1',
      name: 'SKS S1 Skid Steer Tire',
      pid: 'SKS-S1-10-16.5',
      category: 'skid-steer',
      categoryName: 'Skid Steer',
      size: '10-16.5',
      plyRating: '10 PR',
      treadDepth: '18 mm',
      loadIndex: '134A2',
      maxLoad: '2120 kg',
      maxSpeed: '10 km/h',
      description: 'Heavy-duty skid steer tire.',
      features: ['Deep tread'],
      applications: ['Construction'],
      compatibleEquipment: ['Skid Steer'],
      specifications: {'Rim Size': '8.25 x 16.5'},
      image: '',
      isNew: false,
      isFeatured: false,
      rating: 4.5,
      reviewCount: 0,
    );

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  tearDown(() {
    ApiClient().resetClient();
  });

  Future<AppState> createAppState({
    required ApiClient apiClient,
    DocumentDownloadService? downloadService,
  }) async {
    final service = downloadService ??
        DocumentDownloadService(
          storage: _MemoryLocalStorage(),
          platformActions: _FakePlatformActions(),
        );
    await service.init();

    return AppState(
      documentRepository: DocumentRepository(apiClient: apiClient),
      documentDownloadService: service,
      autoInit: false,
    );
  }

  group('Product Availability Screen Tests (A, B, C, D)', () {
    testWidgets('Displays error retry, confirmed stock, lead time, distributor inventory & navigation', (tester) async {
      var failOnce = true;
      final apiClient = ApiClient();
      apiClient.setClientForTesting(_TestHttpClient((req) async {
        if (req.url.path == '/api/v1/products/prod_1/availability') {
          if (failOnce) {
            failOnce = false;
            return _jsonStreamed({'message': 'Timeout'}, status: 500);
          }
          return _jsonStreamed({
            'success': true,
            'data': {
              'stock_status': 'low_stock',
              'stock_quantity': 8,
              'lead_time': '5–7 business days',
              'last_updated': '2026-10-14',
              'distributors': [
                {
                  'distributor_id': 'dist_1',
                  'distributor_name': 'Alpine Industrial Supply',
                  'city': 'Munich',
                  'country': 'Germany',
                  'stock_status': 'in_stock',
                  'stock_quantity': 6,
                  'lead_time': '2 days',
                },
              ],
            },
          });
        }
        return _jsonStreamed({'success': true, 'data': []});
      }));

      final appState = await createAppState(apiClient: apiClient);

      await tester.pumpWidget(
        ChangeNotifierProvider<AppState>.value(
          value: appState,
          child: MaterialApp(
            home: ProductAvailabilityScreen(
              product: _sampleProduct(),
              repository: ProductRepository(apiClient: apiClient),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Error + Retry
      expect(find.text('Retry'), findsOneWidget);
      await tester.tap(find.text('Retry'));
      await tester.pumpAndSettle();

      expect(find.text('Low Stock'), findsOneWidget);
      expect(find.text('Stock Qty: 8'), findsOneWidget);
      expect(find.text('5–7 business days'), findsOneWidget);
      expect(find.text('Alpine Industrial Supply'), findsOneWidget);
      expect(find.text('6 units'), findsOneWidget);

      // Navigate to distributor hub
      await tester.tap(find.text('Alpine Industrial Supply'));
      await tester.pumpAndSettle();
      expect(find.byType(DistributorSupportScreen), findsOneWidget);
    });

    testWidgets('Does not assume availability when data is missing and clearly shows Lead Time Unavailable', (tester) async {
      final apiClient = ApiClient();
      apiClient.setClientForTesting(_TestHttpClient((req) async {
        return _jsonStreamed({'message': 'Not found'}, status: 404);
      }));

      final appState = await createAppState(apiClient: apiClient);

      // 1) Missing entirely -> Availability Pending
      await tester.pumpWidget(
        ChangeNotifierProvider<AppState>.value(
          value: appState,
          child: MaterialApp(
            home: ProductAvailabilityScreen(
              product: _sampleProduct(),
              repository: ProductRepository(apiClient: apiClient),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(
        find.text('Availability information is currently unavailable'),
        findsOneWidget,
      );

      // 2) Supplied out-of-stock with missing lead time
      await tester.pumpWidget(
        ChangeNotifierProvider<AppState>.value(
          value: appState,
          child: MaterialApp(
            home: ProductAvailabilityScreen(
              key: const ValueKey('out_of_stock'),
              product: _sampleProduct(),
              initialAvailability: const ProductAvailability(
                status: StockStatus.outOfStock,
                leadTime: null,
              ),
              repository: ProductRepository(apiClient: apiClient),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Out of Stock'), findsOneWidget);
      expect(find.text('Lead Time Unavailable'), findsOneWidget);
    });
  });

  group('Dealer Stock Report Tests (E)', () {
    testWidgets('Validates mandatory fields, preserves values on error, and submits report cleanly', (tester) async {
      final apiClient = ApiClient();
      var failOnce = true;
      apiClient.setClientForTesting(_TestHttpClient((req) async {
        if (req.url.path == '/api/v1/dealer/stock-reports/config') {
          return _jsonStreamed({
            'success': true,
            'data': {
              'status_options': ['In Stock', 'Low Stock', 'Out of Stock'],
              'location_options': ['Munich Central', 'Vienna Depot'],
              'required_fields': ['lead_time'],
            },
          });
        }
        if (req.url.path == '/api/v1/dealer/stock-reports') {
          if (failOnce) {
            failOnce = false;
            return _jsonStreamed({'message': 'Endpoint offline'}, status: 503);
          }
          return _jsonStreamed({
            'success': true,
            'data': {
              'id': 'rep_1',
              'reference': 'STK-2026-009',
              'product_name': 'SKS S1 Skid Steer Tire',
              'stock_status': 'In Stock',
              'stock_quantity': 24,
            },
          });
        }
        return _jsonStreamed({'message': 'Not found'}, status: 404);
      }));

      final appState = await createAppState(apiClient: apiClient);
      final repo = StockPricingRepository(apiClient: apiClient);

      await tester.pumpWidget(
        ChangeNotifierProvider<AppState>.value(
          value: appState,
          child: MaterialApp(home: DealerStockReportScreen(repository: repo)),
        ),
      );
      await tester.pumpAndSettle();

      // Empty submit -> validation messages
      await tester.ensureVisible(find.text('SUBMIT STOCK REPORT'));
      await tester.tap(find.text('SUBMIT STOCK REPORT'));
      await tester.pumpAndSettle();

      expect(find.text('Please enter the product name.'), findsOneWidget);
      expect(find.text('Please select stock status.'), findsOneWidget);
      expect(
        find.text('Enter a valid non-negative integer quantity.'),
        findsOneWidget,
      );
      expect(find.text('Please enter an estimated lead time.'), findsOneWidget);

      // Fill required fields
      await tester.enterText(
        find.widgetWithText(TextFormField, 'e.g. SKS S1 Skid Steer Tire'),
        'SKS S1 Skid Steer Tire',
      );
      await tester.ensureVisible(find.text('Select current stock status'));
      await tester.tap(find.text('Select current stock status'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('In Stock').last);
      await tester.pumpAndSettle();

      await tester.enterText(
        find.widgetWithText(TextFormField, 'e.g. 24'),
        '24',
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, 'e.g. 3–5 business days'),
        '3 days',
      );

      // First submit fails -> preserves input values
      await tester.ensureVisible(find.text('SUBMIT STOCK REPORT'));
      await tester.tap(find.text('SUBMIT STOCK REPORT'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Endpoint offline'), findsOneWidget);
      expect(find.text('24'), findsOneWidget);

      // Retry succeeds
      await tester.tap(find.text('SUBMIT STOCK REPORT'));
      await tester.pumpAndSettle();
      expect(find.text('STOCK REPORT RECORDED'), findsOneWidget);
      expect(find.text('Reference: STK-2026-009'), findsOneWidget);
    });
  });

  group('Distributor Pricing Updates, Details & Price Sheet Downloads (F, G, H)', () {
    testWidgets('Displays region/currency updates, provisional pricing guard, and downloads/opens/shares price sheets', (tester) async {
      final apiClient = ApiClient();
      apiClient.setClientForTesting(_TestHttpClient((req) async {
        if (req.url.path == '/api/v1/distributor/pricing-updates') {
          return _jsonStreamed({
            'success': true,
            'data': [
              {
                'id': 'pu_1',
                'product_name': 'CTL 400 Rubber Track',
                'product_code': 'CTL400-400X86X52',
                'region': 'EMEA',
                'currency': 'EUR',
                'unit_price': 1245.5,
                'previous_price': 1190.0,
                'effective_date': '2026-11-01T00:00:00Z',
                'change_summary': 'Raw compound Q4 list price adjustment.',
                'is_confirmed': true,
              },
              {
                'id': 'pu_inc',
                'product_name': 'Draft Regional SKU',
                'region': 'APAC',
                'currency': '',
                'effective_date': '2026-12-01',
                'is_confirmed': false,
              },
            ],
          });
        }
        if (req.url.path == '/api/v1/distributor/price-sheets') {
          return _jsonStreamed({
            'success': true,
            'data': [
              {
                'id': 'ps_1',
                'title': 'EMEA Q4 2026 Distributor Price List',
                'region': 'EMEA',
                'currency': 'EUR',
                'effective_date': '2026-11-01',
                'format': 'PDF',
                'file_size_bytes': 102400,
                'download_url': 'https://cdn.camso.test/pricing/emea_q4.pdf',
                'is_authorized': true,
              },
              {
                'id': 'ps_locked',
                'title': 'North America Fleet Schedule',
                'region': 'NAM',
                'currency': 'USD',
                'format': 'PDF',
                'is_authorized': false,
                'access_label': 'Regional Restricted',
              },
            ],
          });
        }
        if (req.url.path == '/api/v1/distributor/price-sheets/ps_1/download') {
          return _jsonStreamed({
            'success': true,
            'data': {'download_url': 'https://cdn.camso.test/pricing/emea_q4.pdf'},
          });
        }
        return _jsonStreamed({'message': 'Not found'}, status: 404);
      }));

      final storage = _MemoryLocalStorage();
      final platform = _FakePlatformActions();
      final downloadService = DocumentDownloadService(
        storage: storage,
        platformActions: platform,
        httpClientFactory: () => _TestHttpClient((_) async {
          return http.StreamedResponse(
            Stream.value(List<int>.filled(512, 2)),
            200,
            contentLength: 512,
          );
        }),
      );
      final appState = await createAppState(
        apiClient: apiClient,
        downloadService: downloadService,
      );
      final repo = StockPricingRepository(apiClient: apiClient);

      await tester.pumpWidget(
        ChangeNotifierProvider<AppState>.value(
          value: appState,
          child: MaterialApp(
            home: DistributorPricingScreen(
              repository: repo,
              downloadService: downloadService,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Updates tab shows formatted currency, region & provisional marker
      expect(find.text('CTL 400 Rubber Track'), findsOneWidget);
      expect(find.text('EUR 1245.50'), findsOneWidget);
      expect(find.text('Provisional / Incomplete'), findsOneWidget);

      // Navigate to PricingDetailScreen for incomplete item -> shows warning
      await tester.tap(find.text('Draft Regional SKU'));
      await tester.pumpAndSettle();
      expect(find.byType(PricingDetailScreen), findsOneWidget);
      expect(
        find.text('Incomplete pricing data — do not treat as confirmed pricing.'),
        findsOneWidget,
      );
      Navigator.pop(tester.element(find.byType(PricingDetailScreen)));
      await tester.pumpAndSettle();

      // Navigate to PricingDetailScreen for confirmed item -> shows details
      await tester.tap(find.text('CTL 400 Rubber Track'));
      await tester.pumpAndSettle();
      expect(find.text('Previous Price: EUR 1190.00'), findsOneWidget);
      expect(
        find.text('Raw compound Q4 list price adjustment.'),
        findsOneWidget,
      );
      Navigator.pop(tester.element(find.byType(PricingDetailScreen)));
      await tester.pumpAndSettle();

      // Switch to Price Sheets tab -> download, open, share + restricted badge
      await tester.tap(find.text('PRICE SHEETS'));
      await tester.pumpAndSettle();
      expect(
        find.text('EMEA Q4 2026 Distributor Price List'),
        findsOneWidget,
      );
      expect(find.text('Regional Restricted'), findsOneWidget);

      await tester.tap(find.text('DOWNLOAD'));
      await tester.pumpAndSettle();
      expect(find.text('OPEN SHEET'), findsOneWidget);

      await tester.tap(find.text('OPEN SHEET'));
      await tester.pumpAndSettle();
      expect(platform.openLocalCount, 1);

      await tester.tap(find.text('Share'));
      await tester.pumpAndSettle();
      expect(platform.shareLocalCount, 1);
    });
  });
}
