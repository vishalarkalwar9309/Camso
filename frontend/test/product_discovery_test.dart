import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:camso_mobile/core/api/api_client.dart';
import 'package:camso_mobile/models/product.dart';
import 'package:camso_mobile/models/product_availability.dart';
import 'package:camso_mobile/repositories/product_repository.dart';
import 'package:camso_mobile/screens/product_detail_screen.dart';
import 'package:camso_mobile/screens/product_listing_screen.dart';
import 'package:camso_mobile/screens/product_selector_screen.dart';
import 'package:camso_mobile/screens/products_screen.dart';
import 'package:camso_mobile/screens/reverse_track_selector_screen.dart';
import 'package:camso_mobile/screens/rubber_pad_selector_screen.dart';
import 'package:camso_mobile/services/product_discovery_service.dart';
import 'package:camso_mobile/state/app_state.dart';

class _MockHttpClient extends http.BaseClient {
  final Future<http.Response> Function(http.BaseRequest request) handler;

  _MockHttpClient(this.handler);

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    final response = await handler(request);
    return http.StreamedResponse(
      Stream.value(response.bodyBytes),
      response.statusCode,
      headers: response.headers,
      request: request,
    );
  }
}

Map<String, dynamic> _sampleTireJson({
  String id = 'p1',
  String name = 'SKS S1 Skid Steer Tire',
  String pid = 'SKS-S1-10-16.5',
  String size = '10-16.5',
}) =>
    {
      'id': id,
      'pid': pid,
      'name': name,
      'category_id': 'skid-steer',
      'category': {'id': 'skid-steer', 'name': 'Skid Steer Tires', 'slug': 'skid-steer'},
      'description': 'Heavy-duty skid steer tire.',
      'features': ['Deep tread'],
      'applications': ['Skid Steer Loaders', 'Construction Sites'],
      'compatibleEquipment': ['Bobcat S650', 'Caterpillar 262D3'],
      'images': [
        {'url': 'https://example.com/1.jpg', 'is_primary': true, 'sort_order': 0},
        {'url': 'https://example.com/2.jpg', 'is_primary': false, 'sort_order': 1},
      ],
      'specifications': [
        {'spec_type': 'DIMENSION', 'spec_key': 'Size', 'spec_value': size},
        {'spec_type': 'SPECIFICATION', 'spec_key': 'Ply Rating', 'spec_value': '10PR'},
        {'spec_type': 'DIMENSION', 'spec_key': 'Overall Diameter', 'spec_value': '680 mm'},
        {'spec_type': 'PERFORMANCE', 'spec_key': 'Max Load', 'spec_value': '2,630 kg'},
        {'spec_type': 'PERFORMANCE', 'spec_key': 'Max Speed', 'spec_value': '40 km/h'},
      ],
      'is_new': true,
      'is_featured': true,
    };

