import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:camso_mobile/core/api/api_client.dart';
import 'package:camso_mobile/models/product.dart';
import 'package:camso_mobile/models/search_discovery_options.dart';
import 'package:camso_mobile/repositories/search_repository.dart';
import 'package:camso_mobile/screens/search_screen.dart';
import 'package:camso_mobile/services/search_media_service.dart';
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

class _FakeVoiceService implements VoiceSearchService {
  VoiceInitStatus initStatus;
  bool _listening = false;
  void Function(String words, bool isFinal)? _onResult;
  bool cancelled = false;
  bool stopped = false;

  _FakeVoiceService({this.initStatus = VoiceInitStatus.ready});

  @override
  bool get isListening => _listening;

  @override
  Future<VoiceInitStatus> initialize({
    void Function(String status)? onStatus,
    void Function(String error)? onError,
  }) async {
    return initStatus;
  }

  @override
  Future<void> startListening({
    required void Function(String recognizedWords, bool isFinal) onResult,
  }) async {
    _listening = true;
    _onResult = onResult;
  }

  void emitSpeech(String words, {bool isFinal = false}) {
    _onResult?.call(words, isFinal);
    if (isFinal) _listening = false;
  }

  @override
  Future<void> stopListening() async {
    stopped = true;
    _listening = false;
  }

  @override
  Future<void> cancelListening() async {
    cancelled = true;
    _listening = false;
  }
}

class _FakeImagePickerService implements ImagePickerService {
  PickedSearchImage? imageToReturn;
  ImagePickException? exceptionToThrow;
  ImageSource? lastSource;

  @override
  Future<PickedSearchImage?> pickImage(ImageSource source) async {
    lastSource = source;
    if (exceptionToThrow != null) throw exceptionToThrow!;
    return imageToReturn;
  }
}

