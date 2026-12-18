import 'dart:async';
import 'dart:convert';

import 'package:camso_mobile/components/regional_csr_card.dart';
import 'package:camso_mobile/core/api/api_client.dart';
import 'package:camso_mobile/core/auth/auth_session.dart';
import 'package:camso_mobile/models/app_role.dart';
import 'package:camso_mobile/repositories/content_repository.dart';
import 'package:camso_mobile/repositories/document_repository.dart';
import 'package:camso_mobile/screens/contact_support_screen.dart';
import 'package:camso_mobile/screens/dealer_support_screen.dart';
import 'package:camso_mobile/screens/faq_screen.dart';
import 'package:camso_mobile/screens/feedback_success_screen.dart';
import 'package:camso_mobile/screens/testimonials_screen.dart';
import 'package:camso_mobile/screens/voc_feedback_screen.dart';
import 'package:camso_mobile/services/contact_launcher_service.dart';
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
  @override
  bool get isSupported => true;

  @override
  Future<String> getDocumentsDirectoryPath() async => '/mem/camso_docs';

  @override
  Future<String> buildFilePath(String filename) async =>
      '/mem/camso_docs/$filename';

  @override
  Future<bool> fileExistsAndNonEmpty(String path) async => false;

  @override
  Future<int> getFileSize(String path) async => 0;

  @override
  Future<int> writeStreamAtomic(
    String targetPath,
    Stream<List<int>> stream, {
    int? expectedTotalBytes,
    void Function(int receivedBytes, int? totalBytes)? onProgress,
  }) async =>
      0;

  @override
  Future<int> writeBytesAtomic(String targetPath, List<int> bytes) async =>
      bytes.length;

  @override
  Future<void> deleteFile(String path) async {}
}

class _NoopPlatformActions implements DocumentPlatformActions {
  @override
  Future<OpenLocalFileOutcome> openLocalFile(String path, {String? mimeType}) async =>
      const OpenLocalFileOutcome(success: true, message: 'ok');

  @override
  Future<bool> openRemoteUrl(Uri uri) async => true;

  @override
  Future<ShareDocumentOutcome> shareLocalFile(
    String path, {
    required String title,
    String? mimeType,
  }) async =>
      const ShareDocumentOutcome(success: true, message: 'ok');

  @override
  Future<ShareDocumentOutcome> shareLink(String url, {required String title}) async =>
      const ShareDocumentOutcome(success: true, message: 'ok');
}

class _SupportTestAppState extends AppState {
  final AppRole _role;
  final AuthSession? _authSession;

  _SupportTestAppState({
    required AppRole role,
    AuthSession? session,
    required super.contentRepository,
    required super.documentRepository,
    required super.documentDownloadService,
  })  : _role = role,
        _authSession = session,
        super(autoInit: false);

  @override
  AppRole get role => _role;

  @override
  AuthSession? get session => _authSession;

  @override
  bool get loggedIn => _role != AppRole.guest && _authSession != null;
}