Map<String, dynamic> _sampleTrackJson({
  String id = 'p3',
  String name = 'CTL 400 Rubber Track',
  String pid = 'CTL400-400X86X52',
}) =>
    {
      'id': id,
      'pid': pid,
      'name': name,
      'category_id': 'rubber-tracks',
      'category': {'id': 'rubber-tracks', 'name': 'Rubber Tracks', 'slug': 'rubber-tracks'},
      'description': 'High-performance rubber track.',
      'features': ['Triple steel cord', 'Replaceable rubber pads'],
      'applications': ['Compact Track Loaders'],
      'compatibleEquipment': ['Bobcat T870', 'Kubota SVL97-2'],
      'images': [
        {'url': 'https://example.com/track.jpg', 'is_primary': true},
      ],
      'specifications': [
        {'spec_type': 'DIMENSION', 'spec_key': 'Size', 'spec_value': '400x86x52'},
        {'spec_type': 'DIMENSION', 'spec_key': 'Width', 'spec_value': '400 mm'},
        {'spec_type': 'DIMENSION', 'spec_key': 'Pitch', 'spec_value': '86 mm'},
        {'spec_type': 'DIMENSION', 'spec_key': 'Links', 'spec_value': '52'},
        {'spec_type': 'DIMENSION', 'spec_key': 'Pad Width', 'spec_value': '430 mm'},
        {'spec_type': 'SPECIFICATION', 'spec_key': 'Shoe Type', 'spec_value': 'Triple grouser'},
      ],
      'is_new': false,
      'is_featured': true,
    };

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late ApiClient apiClient;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    apiClient = ApiClient();
  });

  tearDown(() {
    apiClient.resetClient();
  });

  group('ProductAvailability & Repository Contract Tests', () {
    test('ProductAvailability.tryFromJson parses stock, lead time, and distributors', () {
      final parsed = ProductAvailability.tryFromJson({
        'stock_status': 'in_stock',
        'stock_quantity': 14,
        'lead_time': '2-3 business days',
        'last_updated': '2026-10-15',
        'distributors': [
          {
            'id': 'dist_1',
            'name': 'Alpine Equipment GmbH',
            'city': 'Munich',
            'country': 'Germany',
            'stock_status': 'low_stock',
            'stock_quantity': 4,
            'lead_time': '24h',
          }
        ],
      });

      expect(parsed, isNotNull);
      expect(parsed!.status, StockStatus.inStock);
      expect(parsed.displayStatus, 'In Stock');
      expect(parsed.stockQuantity, 14);
      expect(parsed.leadTime, '2-3 business days');
      expect(parsed.distributors.length, 1);
      expect(parsed.distributors.first.distributorName, 'Alpine Equipment GmbH');
      expect(parsed.distributors.first.status, StockStatus.lowStock);
    });

    test('ProductAvailability.tryFromJson returns null when availability data is absent', () {
      expect(ProductAvailability.tryFromJson(null), isNull);
      expect(ProductAvailability.tryFromJson({}), isNull);
      expect(ProductAvailability.tryFromJson({'id': 'p1', 'name': 'Tire'}), isNull);
    });

    test('ProductRepository.getCategoryFilters parses Map {filters: [...]} format and handles 404', () async {
      apiClient.setClientForTesting(_MockHttpClient((req) async {
        if (req.url.path == '/api/v1/categories/skid-steer/filters') {
          return http.Response(
            jsonEncode({
              'success': true,
              'data': {
                'category_id': 'skid-steer',
                'filters': [
                  {'key': 'Size', 'values': ['10-16.5', '12-16.5']},
                  {'key': 'Ply Rating', 'values': ['10PR', '12PR']},
                ],
              },
            }),
            200,
            headers: {'content-type': 'application/json'},
          );
        }
        return http.Response(jsonEncode({'success': false}), 404);
      }));

      final repo = ProductRepository(apiClient: apiClient);
      final filters = await repo.getCategoryFilters('skid-steer');
      expect(filters.length, 2);
      expect(filters.first['key'], 'Size');

      final missing = await repo.getCategoryFilters('empty-cat');
      expect(missing, isEmpty);
    });

    test('ProductRepository.getProductAvailability handles 200, 404, and 500', () async {
      apiClient.setClientForTesting(_MockHttpClient((req) async {
        if (req.url.path == '/api/v1/products/p1/availability') {
          return http.Response(
            jsonEncode({
              'success': true,
              'data': {'stock_status': 'made_to_order', 'lead_time': '2 weeks'},
            }),
            200,
            headers: {'content-type': 'application/json'},
          );
        }
        if (req.url.path == '/api/v1/products/p2/availability') {
          return http.Response('Not found', 404);
        }
        return http.Response(
          jsonEncode({'success': false, 'error': {'message': 'Inventory error'}}),
          500,
          headers: {'content-type': 'application/json'},
        );
      }));

      final repo = ProductRepository(apiClient: apiClient);
      final avail = await repo.getProductAvailability('p1');
      expect(avail?.status, StockStatus.madeToOrder);
      expect(avail?.leadTime, '2 weeks');

      final missing = await repo.getProductAvailability('p2');
      expect(missing, isNull);

      expect(
        () => repo.getProductAvailability('p3'),
        throwsA(isA<ProductException>()),
      );
    });
  });

  group('ProductDiscoveryService Unit Tests', () {
    test('selectProducts, findReplacementTracks, and findRubberPads match literal catalogue data', () async {
      apiClient.setClientForTesting(_MockHttpClient((req) async {
        if (req.url.path == '/api/v1/categories') {
          return http.Response(
            jsonEncode({
              'success': true,
              'data': [
                {'id': 'skid-steer', 'name': 'Skid Steer Tires', 'slug': 'skid-steer'},
                {'id': 'rubber-tracks', 'name': 'Rubber Tracks', 'slug': 'rubber-tracks'},
              ],
            }),
            200,
            headers: {'content-type': 'application/json'},
          );
        }
        if (req.url.path == '/api/v1/products') {
          return http.Response(
            jsonEncode({
              'success': true,
              'data': [_sampleTireJson(), _sampleTrackJson()],
            }),
            200,
            headers: {'content-type': 'application/json'},
          );
        }
        return http.Response('Not found', 404);
      }));

      final repo = ProductRepository(apiClient: apiClient);
      final service = ProductDiscoveryService(productRepository: repo, apiClient: apiClient);

      final prodRes = await service.selectProducts(
        const ProductSelectorCriteria(
          productType: 'tires',
          equipmentModel: 'Bobcat S650',
        ),
      );
      expect(prodRes.items.length, 1);
      expect(prodRes.items.first.id, 'p1');
      expect(prodRes.isCompatibilityMatrixPending, true);

      final trackRes = await service.findReplacementTracks(
        const ReverseTrackCriteria(width: '400 mm', pitch: '86 mm', links: '52'),
      );
      expect(trackRes.items.length, 1);
      expect(trackRes.items.first.id, 'p3');

      final padRes = await service.findRubberPads(
        const RubberPadCriteria(padWidth: '430 mm'),
      );
      expect(padRes.items.length, 1);
      expect(padRes.items.first.id, 'p3');
    });
  });

  group('Catalogue, Filters, Details & Availability Widget Tests', () {
    testWidgets('ProductsScreen shows quick range buttons and discovery selectors', (tester) async {
      apiClient.setClientForTesting(_MockHttpClient((req) async {
        if (req.url.path == '/api/v1/categories') {
          return http.Response(
            jsonEncode({
              'success': true,
              'data': [
                {'id': 'skid-steer', 'name': 'Skid Steer Tires', 'slug': 'skid-steer'},
              ],
            }),
            200,
            headers: {'content-type': 'application/json'},
          );
        }
        if (req.url.path == '/api/v1/products') {
          return http.Response(
            jsonEncode({'success': true, 'data': [_sampleTireJson()]}),
            200,
            headers: {'content-type': 'application/json'},
          );
        }
        return http.Response('Not found', 404);
      }));

      final repo = ProductRepository(apiClient: apiClient);
      await tester.pumpWidget(
        ChangeNotifierProvider(
          create: (_) => AppState(),
          child: MaterialApp(home: ProductsScreen(repository: repo)),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('All Products'), findsOneWidget);
      expect(find.text('Tires'), findsOneWidget);
      expect(find.text('Tracks'), findsOneWidget);
      expect(find.text('PRODUCT DISCOVERY & SELECTORS'), findsOneWidget);
      expect(find.text('Product Selector'), findsOneWidget);
      expect(find.text('Reverse Track Selector'), findsOneWidget);
      expect(find.text('Rubber Pad Selector'), findsOneWidget);
    });

    testWidgets('ProductListingScreen supports category switching and multi-attribute filters + reset', (tester) async {
      apiClient.setClientForTesting(_MockHttpClient((req) async {
        if (req.url.path == '/api/v1/categories') {
          return http.Response(
            jsonEncode({
              'success': true,
              'data': [
                {'id': 'skid-steer', 'name': 'Skid Steer Tires', 'slug': 'skid-steer'},
                {'id': 'rubber-tracks', 'name': 'Rubber Tracks', 'slug': 'rubber-tracks'},
              ],
            }),
            200,
            headers: {'content-type': 'application/json'},
          );
        }
        if (req.url.path == '/api/v1/products') {
          final cat = req.url.queryParameters['category'];
          final items = cat == 'rubber-tracks'
              ? [_sampleTrackJson()]
              : [_sampleTireJson(), _sampleTireJson(id: 'p2', name: 'XTR 770', pid: 'XTR-770', size: '12-16.5')];
          return http.Response(
            jsonEncode({'success': true, 'data': items}),
            200,
            headers: {'content-type': 'application/json'},
          );
        }
        return http.Response('Not found', 404);
      }));

      final repo = ProductRepository(apiClient: apiClient);
      await tester.pumpWidget(
        ChangeNotifierProvider(
          create: (_) => AppState(),
          child: MaterialApp(
            home: ProductListingScreen(
              categoryId: 'skid-steer',
              categoryName: 'Skid Steer Tires',
              repository: repo,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('SKS S1 Skid Steer Tire'), findsOneWidget);
      expect(find.text('XTR 770'), findsOneWidget);

      // Open Filters sheet and filter by Size 12-16.5
      await tester.tap(find.text('Filters'));
      await tester.pumpAndSettle();
      final sizeChip = find.widgetWithText(FilterChip, '12-16.5');
      await tester.ensureVisible(sizeChip);
      await tester.tap(sizeChip);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Apply Filters'));
      await tester.pumpAndSettle();

      expect(find.text('SKS S1 Skid Steer Tire'), findsNothing);
      expect(find.text('XTR 770'), findsOneWidget);
      expect(find.text('Filters (1)'), findsOneWidget);

      // Clear all filters
      await tester.tap(find.text('Clear all'));
      await tester.pumpAndSettle();
      expect(find.text('SKS S1 Skid Steer Tire'), findsOneWidget);

      // Switch category via category switcher
      await tester.tap(find.text('Rubber Tracks').first);
      await tester.pumpAndSettle();
      expect(find.text('CTL 400 Rubber Track'), findsOneWidget);
    });

    testWidgets('ProductDetailScreen displays PID, availability, performance, dimensions, and handles incomplete data', (tester) async {
      apiClient.setClientForTesting(_MockHttpClient((req) async {
        if (req.url.path == '/api/v1/products/p1/availability') {
          return http.Response(
            jsonEncode({
              'success': true,
              'data': {
                'stock_status': 'in_stock',
                'stock_quantity': 8,
                'lead_time': '48 hours',
                'distributors': [
                  {
                    'id': 'd1',
                    'name': 'Munich Depot',
                    'city': 'Munich',
                    'country': 'Germany',
                    'stock_status': 'in_stock',
                  }
                ],
              },
            }),
            200,
            headers: {'content-type': 'application/json'},
          );
        }
        return http.Response('Not found', 404);
      }));

      final product = Product.fromJson(_sampleTireJson());
      final repo = ProductRepository(apiClient: apiClient);

      await tester.pumpWidget(
        ChangeNotifierProvider(
          create: (_) => AppState(),
          child: MaterialApp(
            home: ProductDetailScreen(product: product, repository: repo),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Overview: PID + Availability
      expect(find.text('PRODUCT IDENTIFICATION (PID)'), findsOneWidget);
      expect(find.text('PRODUCT AVAILABILITY'), findsOneWidget);
      expect(find.text('In Stock'), findsNWidgets(2));
      expect(find.text('Lead Time: 48 hours'), findsOneWidget);
      expect(find.text('Munich Depot'), findsOneWidget);

      // Specs tab: Performance Details + Technical Specifications
      await tester.tap(find.text('Specs'));
      await tester.pumpAndSettle();
      expect(find.text('PERFORMANCE DETAILS'), findsOneWidget);
      expect(find.text('TECHNICAL SPECIFICATIONS'), findsOneWidget);

      // Dimensions tab: All dimension specs
      await tester.tap(find.text('Dimensions'));
      await tester.pumpAndSettle();
      expect(find.text('Overall Diameter'), findsOneWidget);
      expect(find.text('680 mm'), findsOneWidget);

      // Documents tab: PID document section
      await tester.tap(find.text('Documents'));
      await tester.pumpAndSettle();
      expect(find.text('PRODUCT IDENTIFICATION DOCUMENT (PID)'), findsOneWidget);
    });

    testWidgets('ProductDetailScreen handles empty/incomplete product and pending availability safely', (tester) async {
      apiClient.setClientForTesting(_MockHttpClient((req) async {
        return http.Response('Not found', 404);
      }));

      const minimal = Product(
        id: 'min_1',
        name: 'Minimal Product',
        pid: '',
        category: '',
        categoryName: '',
        size: 'Standard',
        plyRating: 'N/A',
        treadDepth: 'N/A',
        loadIndex: 'N/A',
        maxLoad: 'N/A',
        maxSpeed: 'N/A',
        description: '',
        features: [],
        applications: [],
        compatibleEquipment: [],
        specifications: {},
        image: '',
        isNew: false,
        isFeatured: false,
        rating: 4.0,
        reviewCount: 0,
      );

      final repo = ProductRepository(apiClient: apiClient);
      await tester.pumpWidget(
        ChangeNotifierProvider(
          create: (_) => AppState(),
          child: MaterialApp(
            home: ProductDetailScreen(product: minimal, repository: repo),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Minimal Product'), findsOneWidget);
      expect(find.text('Availability Pending / Not Reported'), findsOneWidget);
    });
  });

  group('Guided Selectors Widget Tests (E, F, G)', () {
    late ProductRepository repo;
    late ProductDiscoveryService service;

    setUp(() {
      apiClient.setClientForTesting(_MockHttpClient((req) async {
        if (req.url.path == '/api/v1/categories') {
          return http.Response(
            jsonEncode({
              'success': true,
              'data': [
                {'id': 'skid-steer', 'name': 'Skid Steer Tires', 'slug': 'skid-steer'},
                {'id': 'rubber-tracks', 'name': 'Rubber Tracks', 'slug': 'rubber-tracks'},
              ],
            }),
            200,
            headers: {'content-type': 'application/json'},
          );
        }
        if (req.url.path == '/api/v1/products') {
          return http.Response(
            jsonEncode({
              'success': true,
              'data': [_sampleTireJson(), _sampleTrackJson()],
            }),
            200,
            headers: {'content-type': 'application/json'},
          );
        }
        return http.Response('Not found', 404);
      }));
      repo = ProductRepository(apiClient: apiClient);
      service = ProductDiscoveryService(productRepository: repo, apiClient: apiClient);
    });

    testWidgets('ProductSelectorScreen validates step 1 & step 2, retains values on Back, and displays results', (tester) async {
      await tester.pumpWidget(
        ChangeNotifierProvider(
          create: (_) => AppState(),
          child: MaterialApp(
            home: ProductSelectorScreen(repository: repo, discoveryService: service),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Step 1 validation without selection
      await tester.tap(find.text('Next: Equipment & Application'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Please select a product range'), findsOneWidget);

      // Select Tires and go to Step 2
      await tester.tap(find.text('Compact Construction Tires'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Next: Equipment & Application'));
      await tester.pumpAndSettle();

      // Step 2 validation without selection
      final findBtn = find.text('Find Products');
      await tester.ensureVisible(findBtn);
      await tester.tap(findBtn);
      await tester.pumpAndSettle();
      expect(find.textContaining('Select at least an application'), findsOneWidget);

      // Go Back to Step 1 and verify selection retained, then go forward again
      final backBtn = find.text('Back');
      await tester.ensureVisible(backBtn);
      await tester.tap(backBtn);
      await tester.pumpAndSettle();
      final chip = tester.widget<ChoiceChip>(
        find.widgetWithText(ChoiceChip, 'Compact Construction Tires'),
      );
      expect(chip.selected, isTrue);

      await tester.ensureVisible(find.text('Next: Equipment & Application'));
      await tester.tap(find.text('Next: Equipment & Application'));
      await tester.pumpAndSettle();

      // Choose Application dropdown value
      await tester.tap(find.text('Select an application'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Skid Steer Loaders').last);
      await tester.pumpAndSettle();

      await tester.ensureVisible(find.text('Find Products'));
      await tester.tap(find.text('Find Products'));
      await tester.pumpAndSettle();

      expect(find.text('SKS S1 Skid Steer Tire'), findsOneWidget);
    });

    testWidgets('ReverseTrackSelectorScreen validates empty form and finds replacement track', (tester) async {
      await tester.pumpWidget(
        ChangeNotifierProvider(
          create: (_) => AppState(),
          child: MaterialApp(
            home: ReverseTrackSelectorScreen(repository: repo, discoveryService: service),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final submitBtn = find.text('Find Replacement Tracks');
      await tester.ensureVisible(submitBtn);
      await tester.tap(submitBtn);
      await tester.pumpAndSettle();
      expect(find.textContaining('Enter a track size / PID'), findsOneWidget);

      await tester.ensureVisible(find.byType(TextFormField));
      await tester.enterText(find.byType(TextFormField), '400x86x52');
      await tester.ensureVisible(submitBtn);
      await tester.tap(submitBtn);
      await tester.pumpAndSettle();

      expect(find.text('CTL 400 Rubber Track'), findsOneWidget);

      // Back retains entered text
      final backBtn = find.text('Back to Track Details');
      await tester.ensureVisible(backBtn);
      await tester.tap(backBtn);
      await tester.pumpAndSettle();
      expect(find.text('400x86x52'), findsOneWidget);
    });

    testWidgets('RubberPadSelectorScreen validates empty form and handles no-results & matching items', (tester) async {
      await tester.pumpWidget(
        ChangeNotifierProvider(
          create: (_) => AppState(),
          child: MaterialApp(
            home: RubberPadSelectorScreen(repository: repo, discoveryService: service),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final submitBtn = find.text('Find Rubber Pads');
      await tester.ensureVisible(submitBtn);
      await tester.tap(submitBtn);
      await tester.pumpAndSettle();
      expect(find.textContaining('Select an equipment model'), findsOneWidget);

      await tester.ensureVisible(find.byType(TextFormField));
      await tester.enterText(find.byType(TextFormField), 'nonexistent-pad');
      await tester.ensureVisible(submitBtn);
      await tester.tap(submitBtn);
      await tester.pumpAndSettle();
      expect(find.text('No Matching Rubber Pads Found'), findsOneWidget);

      await tester.ensureVisible(find.text('Modify Selections'));
      await tester.tap(find.text('Modify Selections'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.byType(TextFormField));
      await tester.enterText(find.byType(TextFormField), '430 mm');
      await tester.ensureVisible(submitBtn);
      await tester.tap(submitBtn);
      await tester.pumpAndSettle();
      expect(find.text('CTL 400 Rubber Track'), findsOneWidget);
    });
  });
}
