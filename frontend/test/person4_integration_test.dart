import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:camso_mobile/core/api/api_client.dart';
import 'package:camso_mobile/core/auth/auth_service.dart';
import 'package:camso_mobile/core/auth/auth_session.dart';
import 'package:camso_mobile/models/app_role.dart';
import 'package:camso_mobile/repositories/asset_repository.dart';
import 'package:camso_mobile/repositories/content_repository.dart';
import 'package:camso_mobile/repositories/search_repository.dart';
import 'package:camso_mobile/repositories/training_repository.dart';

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
}