http.StreamedResponse _jsonStreamed(
  dynamic body, {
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
    bool signedIn = true,
  }) async {
    final downloadService = DocumentDownloadService(
      storage: _MemoryLocalStorage(),
      platformActions: _NoopPlatformActions(),
    );
    await downloadService.init();

    return _SupportTestAppState(
      role: signedIn ? AppRole.dealer : AppRole.guest,
      session: signedIn
          ? const AuthSession(
              userId: 'u_sup',
              email: 'support@camso.test',
              displayName: 'Support Tester',
              role: AppRole.dealer,
            )
          : AuthSession.guest(),
      contentRepository: ContentRepository(apiClient: apiClient),
      documentRepository: DocumentRepository(apiClient: apiClient),
      documentDownloadService: downloadService,
    );
  }

  group('ContactLauncherService Unit Tests (B, C, Missing & Failure)', () {
    test('Builds valid tel: and mailto: URIs and handles missing inputs & launch failure', () async {
      final launchedUris = <Uri>[];
      var shouldSucceed = true;

      final launcher = ContactLauncherService(
        urlLauncher: (uri) async {
          launchedUris.add(uri);
          return shouldSucceed;
        },
      );

      final missingPhone = await launcher.launchPhone('  ');
      expect(missingPhone.success, isFalse);
      expect(missingPhone.message, contains('unavailable'));

      final missingEmail = await launcher.launchEmail('');
      expect(missingEmail.success, isFalse);

      final phoneOk = await launcher.launchPhone('+1 800 265 0623');
      expect(phoneOk.success, isTrue);
      expect(launchedUris.last.scheme, 'tel');
      expect(launchedUris.last.path, '+18002650623');

      final emailOk = await launcher.launchEmail(
        'techsupport@camso.co',
        subject: 'Help',
      );
      expect(emailOk.success, isTrue);
      expect(launchedUris.last.scheme, 'mailto');
      expect(launchedUris.last.path, 'techsupport@camso.co');

      shouldSucceed = false;
      final failedLaunch = await launcher.launchPhone('+1 800 265 0623');
      expect(failedLaunch.success, isFalse);
      expect(failedLaunch.message, contains('Could not open the phone application'));
    });
  });

  group('ContactSupportScreen, Regional CSR & DealerSupportScreen (A–F)', () {
    testWidgets('Displays Geo-Based CSR card, executes tel:/mailto: actions, handles launch failure & missing CSR', (tester) async {
      final launched = <Uri>[];
      var allowLaunch = true;
      final launcher = ContactLauncherService(
        urlLauncher: (uri) async {
          launched.add(uri);
          return allowLaunch;
        },
      );

      final apiClient = ApiClient();
      apiClient.setClientForTesting(_TestHttpClient((req) async {
        if (req.url.path == '/api/v1/dealers/csr-contact') {
          final country = req.url.queryParameters['country'];
          if (country == 'DE') {
            return _jsonStreamed({
              'success': true,
              'data': {
                'id': 'csr_de',
                'name': 'Lukas Weber',
                'designation': 'Regional CSR Manager',
                'city': 'Munich',
                'country': 'Germany',
                'phone': '+49 89 5550 123',
                'email': 'lukas.weber@camso.co',
              },
            });
          }
          return _jsonStreamed({'message': 'Not found'}, status: 404);
        }
        return _jsonStreamed({'message': 'Not found'}, status: 404);
      }));

      final appState = await createAppState(apiClient: apiClient);

      await tester.pumpWidget(
        ChangeNotifierProvider<AppState>.value(
          value: appState,
          child: MaterialApp(
            home: ContactSupportScreen(
              contentRepository: ContentRepository(apiClient: apiClient),
              launcherService: launcher,
              initialCountry: 'DE',
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Regional CSR displayed
      expect(find.byType(RegionalCsrCard), findsOneWidget);
      expect(find.text('Regional CSR (DE)'), findsOneWidget);
      expect(find.text('Lukas Weber'), findsOneWidget);
      expect(find.text('Regional CSR Manager'), findsOneWidget);
      expect(find.text('Munich, Germany'), findsOneWidget);

      // Call CSR & Email CSR
      await tester.tap(find.text('Call CSR'));
      await tester.pumpAndSettle();
      expect(launched.last.scheme, 'tel');
      expect(launched.last.path, '+49895550123');

      await tester.tap(find.text('Email CSR'));
      await tester.pumpAndSettle();
      expect(launched.last.scheme, 'mailto');
      expect(launched.last.path, 'lukas.weber@camso.co');

      // Standard support card Call & launch failure feedback
      allowLaunch = false;
      await tester.drag(find.byType(ListView), const Offset(0, -180));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Call').first);
      await tester.pumpAndSettle();
      expect(
        find.textContaining('Could not open the phone application'),
        findsOneWidget,
      );

      // Country switch -> missing CSR fallback message
      await tester.drag(find.byType(ListView), const Offset(0, 180));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Change'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'XX');
      await tester.tap(find.text('Lookup CSR'));
      await tester.pumpAndSettle();

      expect(
        find.text('No dedicated regional CSR is configured for XX.'),
        findsOneWidget,
      );
    });

    testWidgets('DealerSupportScreen integrates Regional CSR card without duplicating CSR entry', (tester) async {
      await tester.binding.setSurfaceSize(const Size(1080, 2200));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final launched = <Uri>[];
      final launcher = ContactLauncherService(
        urlLauncher: (uri) async {
          launched.add(uri);
          return true;
        },
      );

      final apiClient = ApiClient();
      apiClient.setClientForTesting(_TestHttpClient((req) async {
        if (req.url.path == '/api/v1/dealers/csr-contact') {
          return _jsonStreamed({
            'success': true,
            'data': {
              'id': 'd001',
              'name': 'Alpine Equipment GmbH',
              'designation': 'Regional CSR Hub',
              'city': 'Munich',
              'country': 'Germany',
              'phone': '+49 89 1234 5678',
              'email': 'munich@camso.co',
            },
          });
        }
        if (req.url.path == '/api/v1/dealers/locator') {
          return _jsonStreamed({'success': true, 'data': []});
        }
        return _jsonStreamed({'message': 'Not found'}, status: 404);
      }));

      final appState = await createAppState(apiClient: apiClient);

      await tester.pumpWidget(
        ChangeNotifierProvider<AppState>.value(
          value: appState,
          child: MaterialApp(
            home: DealerSupportScreen(
              contentRepository: ContentRepository(apiClient: apiClient),
              launcherService: launcher,
              initialCountry: 'DE',
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(RegionalCsrCard), findsOneWidget);
      // Alpine Equipment GmbH appears ONCE (inside RegionalCsrCard, not duplicated in list)
      expect(find.text('Alpine Equipment GmbH'), findsOneWidget);

      await tester.tap(find.text('Call CSR'));
      await tester.pumpAndSettle();
      expect(launched.last.scheme, 'tel');
    });
  });

  group('FAQs, Testimonials & VOC Feedback Tests (G, H, I)', () {
    testWidgets('FAQScreen expands/collapses items and handles empty list', (tester) async {
      final apiClient = ApiClient();
      var emptyFaqs = false;
      apiClient.setClientForTesting(_TestHttpClient((req) async {
        if (req.url.path == '/api/v1/faqs') {
          if (emptyFaqs) {
            return _jsonStreamed({'success': true, 'data': []});
          }
          return _jsonStreamed({
            'success': true,
            'data': [
              {
                'id': 'faq_1',
                'category': 'Technical',
                'question': 'How often should track tension be inspected?',
                'answer': 'Inspect track tension every 50 operating hours.',
              },
            ],
          });
        }
        return _jsonStreamed({'success': true, 'data': []});
      }));

      final appState = await createAppState(apiClient: apiClient);

      await tester.pumpWidget(
        ChangeNotifierProvider<AppState>.value(
          value: appState,
          child: const MaterialApp(home: FAQScreen()),
        ),
      );
      await tester.pumpAndSettle();

      expect(
        find.text('How often should track tension be inspected?'),
        findsOneWidget,
      );
      expect(
        tester.widget<AnimatedCrossFade>(find.byType(AnimatedCrossFade)).crossFadeState,
        CrossFadeState.showFirst,
      );

      // Expand & collapse
      await tester.tap(find.text('How often should track tension be inspected?'));
      await tester.pumpAndSettle();
      expect(
        tester.widget<AnimatedCrossFade>(find.byType(AnimatedCrossFade)).crossFadeState,
        CrossFadeState.showSecond,
      );

      await tester.tap(find.text('How often should track tension be inspected?'));
      await tester.pumpAndSettle();
      expect(
        tester.widget<AnimatedCrossFade>(find.byType(AnimatedCrossFade)).crossFadeState,
        CrossFadeState.showFirst,
      );

      // Empty FAQ state
      emptyFaqs = true;
      await tester.pumpWidget(
        ChangeNotifierProvider<AppState>.value(
          value: appState,
          child: const MaterialApp(home: FAQScreen(key: ValueKey('empty_faq'))),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('No questions found'), findsOneWidget);
    });

    testWidgets('TestimonialsScreen renders stories and handles empty list', (tester) async {
      final apiClient = ApiClient();
      var emptyStories = false;
      apiClient.setClientForTesting(_TestHttpClient((req) async {
        if (req.url.path == '/api/v1/testimonials') {
          if (emptyStories) {
            return _jsonStreamed({'success': true, 'data': []});
          }
          return _jsonStreamed({
            'success': true,
            'data': [
              {
                'id': 'tst_1',
                'title': 'Fleet Longevity with CTL 400',
                'story_type': 'Customer Story',
                'author_name': 'Keller Earthmoving',
                'summary': 'Over 1,800 hours in rocky quarry conditions.',
                'content': 'Full field test breakdown.',
              },
            ],
          });
        }
        return _jsonStreamed({'success': true, 'data': []});
      }));

      final appState = await createAppState(apiClient: apiClient);

      await tester.pumpWidget(
        ChangeNotifierProvider<AppState>.value(
          value: appState,
          child: const MaterialApp(home: TestimonialsScreen()),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Fleet Longevity with CTL 400'), findsOneWidget);

      emptyStories = true;
      await tester.pumpWidget(
        ChangeNotifierProvider<AppState>.value(
          value: appState,
          child: const MaterialApp(
            home: TestimonialsScreen(key: ValueKey('empty_stories')),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('No stories found'), findsOneWidget);
    });

    testWidgets('VOCFeedbackScreen validates fields, preserves text on 404/error, and submits Product/Service/Pricing feedback', (tester) async {
      final apiClient = ApiClient();
      var returnUnavailable = true;
      String? capturedBucket;

      apiClient.setClientForTesting(_TestHttpClient((req) async {
        if (req.url.path == '/api/v1/feedback') {
          if (returnUnavailable) {
            return _jsonStreamed({'message': 'Not found'}, status: 404);
          }
          if (req is http.Request) {
            final decoded = jsonDecode(req.body) as Map<String, dynamic>;
            capturedBucket = decoded['bucket']?.toString();
          }
          return _jsonStreamed({'success': true, 'data': {'id': 'fb_1'}});
        }
        return _jsonStreamed({'success': true, 'data': []});
      }));

      final appState = await createAppState(apiClient: apiClient, signedIn: true);

      await tester.pumpWidget(
        ChangeNotifierProvider<AppState>.value(
          value: appState,
          child: MaterialApp(
            home: VOCFeedbackScreen(
              contentRepository: ContentRepository(apiClient: apiClient),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Verify 3 VOC categories present
      expect(find.text('Product Feedback'), findsOneWidget);
      expect(find.text('Service Feedback'), findsOneWidget);
      expect(find.text('Pricing Feedback'), findsOneWidget);

      // Empty submit -> category validation
      await tester.ensureVisible(find.text('SUBMIT FEEDBACK'));
      await tester.tap(find.text('SUBMIT FEEDBACK'));
      await tester.pumpAndSettle();
      expect(find.text('Please select a feedback category.'), findsOneWidget);

      // Select Pricing Feedback & 4 stars & enter message
      await tester.ensureVisible(find.text('Pricing Feedback'));
      await tester.tap(find.text('Pricing Feedback'));
      await tester.pumpAndSettle();

      await tester.ensureVisible(find.byIcon(Icons.star_border).at(3));
      await tester.tap(find.byIcon(Icons.star_border).at(3));
      await tester.pumpAndSettle();

      const feedbackText = 'Regional dealer pricing tier sheet was clear.';
      await tester.ensureVisible(find.byType(TextField));
      await tester.enterText(find.byType(TextField), feedbackText);
      await tester.pumpAndSettle();

      // Unavailable 404 -> error shown and typed message preserved
      await tester.ensureVisible(find.text('SUBMIT FEEDBACK'));
      await tester.tap(find.text('SUBMIT FEEDBACK'));
      await tester.pumpAndSettle();
      expect(
        find.textContaining('Feedback submission service is currently unavailable.'),
        findsOneWidget,
      );
      expect(find.text(feedbackText), findsOneWidget);

      // Retry when backend available -> navigates to FeedbackSuccessScreen
      returnUnavailable = false;
      await tester.ensureVisible(find.text('SUBMIT FEEDBACK'));
      await tester.tap(find.text('SUBMIT FEEDBACK'));
      await tester.pumpAndSettle();

      expect(capturedBucket, 'PRICING');
      expect(find.byType(FeedbackSuccessScreen), findsOneWidget);
    });
  });
}
