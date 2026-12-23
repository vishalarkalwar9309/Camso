import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:camso_mobile/core/api/api_client.dart';
import 'package:camso_mobile/core/auth/auth_service.dart';
import 'package:camso_mobile/core/auth/auth_session.dart';
import 'package:camso_mobile/models/app_role.dart';
import 'package:camso_mobile/models/product.dart';
import 'package:camso_mobile/repositories/asset_repository.dart';
import 'package:camso_mobile/repositories/content_repository.dart';
import 'package:camso_mobile/repositories/product_repository.dart';
import 'package:camso_mobile/repositories/search_repository.dart';
import 'package:camso_mobile/repositories/training_repository.dart';
import 'package:camso_mobile/screens/product_availability_screen.dart';
import 'package:camso_mobile/screens/product_detail_screen.dart';
import 'package:camso_mobile/state/app_state.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    ApiClient().setAuthToken(null);
    ApiClient().setRefreshHandler(null);
  });

  tearDown(() {
    ApiClient().resetClient();
    ApiClient().setAuthToken(null);
    ApiClient().setRefreshHandler(null);
  });

  group('ApiClient URL resolution and 401 refresh interceptor', () {
    test('resolveUrl avoids duplicating /api/v1 for relative API paths', () {
      expect(
        ApiClient.resolveUrl('/api/v1/assets/a1/download'),
        'http://localhost:4000/api/v1/assets/a1/download',
      );
      expect(
        ApiClient.resolveUrl('https://cdn.example.com/signed.pdf'),
        'https://cdn.example.com/signed.pdf',
      );
    });

    test('retries once after 401 using AuthService.refreshActiveSession', () async {
      final session = AuthSession(
        userId: 'u1',
        email: 'user@camso.local',
        displayName: 'User',
        role: AppRole.guest,
        accessToken: 'expired-jwt',
        refreshToken: 'refresh-1',
        isGuest: false,
      );
      SharedPreferences.setMockInitialValues({
        AuthService.sessionKey: session.serialize(),
      });

      final auth = AuthService();
      ApiClient().setAuthToken('expired-jwt');

      int productsCalls = 0;
      ApiClient().setClientForTesting(MockClient((request) async {
        if (request.url.path.endsWith('/auth/refresh')) {
          return http.Response(
            jsonEncode({
              'success': true,
              'data': {
                'tokens': {
                  'access_token': 'fresh-jwt',
                  'refresh_token': 'refresh-2',
                },
              },
            }),
            200,
          );
        }
        if (request.url.path.endsWith('/products')) {
          productsCalls++;
          if (request.headers['Authorization'] == 'Bearer expired-jwt') {
            return http.Response(jsonEncode({'success': false}), 401);
          }
          if (request.headers['Authorization'] == 'Bearer fresh-jwt') {
            return http.Response(
              jsonEncode({'success': true, 'data': []}),
              200,
            );
          }
        }
        return http.Response('{}', 404);
      }));

      final res = await ApiClient().get('/products');
      expect(res.isSuccess, isTrue);
      expect(productsCalls, 2);
      expect(ApiClient().authToken, 'fresh-jwt');
      expect(auth, isNotNull);
    });

    test('AuthService.logout revokes refresh token on backend before clearing', () async {
      final session = AuthSession(
        userId: 'b1',
        email: 'dealer@camso.local',
        displayName: 'Dealer',
        role: AppRole.dealer,
        accessToken: 'jwt-1',
        refreshToken: 'biz-refresh-1',
        isGuest: false,
      );
      SharedPreferences.setMockInitialValues({
        AuthService.sessionKey: session.serialize(),
      });

      String? logoutPath;
      String? sentRefresh;
      ApiClient().setClientForTesting(MockClient((request) async {
        logoutPath = request.url.path;
        final decoded = jsonDecode(request.body) as Map;
        sentRefresh = decoded['refresh_token']?.toString();
        return http.Response(jsonEncode({'success': true}), 200);
      }));

      await AuthService().logout();
      expect(logoutPath, endsWith('/business-auth/logout'));
      expect(sentRefresh, 'biz-refresh-1');
      expect(ApiClient().authToken, isNull);
    });
  });

  group('P2 contract alignment (Search, Employee, Assets, Training)', () {
    test('SearchRepository forwards country, clears stale recent cache on empty response, and parses image terms', () async {
      SharedPreferences.setMockInitialValues({
        'camso_recent_searches': ['stale-query'],
      });

      Uri? lastSearchUri;
      ApiClient().setClientForTesting(MockClient((request) async {
        if (request.url.path.endsWith('/search')) {
          lastSearchUri = request.url;
          return http.Response(
            jsonEncode({'success': true, 'data': {'items': []}}),
            200,
          );
        }
        if (request.url.path.endsWith('/search/recent')) {
          return http.Response(jsonEncode({'success': true, 'data': []}), 200);
        }
        if (request.url.path.endsWith('/search/image')) {
          return http.Response(
            jsonEncode({
              'success': true,
              'data': {
                'status': 'NO_MATCH',
                'extracted_terms': ['10-16.5', 'SKS'],
                'items': [],
                'manual_search': true,
              },
            }),
            200,
          );
        }
        return http.Response('{}', 404);
      }));

      final repo = SearchRepository();
      await repo.searchProducts(
        'skid',
        country: 'FR',
        equipmentModel: 'Skid Steer',
        applicationType: 'Construction',
      );
      expect(lastSearchUri?.queryParameters['country'], 'FR');
      expect(lastSearchUri?.queryParameters['equipment_model'], 'Skid Steer');
      expect(lastSearchUri?.queryParameters['application_type'], 'Construction');

      final recent = await repo.getRecentSearches();
      expect(recent, isEmpty);

      final imgRes = await repo.searchByImage(
        bytes: Uint8List.fromList([1, 2, 3, 4]),
        filename: 'label.png',
      );
      expect(imgRes.status, 'NO_MATCH');
      expect(imgRes.extractedTerms, ['10-16.5', 'SKS']);
      expect(imgRes.manualSearchSuggested, isTrue);
    });

    test('AssetRepository resolves relative download_url and does not fall back to AppContent', () async {
      ApiClient().setClientForTesting(MockClient((request) async {
        if (request.url.path.endsWith('/assets')) {
          return http.Response(jsonEncode({'success': false, 'error': {'message': 'Denied'}}), 403);
        }
        if (request.url.path.endsWith('/assets/a1/download')) {
          return http.Response(
            jsonEncode({
              'success': true,
              'data': {'download_url': 'https://storage.example/signed.pdf'},
            }),
            200,
          );
        }
        return http.Response('{}', 404);
      }));

      final repo = AssetRepository();
      await expectLater(repo.getAssets(), throwsA(isA<AssetException>()));

      final url = await repo.resolveDownloadUrl(assetId: 'a1');
      expect(url, 'https://storage.example/signed.pdf');
    });

    test('TrainingRepository sends revision and Idempotency-Key on assessment submission', () async {
      Map<String, String>? headers;
      Map<String, dynamic>? body;

      ApiClient().setClientForTesting(MockClient((request) async {
        if (request.url.path.endsWith('/training/modules/m1/assess')) {
          headers = request.headers;
          body = jsonDecode(request.body) as Map<String, dynamic>;
          return http.Response(
            jsonEncode({
              'success': true,
              'data': {
                'submission_id': 'sub-1',
                'status': 'PASSED',
                'passed': true,
                'score': 100,
                'max_score': 100,
              },
            }),
            200,
          );
        }
        if (request.url.path.endsWith('/training/lessons/l1/video')) {
          return http.Response(
            jsonEncode({
              'success': true,
              'data': {'video_url': 'https://storage.example/video.mp4'},
            }),
            200,
          );
        }
        return http.Response('{}', 404);
      }));

      final repo = TrainingRepository();
      final result = await repo.submitAssessment(
        assessmentId: 'm1',
        answers: {'q1': '0'},
        revision: 3,
        idempotencyKey: 'idem-123',
      );
      expect(result.passed, isTrue);
      expect(headers?['Idempotency-Key'], 'idem-123');
      expect(body?['revision'], 3);

      final videoUrl = await repo.getLessonVideoUrl('l1');
      expect(videoUrl, 'https://storage.example/video.mp4');
    });

    test('ContentRepository calls authenticated /business/employee/portal endpoint', () async {
      Uri? calledUri;
      ApiClient().setClientForTesting(MockClient((request) async {
        calledUri = request.url;
        return http.Response(
          jsonEncode({
            'success': true,
            'data': {'documents': [], 'engineering_contacts': []},
          }),
          200,
        );
      }));

      final data = await ContentRepository().getEmployeePortal(lang: 'fr');
      expect(calledUri?.path, endsWith('/business/employee/portal'));
      expect(calledUri?.queryParameters['lang'], 'fr');
      expect(data['documents'], isEmpty);
    });
  });

  group('Mobile regression fixes (tokens, bookmark isolation, sharing & availability)', () {
    test('ApiClient never sends fake local tokens as Bearer headers', () async {
      String? capturedAuthHeader;
      ApiClient().setClientForTesting(MockClient((request) async {
        capturedAuthHeader = request.headers['Authorization'];
        return http.Response(jsonEncode({'success': true, 'data': []}), 200);
      }));

      for (final fake in [
        'demo_mode_dealer_token',
        'guest_token_device123',
        'mock_token_xyz',
      ]) {
        expect(ApiClient.isFakeLocalToken(fake), isTrue);
        ApiClient().setAuthToken(fake);
        await ApiClient().get('/products');
        expect(capturedAuthHeader, isNull);
      }

      expect(ApiClient.isFakeLocalToken('eyJhbGciOiJIUzI1NiJ9.a.b'), isFalse);
      ApiClient().setAuthToken('eyJhbGciOiJIUzI1NiJ9.a.b');
      await ApiClient().get('/products');
      expect(capturedAuthHeader, 'Bearer eyJhbGciOiJIUzI1NiJ9.a.b');
    });

    test('Bookmarks are strictly isolated across Employee -> Dealer -> Guest switches', () async {
      ApiClient().setClientForTesting(MockClient((request) async {
        if (request.url.path.endsWith('/login')) {
          final body = jsonDecode(request.body) as Map<String, dynamic>;
          final email = body['email']?.toString() ?? '';
          if (email == 'employee@ceat.com') {
            return http.Response(
              jsonEncode({
                'success': true,
                'data': {
                  'user': {
                    'id': 'emp-1',
                    'email': 'employee@ceat.com',
                    'display_name': 'Jean Schmidt',
                    'role': 'EMPLOYEE',
                    'is_employee': true,
                  },
                  'tokens': {
                    'access_token': 'eyJhbGciOiJIUzI1NiJ9.emp.tok',
                    'refresh_token': 'ref-emp',
                  },
                },
              }),
              200,
            );
          }
          return http.Response(
            jsonEncode({
              'success': true,
              'data': {
                'user': {
                  'id': 'dlr-1',
                  'email': 'dealer@camso.local',
                  'display_name': 'Demo Dealer',
                  'role': 'DEALER',
                  'is_employee': false,
                },
                'tokens': {
                  'access_token': 'eyJhbGciOiJIUzI1NiJ9.dlr.tok',
                  'refresh_token': 'ref-dlr',
                },
              },
            }),
            200,
          );
        }
        if (request.url.path.endsWith('/auth/guest')) {
          return http.Response(
            jsonEncode({
              'success': true,
              'data': {
                'user': {'id': 'guest-dev-1', 'role': 'GUEST'},
                'tokens': {'access_token': 'eyJhbGciOiJIUzI1NiJ9.gst.tok'},
              },
            }),
            200,
          );
        }
        if (request.url.path.endsWith('/bookmarks')) {
          final auth = request.headers['Authorization'] ?? '';
          if (auth.contains('emp')) {
            return http.Response(
              jsonEncode({
                'success': true,
                'data': [
                  {'product_id': 'emp_only_prod'},
                ],
              }),
              200,
            );
          }
          return http.Response(
            jsonEncode({'success': true, 'data': []}),
            200,
          );
        }
        return http.Response(jsonEncode({'success': true, 'data': {}}), 200);
      }));

      final state = AppState(autoInit: false);
      await state.signIn(
        email: 'employee@ceat.com',
        password: 'TestPassword123!',
        role: AppRole.employee,
      );
      expect(state.bookmarks, {'emp_only_prod'});

      // Switch directly to Dealer: Employee bookmark must NOT carry over.
      await state.signIn(
        email: 'dealer@camso.local',
        password: 'TestPassword123!',
        role: AppRole.dealer,
      );
      expect(state.bookmarks, isEmpty);

      state.toggleBookmark('dlr_only_prod');
      await Future<void>.delayed(Duration.zero);
      expect(state.bookmarks, {'dlr_only_prod'});

      // Switch to Guest: Dealer bookmark must NOT leak into Guest.
      await state.continueAsGuest();
      expect(state.bookmarks, isEmpty);
    });

    test('visibleBookmarkCount excludes unresolved/stale IDs so Profile count matches Bookmarks', () {
      final state = AppState(autoInit: false);
      state.productItems = [
        const Product(
          id: 'p1',
          pid: 'PID-1',
          name: 'Tire 1',
          category: 'tracks',
          categoryName: 'Tracks',
          size: '10-16.5',
          plyRating: '10PR',
          treadDepth: '20mm',
          loadIndex: '130A2',
          maxLoad: '2000 kg',
          maxSpeed: '40 km/h',
          description: 'desc',
          features: [],
          applications: [],
          compatibleEquipment: [],
          specifications: {},
          image: '',
          isNew: false,
          isFeatured: false,
          rating: 4.5,
          reviewCount: 10,
        ),
        const Product(
          id: 'p2',
          pid: 'PID-2',
          name: 'Tire 2',
          category: 'tracks',
          categoryName: 'Tracks',
          size: '12-16.5',
          plyRating: '12PR',
          treadDepth: '22mm',
          loadIndex: '135A2',
          maxLoad: '2500 kg',
          maxSpeed: '40 km/h',
          description: 'desc',
          features: [],
          applications: [],
          compatibleEquipment: [],
          specifications: {},
          image: '',
          isNew: false,
          isFeatured: false,
          rating: 4.6,
          reviewCount: 12,
        ),
      ];
      state.replaceBookmarks(['p1', 'p2', 'stale_deleted_product_id']);
      expect(state.bookmarks.length, 3);
      expect(state.visibleBookmarkCount, 2);
    });

    testWidgets('ProductAvailabilityScreen & ProductDetailScreen show Sign In prompt cleanly on 401/403', (tester) async {
      ApiClient().setClientForTesting(MockClient((request) async {
        return http.Response(
          jsonEncode({
            'success': false,
            'error': {'message': 'Invalid access token.'},
          }),
          401,
        );
      }));

      final state = AppState(autoInit: false);
      const product = Product(
        id: 'prod-1',
        pid: 'SKS-S1',
        name: 'SKS S1 Skid Steer Tire',
        category: 'skid_steer',
        categoryName: 'Skid Steer Tires',
        size: '10-16.5',
        plyRating: '10PR',
        treadDepth: '21mm',
        loadIndex: '134A2',
        maxLoad: '2,630 kg',
        maxSpeed: '40 km/h',
        description: 'Heavy-duty skid steer tire.',
        features: [],
        applications: [],
        compatibleEquipment: [],
        specifications: {},
        image: '',
        isNew: false,
        isFeatured: true,
        rating: 4.7,
        reviewCount: 84,
      );

      await tester.pumpWidget(
        ChangeNotifierProvider<AppState>.value(
          value: state,
          child: MaterialApp(
            home: ProductAvailabilityScreen(
              product: product,
              repository: ProductRepository(),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.textContaining('Invalid access token'), findsNothing);
      expect(find.text('Sign In'), findsOneWidget);

      await tester.pumpWidget(
        ChangeNotifierProvider<AppState>.value(
          value: state,
          child: MaterialApp(
            home: ProductDetailScreen(
              product: product,
              repository: ProductRepository(),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.textContaining('Invalid access token'), findsNothing);
      expect(find.text('Partner & Employee Access'), findsOneWidget);
    });
  });
}