// 1x1 transparent PNG bytes
final Uint8List _validPngBytes = Uint8List.fromList([
  0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A, 0x00, 0x00, 0x00, 0x0D,
  0x49, 0x48, 0x44, 0x52, 0x00, 0x00, 0x00, 0x01, 0x00, 0x00, 0x00, 0x01,
  0x08, 0x06, 0x00, 0x00, 0x00, 0x1F, 0x15, 0xC4, 0x89, 0x00, 0x00, 0x00,
  0x0A, 0x49, 0x44, 0x41, 0x54, 0x78, 0x9C, 0x63, 0x00, 0x01, 0x00, 0x00,
  0x05, 0x00, 0x01, 0x0D, 0x0A, 0x2D, 0xB4, 0x00, 0x00, 0x00, 0x00, 0x49,
  0x45, 0x4E, 0x44, 0xAE, 0x42, 0x60, 0x82,
]);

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

  group('SearchRepository & Discovery Options Unit Tests', () {
    test('getPopularSearchesWithMeta returns empty when API is unavailable (no hardcoded fallback)', () async {
      apiClient.setClientForTesting(_MockHttpClient((_) async {
        return http.Response('Server Error', 500);
      }));

      final repo = SearchRepository(apiClient: apiClient);
      final res = await repo.getPopularSearchesWithMeta();
      expect(res.terms, isEmpty);
      expect(res.regionLabel, isNull);
    });

    test('getPopularSearchesWithMeta parses region metadata and terms when supplied', () async {
      apiClient.setClientForTesting(_MockHttpClient((_) async {
        return http.Response(
          jsonEncode({
            'success': true,
            'data': {
              'region': 'Europe',
              'terms': [
                {'query_text': 'SKS S1'},
                {'query_text': 'CTL 400'},
              ],
            },
          }),
          200,
          headers: {'content-type': 'application/json'},
        );
      }));

      final repo = SearchRepository(apiClient: apiClient);
      final res = await repo.getPopularSearchesWithMeta();
      expect(res.regionLabel, 'Europe');
      expect(res.terms, ['SKS S1', 'CTL 400']);
    });

    test('Recent searches persist in SharedPreferences, deduplicate latest-first, and clear cleanly', () async {
      apiClient.setClientForTesting(_MockHttpClient((_) async {
        return http.Response('Unauthorized', 401);
      }));

      final repo = SearchRepository(apiClient: apiClient);
      await repo.addRecentSearch('SKS S1');
      await repo.addRecentSearch('CTL 400');
      await repo.addRecentSearch('sks s1'); // duplicate case-insensitive

      final recent = await repo.getRecentSearches();
      expect(recent, ['sks s1', 'CTL 400']);

      await repo.clearRecentSearches();
      final afterClear = await repo.getRecentSearches();
      expect(afterClear, isEmpty);
    });

    test('searchByImage returns integration-pending on 404 and parses results on 200', () async {
      apiClient.setClientForTesting(_MockHttpClient((req) async {
        expect(req.url.path, '/api/v1/search/image');
        return http.Response('Not Found', 404);
      }));

      final repo = SearchRepository(apiClient: apiClient);
      final pending = await repo.searchByImage(
        bytes: _validPngBytes,
        filename: 'tire.png',
      );
      expect(pending.isIntegrationPending, isTrue);
      expect(pending.items, isEmpty);

      apiClient.setClientForTesting(_MockHttpClient((req) async {
        return http.Response(
          jsonEncode({
            'success': true,
            'data': [
              {
                'id': 'img_match_1',
                'name': 'XTR 770 Extreme Terrain Tire',
                'pid': 'XTR770-12-16.5',
                'category_id': 'skid-steer',
                'images': [],
                'specifications': [],
              }
            ],
          }),
          200,
          headers: {'content-type': 'application/json'},
        );
      }));

      final matched = await repo.searchByImage(
        bytes: _validPngBytes,
        filename: 'tire.png',
      );
      expect(matched.isIntegrationPending, isFalse);
      expect(matched.items.length, 1);
      expect(matched.items.first.pid, 'XTR770-12-16.5');
    });

    test('SearchDiscoveryOptions enforces dependent dropdown filtering', () {
      const options = SearchDiscoveryOptions(
        categories: [
          {'id': 'cat_tire', 'name': 'Skid Steer Tires', 'slug': 'skid-steer'},
          {'id': 'cat_track', 'name': 'Rubber Tracks', 'slug': 'rubber-tracks'},
        ],
        applicationTypes: ['Construction Sites', 'Landscaping'],
        equipmentModels: ['Bobcat S650', 'Bobcat T870'],
        vehicleModels: ['Skid Loader'],
        industrySegments: ['Construction'],
        catalogProducts: [
          Product(
            id: 'p1',
            name: 'SKS S1',
            pid: 'SKS-1',
            category: 'cat_tire',
            categoryName: 'Skid Steer Tires',
            size: '10-16.5',
            plyRating: '10PR',
            treadDepth: '22mm',
            loadIndex: '128',
            maxLoad: '2630 kg',
            maxSpeed: '40 km/h',
            description: '',
            features: [],
            applications: ['Construction Sites'],
            compatibleEquipment: ['Bobcat S650'],
            specifications: {
              'Vehicle Model': 'Skid Loader',
              'Industry Segment': 'Construction',
            },
            image: '',
            isNew: false,
            isFeatured: false,
            rating: 4.5,
            reviewCount: 5,
          ),
        ],
      );

      expect(
        options.availableApplicationsForTest(),
        ['Construction Sites', 'Landscaping'],
      );
      expect(
        options.availableApplicationTypes(categoryName: 'Skid Steer Tires'),
        ['Construction Sites'],
      );
      expect(
        options.availableEquipmentModels(categoryName: 'Rubber Tracks'),
        isEmpty,
      );
    });
  });

  group('SearchScreen Full Discovery Widget Tests', () {
    late SearchRepository searchRepo;
    late int searchRequests;

    setUp(() {
      searchRequests = 0;
      apiClient.setClientForTesting(_MockHttpClient((req) async {
        if (req.url.path == '/api/v1/search/popular') {
          return http.Response(
            jsonEncode({
              'success': true,
              'data': {
                'region': 'DACH',
                'terms': [
                  {'query_text': 'SKS S1'},
                  {'query_text': 'CTL 400'},
                ],
              },
            }),
            200,
            headers: {'content-type': 'application/json'},
          );
        }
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
              'data': [
                {
                  'id': 'p1',
                  'name': 'SKS S1 Skid Steer Tire',
                  'pid': 'SKS-S1',
                  'category_id': 'skid-steer',
                  'category': {'id': 'skid-steer', 'name': 'Skid Steer Tires'},
                  'applications': ['Demolition'],
                  'compatibleEquipment': ['Bobcat S650'],
                  'specifications': [
                    {'spec_key': 'Vehicle Model', 'spec_value': 'Wheeled Loader'},
                    {'spec_key': 'Industry Segment', 'spec_value': 'Mining & Quarry'},
                  ],
                  'images': [],
                },
              ],
            }),
            200,
            headers: {'content-type': 'application/json'},
          );
        }
        if (req.url.path == '/api/v1/search') {
          searchRequests++;
          return http.Response(
            jsonEncode({
              'success': true,
              'data': {
                'items': [
                  {
                    'id': 'p1',
                    'name': 'SKS S1 Skid Steer Tire',
                    'pid': 'SKS-S1',
                    'category_id': 'skid-steer',
                    'category': {'id': 'skid-steer', 'name': 'Skid Steer Tires'},
                    'applications': ['Demolition'],
                    'compatibleEquipment': ['Bobcat S650'],
                    'specifications': [
                      {'spec_key': 'Vehicle Model', 'spec_value': 'Wheeled Loader'},
                      {'spec_key': 'Industry Segment', 'spec_value': 'Mining & Quarry'},
                    ],
                    'images': [],
                  },
                ],
              },
            }),
            200,
            headers: {'content-type': 'application/json'},
          );
        }
        return http.Response(jsonEncode({'success': true, 'data': []}), 200,
            headers: {'content-type': 'application/json'});
      }));
      searchRepo = SearchRepository(apiClient: apiClient);
    });

    testWidgets('Displays popular (with region), empty recent state, and 5 Guided Search dropdowns with validation', (tester) async {
      await tester.pumpWidget(
        ChangeNotifierProvider(
          create: (_) => AppState(),
          child: MaterialApp(home: SearchScreen(searchRepository: searchRepo)),
        ),
      );
      await tester.pumpAndSettle();

      // Recent searches empty state
      expect(find.text('RECENT SEARCHES'), findsOneWidget);
      expect(find.textContaining('No recent searches yet'), findsOneWidget);

      // Popular with geographical region
      expect(find.text('POPULAR IN DACH'), findsOneWidget);
      expect(find.text('SKS S1'), findsOneWidget);

      // Guided Search 5 fields
      expect(find.text('GUIDED SEARCH'), findsOneWidget);
      expect(find.text('Vehicle Model'), findsOneWidget);
      expect(find.text('Equipment Model'), findsOneWidget);
      expect(find.text('Application Type'), findsOneWidget);
      expect(find.text('Industry Segment'), findsOneWidget);
      expect(find.text('Category'), findsOneWidget);

      // Validation on empty Guided Search submit
      final verticalScroll = find.byType(Scrollable).last;
      final submitBtn = find.text('Search Products');
      await tester.scrollUntilVisible(submitBtn, 150, scrollable: verticalScroll);
      await tester.pumpAndSettle();
      await tester.tap(submitBtn);
      await tester.pumpAndSettle();
      expect(
        find.textContaining('Please select at least one guided search option'),
        findsOneWidget,
      );

      // Select Category and submit Guided Search
      final catHint = find.text('All Category');
      await tester.scrollUntilVisible(catHint, -150, scrollable: verticalScroll);
      await tester.pumpAndSettle();
      await tester.tap(catHint);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Skid Steer Tires').last);
      await tester.pumpAndSettle();

      await tester.scrollUntilVisible(submitBtn, 150, scrollable: verticalScroll);
      await tester.pumpAndSettle();
      await tester.tap(submitBtn);
      await tester.pumpAndSettle();

      expect(find.text('SKS S1 Skid Steer Tire'), findsOneWidget);
      expect(find.text('Filters (1)'), findsOneWidget);
    });

    testWidgets('Tapping popular term populates search, adds recent history, and confirms clear history', (tester) async {
      await tester.pumpWidget(
        ChangeNotifierProvider(
          create: (_) => AppState(),
          child: MaterialApp(home: SearchScreen(searchRepository: searchRepo)),
        ),
      );
      await tester.pumpAndSettle();

      final verticalScroll = find.byType(Scrollable).last;
      final popularChip = find.text('SKS S1');
      await tester.scrollUntilVisible(popularChip, 150, scrollable: verticalScroll);
      await tester.pumpAndSettle();
      await tester.tap(popularChip);
      await tester.pumpAndSettle();

      expect(find.text('SKS S1 Skid Steer Tire'), findsOneWidget);
      expect(searchRequests, 1);

      // Clear search query to inspect recent searches
      await tester.tap(find.byTooltip('Clear search text'));
      await tester.pumpAndSettle();

      expect(find.text('Clear all'), findsOneWidget);
      await tester.tap(find.text('Clear all'));
      await tester.pumpAndSettle();

      // Confirmation dialog
      expect(find.text('Clear search history?'), findsOneWidget);
      await tester.tap(find.text('Clear'));
      await tester.pumpAndSettle();

      expect(find.textContaining('No recent searches yet'), findsOneWidget);
    });

    testWidgets('Voice search handles permission denied, listening, transcription, and cancellation', (tester) async {
      final deniedVoice = _FakeVoiceService(initStatus: VoiceInitStatus.permissionDenied);
      await tester.pumpWidget(
        ChangeNotifierProvider(
          create: (_) => AppState(),
          child: MaterialApp(
            home: SearchScreen(
              key: const ValueKey('voice_denied'),
              searchRepository: searchRepo,
              voiceSearchService: deniedVoice,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byTooltip('Voice search'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Microphone permission was denied'), findsOneWidget);

      // Ready voice service with live transcription and cancel
      final readyVoice = _FakeVoiceService(initStatus: VoiceInitStatus.ready);
      await tester.pumpWidget(
        ChangeNotifierProvider(
          create: (_) => AppState(),
          child: MaterialApp(
            home: SearchScreen(
              key: const ValueKey('voice_ready'),
              searchRepository: searchRepo,
              voiceSearchService: readyVoice,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byTooltip('Voice search'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Listening...'), findsOneWidget);

      readyVoice.emitSpeech('SKS S1', isFinal: false);
      await tester.pumpAndSettle();
      expect(find.text('Search Now'), findsOneWidget);

      // Cancel restores pre-voice empty text
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(readyVoice.cancelled, isTrue);
      expect(find.textContaining('Listening...'), findsNothing);
    });

    testWidgets('Image search handles gallery selection, preview, removal, permission denied, and submission', (tester) async {
      final picker = _FakeImagePickerService()
        ..exceptionToThrow = const ImagePickException(
          ImagePickFailureReason.permissionDenied,
          'Photo library permission was denied.',
        );

      await tester.pumpWidget(
        ChangeNotifierProvider(
          create: (_) => AppState(),
          child: MaterialApp(
            home: SearchScreen(
              searchRepository: searchRepo,
              imagePickerService: picker,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Permission denied state
      await tester.tap(find.byTooltip('Image search'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Choose from Gallery'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Photo library permission was denied'), findsOneWidget);

      // Valid image selection, preview, and submission
      picker.exceptionToThrow = null;
      picker.imageToReturn = PickedSearchImage(
        bytes: _validPngBytes,
        filename: 'skid_tire.png',
      );

      await tester.tap(find.byTooltip('Image search'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Take Photo with Camera'));
      await tester.pumpAndSettle();

      expect(picker.lastSource, ImageSource.camera);
      expect(find.text('IMAGE SEARCH PREVIEW'), findsOneWidget);
      expect(find.text('skid_tire.png'), findsOneWidget);

      // Submit image search (hits mocked /search/image -> 200 empty -> pending or results)
      await tester.tap(find.text('Search by Image'));
      await tester.pumpAndSettle();

      // Remove image
      await tester.tap(find.text('Remove'));
      await tester.pumpAndSettle();
      expect(find.text('IMAGE SEARCH PREVIEW'), findsNothing);
    });

    testWidgets('SearchFilterSheet applies and resets filters while preserving search query', (tester) async {
      await tester.pumpWidget(
        ChangeNotifierProvider(
          create: (_) => AppState(),
          child: MaterialApp(home: SearchScreen(searchRepository: searchRepo)),
        ),
      );
      await tester.pumpAndSettle();

      // Enter query first
      await tester.enterText(find.byType(TextField), 'SKS');
      await tester.testTextInput.receiveAction(TextInputAction.search);
      await tester.pumpAndSettle();
      expect(searchRequests, 1);

      // Open SearchFilterSheet
      await tester.tap(find.text('Filters'));
      await tester.pumpAndSettle();
      expect(find.text('Search Filters'), findsOneWidget);

      // Select Category and Application Type chips
      await tester.tap(find.text('Skid Steer Tires').last);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Demolition').last);
      await tester.pumpAndSettle();

      await tester.tap(find.text('Apply Filters'));
      await tester.pumpAndSettle();

      expect(find.text('Filters (2)'), findsOneWidget);
      expect(find.text('SKS'), findsOneWidget);
      expect(searchRequests, 2);

      // Reset Filters preserves the text query
      await tester.tap(find.text('Reset Filters'));
      await tester.pumpAndSettle();

      expect(find.text('Filters'), findsOneWidget);
      expect(find.text('SKS'), findsOneWidget);
      expect(searchRequests, 3);
    });

    testWidgets('SearchScreen renders cleanly without overflow on narrow 360px screen', (tester) async {
      tester.view.physicalSize = const Size(360, 640);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      await tester.pumpWidget(
        ChangeNotifierProvider(
          create: (_) => AppState(),
          child: MaterialApp(home: SearchScreen(searchRepository: searchRepo)),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('SEARCH'), findsOneWidget);
      expect(find.text('GUIDED SEARCH'), findsOneWidget);
    });
  });
}

extension on SearchDiscoveryOptions {
  List<String> availableApplicationsForTest() => applicationTypes;
}
