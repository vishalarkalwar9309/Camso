import 'dart:convert';
import 'dart:io';

import 'package:camso_mobile/core/api/api_client.dart';
import 'package:camso_mobile/core/auth/auth_session.dart';
import 'package:camso_mobile/models/app_role.dart';
import 'package:camso_mobile/models/document.dart';
import 'package:camso_mobile/models/notification.dart';
import 'package:camso_mobile/repositories/content_repository.dart';
import 'package:camso_mobile/repositories/document_repository.dart';
import 'package:camso_mobile/screens/dealer_portal_screen.dart';
import 'package:camso_mobile/screens/distributor_portal_screen.dart';
import 'package:camso_mobile/screens/distributor_support_screen.dart';
import 'package:camso_mobile/screens/employee_portal_screen.dart';
import 'package:camso_mobile/screens/support_screen.dart';
import 'package:camso_mobile/services/document_download_service.dart';
import 'package:camso_mobile/services/local_file_helper.dart';
import 'package:camso_mobile/state/app_state.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _PortalHttpClient extends http.BaseClient {
  final Future<http.Response> Function(http.BaseRequest request) handler;
  _PortalHttpClient(this.handler);

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    final res = await handler(request);
    return http.StreamedResponse(
      Stream.value(res.bodyBytes),
      res.statusCode,
      headers: res.headers,
      request: request,
    );
  }
}

class _MemStorage implements LocalDocumentStorage {
  final Map<String, List<int>> _files = {};

  @override
  bool get isSupported => true;

  @override
  Future<String> getDocumentsDirectoryPath() async => '/mem/camso_documents';

  @override
  Future<String> buildFilePath(String filename) async =>
      '/mem/camso_documents/$filename';

  @override
  Future<bool> fileExistsAndNonEmpty(String path) async =>
      (_files[path]?.length ?? 0) > 0;

  @override
  Future<int> getFileSize(String path) async => _files[path]?.length ?? 0;

  @override
  Future<int> writeStreamAtomic(
    String targetPath,
    Stream<List<int>> stream, {
    int? expectedTotalBytes,
    void Function(int receivedBytes, int? totalBytes)? onProgress,
  }) async {
    final bytes = <int>[];
    await for (final chunk in stream) {
      bytes.addAll(chunk);
    }
    _files[targetPath] = bytes;
    return bytes.length;
  }

  @override
  Future<int> writeBytesAtomic(String targetPath, List<int> bytes) async {
    _files[targetPath] = List<int>.from(bytes);
    return bytes.length;
  }

  @override
  Future<void> deleteFile(String path) async => _files.remove(path);
}

class _PortalAppState extends AppState {
  _PortalAppState({
    required AppRole testRole,
    String displayName = 'Portal User',
    String email = 'user@camso.test',
    String? orgName,
    super.initialInitialized = true,
    super.documentDownloadService,
    super.contentRepository,
    super.documentRepository,
  })  : _testRole = testRole,
        _testSession = AuthSession(
          userId: 'u_test',
          displayName: displayName,
          email: email,
          organizationName: orgName,
          role: testRole,
          isGuest: testRole == AppRole.guest,
          accessToken: testRole == AppRole.guest ? null : 'valid_test_token',
        ),
        super(autoInit: false);

  final AppRole _testRole;
  final AuthSession _testSession;

  @override
  AppRole get role => _testRole;

  @override
  AuthSession? get session => _testSession;

  @override
  bool get loggedIn => _testRole != AppRole.guest;

  @override
  String get userDisplayName => _testSession.displayName;

  @override
  String? get userEmail => _testSession.email;

  @override
  String? get organizationName => _testSession.organizationName;
}

http.Response _json(dynamic body, {int status = 200}) {
  return http.Response(
    jsonEncode(body),
    status,
    headers: {'content-type': 'application/json'},
  );
}

const List<Document> _mixedRoleDocs = [
  Document(
    id: 'doc_pub',
    title: 'Public Catalog',
    type: 'Brochure',
    category: 'brochures',
    fileSize: '2.0 MB',
    format: 'PDF',
    date: '2026-10-01',
    version: '1.0',
    description: 'Public catalog',
    productId: null,
    pages: 10,
    language: 'EN',
    isDownloaded: false,
    accessLevel: DocumentAccessLevel.public,
  ),
  Document(
    id: 'doc_dealer_1',
    title: 'Dealer Margin Schedule 2026',
    type: 'Brochure',
    category: 'brochures',
    fileSize: '3.1 MB',
    format: 'PDF',
    date: '2026-10-01',
    version: '1.2',
    description: 'Dealer confidential margins',
    productId: null,
    pages: 14,
    language: 'EN',
    isDownloaded: false,
    accessLevel: DocumentAccessLevel.dealer,
  ),
  Document(
    id: 'doc_dealer_2',
    title: 'Dealer Warranty RMA Protocol',
    type: 'Warranty Document',
    category: 'warranty',
    fileSize: '1.4 MB',
    format: 'PDF',
    date: '2026-10-05',
    version: '2.0',
    description: 'Warranty claims manual for dealers',
    productId: null,
    pages: 20,
    language: 'EN',
    isDownloaded: false,
    accessLevel: DocumentAccessLevel.dealer,
  ),
  Document(
    id: 'doc_dist_1',
    title: 'Distributor Container Allocation Matrix',
    type: 'Technical Bulletin',
    category: 'technical',
    fileSize: '4.5 MB',
    format: 'PDF',
    date: '2026-10-08',
    version: '3.0',
    description: 'Regional supply allocation',
    productId: null,
    pages: 30,
    language: 'EN',
    isDownloaded: false,
    accessLevel: DocumentAccessLevel.distributor,
  ),
  Document(
    id: 'doc_emp_1',
    title: 'CEAT Engineering Compound Standard',
    type: 'Technical Bulletin',
    category: 'technical',
    fileSize: '6.0 MB',
    format: 'PDF',
    date: '2026-10-10',
    version: '4.0',
    description: 'Internal R&D compound spec',
    productId: null,
    pages: 45,
    language: 'EN',
    isDownloaded: false,
    accessLevel: DocumentAccessLevel.employee,
  ),
];

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  tearDown(() {
    ApiClient().resetClient();
  });

  group('Dealer Portal (A, B, F, I)', () {
    testWidgets('Displays dealer info, summaries, strict dealer docs, and supports category filter & download', (tester) async {
      final apiClient = ApiClient();
      apiClient.setClientForTesting(_PortalHttpClient((req) async {
        if (req.url.path == '/api/v1/business/dealer/portal') {
          return _json({
            'success': true,
            'data': {
              'portal': 'DEALER_PORTAL',
              'territory': 'Bavaria South',
              'open_claims': 3,
              'promotions': [
                {
                  'title': 'Q4 Skid Steer Rebate',
                  'description': 'Volume tier incentive for authorized dealers.',
                  'valid_until': '2026-12-31',
                },
              ],
              'authorized_features': ['product_catalog_ordering', 'warranty_registration'],
            },
          });
        }
        if (req.url.path == '/api/v1/business/organization') {
          return _json({
            'success': true,
            'data': {
              'name': 'Alpine Equipment GmbH',
              'code': 'DLR-MUC-01',
              'status': 'APPROVED',
              'city': 'Munich',
              'country': 'Germany',
            },
          });
        }
        if (req.url.path == '/api/v1/documents/doc_dealer_1/download') {
          return _json({
            'success': true,
            'data': {'download_url': 'https://cdn.camso.test/dealer_margin.pdf'},
          });
        }
        return _json({'success': false}, status: 404);
      }));

      final dlService = DocumentDownloadService(
        storage: _MemStorage(),
        httpClientFactory: () => _PortalHttpClient(
          (_) async => http.Response('pdf-bytes', 200,
              headers: {'content-type': 'application/pdf'}),
        ),
      );
      await dlService.init();

      final state = _PortalAppState(
        testRole: AppRole.dealer,
        displayName: 'Klaus Schmidt',
        email: 'klaus@alpine.de',
        orgName: 'Alpine Equipment GmbH',
        contentRepository: ContentRepository(apiClient: apiClient),
        documentRepository: DocumentRepository(apiClient: apiClient),
        documentDownloadService: dlService,
      );
      state.documentItems = List<Document>.from(_mixedRoleDocs);
      state.notificationItems = [
        const AppNotification(
          id: 'n_p1',
          type: 'promotion',
          title: 'Winter Fleet Pricing',
          body: 'Seasonal promo active.',
          date: '2026-11-01',
          isRead: false,
          icon: 'promo',
        ),
      ];

      await tester.pumpWidget(
        ChangeNotifierProvider<AppState>.value(
          value: state,
          child: const MaterialApp(home: DealerPortalScreen()),
        ),
      );
      await tester.pumpAndSettle();

      // Dealer identity & territory summaries
      expect(find.text('Alpine Equipment GmbH'), findsOneWidget);
      expect(find.textContaining('Klaus Schmidt'), findsOneWidget);
      expect(find.text('Territory: Bavaria South'), findsOneWidget);

      final vScroll = find.byType(Scrollable).first;
      await tester.scrollUntilVisible(find.text('Q4 Skid Steer Rebate'), 150,
          scrollable: vScroll);
      await tester.pumpAndSettle();
      expect(find.text('Q4 Skid Steer Rebate'), findsOneWidget);

      await tester.scrollUntilVisible(find.text('3 Open Claims'), 150,
          scrollable: vScroll);
      await tester.pumpAndSettle();
      expect(find.text('3 Open Claims'), findsOneWidget);

      // Strict role document isolation: only dealer docs visible
      await tester.scrollUntilVisible(find.text('Dealer Margin Schedule 2026'), 150,
          scrollable: vScroll);
      await tester.pumpAndSettle();
      expect(find.text('Dealer Margin Schedule 2026'), findsOneWidget);
      await tester.scrollUntilVisible(find.text('Dealer Warranty RMA Protocol'), 150,
          scrollable: vScroll);
      await tester.pumpAndSettle();
      expect(find.text('Dealer Warranty RMA Protocol'), findsOneWidget);
      expect(find.text('Distributor Container Allocation Matrix'), findsNothing);
      expect(find.text('CEAT Engineering Compound Standard'), findsNothing);

      // Category filtering inside Dealer Documents
      await tester.scrollUntilVisible(find.text('Warranty'), -150,
          scrollable: vScroll);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Warranty'));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(find.text('Dealer Warranty RMA Protocol'), 150,
          scrollable: vScroll);
      expect(find.text('Dealer Warranty RMA Protocol'), findsOneWidget);
      expect(find.text('Dealer Margin Schedule 2026'), findsNothing);

      // Switch back to All and download doc_dealer_1
      await tester.scrollUntilVisible(find.text('All'), -150, scrollable: vScroll);
      await tester.pumpAndSettle();
      await tester.tap(find.text('All'));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(find.byTooltip('Download document').first, 150,
          scrollable: vScroll);
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Download document').first);
      await tester.pumpAndSettle();
      expect(dlService.isDownloaded('doc_dealer_1'), isTrue);
    });

    testWidgets('Handles role loading without flashing unauthorized view, and rejects wrong role', (tester) async {
      final loadingState = _PortalAppState(
        testRole: AppRole.guest,
        initialInitialized: false,
      );

      await tester.pumpWidget(
        ChangeNotifierProvider<AppState>.value(
          value: loadingState,
          child: const MaterialApp(home: DealerPortalScreen()),
        ),
      );
      await tester.pump();
      expect(find.text('Verifying account access...'), findsOneWidget);
      expect(find.text('Dealer Authorization Required'), findsNothing);

      // Once initialized as Distributor -> unauthorized view
      final distState = _PortalAppState(
        testRole: AppRole.distributor,
        initialInitialized: true,
      );
      await tester.pumpWidget(
        ChangeNotifierProvider<AppState>.value(
          value: distState,
          child: const MaterialApp(home: DealerPortalScreen()),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Dealer Authorization Required'), findsOneWidget);
    });

    testWidgets('Shows error state with retry when portal request fails, and honest empty claims when omitted', (tester) async {
      final apiClient = ApiClient();
      bool failPortal = true;
      apiClient.setClientForTesting(_PortalHttpClient((req) async {
        if (req.url.path == '/api/v1/business/dealer/portal') {
          if (failPortal) {
            throw const SocketException('Network down');
          }
          return _json({
            'success': true,
            'data': {
              'portal': 'DEALER_PORTAL',
              'authorized_features': [],
            },
          });
        }
        return _json({'success': true, 'data': {}});
      }));

      final state = _PortalAppState(
        testRole: AppRole.dealer,
        contentRepository: ContentRepository(apiClient: apiClient),
      );
      state.notificationItems = [];

      await tester.pumpWidget(
        ChangeNotifierProvider<AppState>.value(
          value: state,
          child: const MaterialApp(home: DealerPortalScreen()),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Retry'), findsOneWidget);

      failPortal = false;
      await tester.tap(find.text('Retry'));
      await tester.pumpAndSettle();

      expect(find.text('No claims summary returned by the portal service.'),
          findsOneWidget);
      expect(find.text('No active promotions or announcements'), findsOneWidget);
    });
  });

  group('Distributor Portal & Distributor Network (C, D, E, F)', () {
    testWidgets('DistributorPortalScreen isolates distributor docs and navigates to Distributor Network & Detail', (tester) async {
      final apiClient = ApiClient();
      apiClient.setClientForTesting(_PortalHttpClient((req) async {
        if (req.url.path == '/api/v1/business/distributor/portal') {
          return _json({
            'success': true,
            'data': {
              'portal': 'DISTRIBUTOR_PORTAL',
              'territory': 'Western Europe Hub',
              'authorized_features': ['dealer_network_allocation', 'regional_quotas'],
            },
          });
        }
        if (req.url.path == '/api/v1/business/organization') {
          return _json({
            'success': true,
            'data': {
              'name': 'EuroHub Distribution SAS',
              'code': 'DIST-PAR-02',
              'status': 'APPROVED',
              'city': 'Paris',
              'country': 'France',
              'members': [
                {'id': 'm1', 'display_name': 'Marc Dubois'},
              ],
            },
          });
        }
        if (req.url.path == '/api/v1/dealers/locator') {
          return _json({
            'success': true,
            'data': [
              {
                'id': 'dist_eu_1',
                'type': 'REGIONAL DISTRIBUTOR',
                'name': 'NordTrack Distribution GmbH',
                'address': 'Hafenweg 10',
                'city': 'Hamburg',
                'country': 'Germany',
                'region': 'Northern Europe',
                'phone': '+49 40 123456',
                'email': 'nord@camso.test',
              },
            ],
          });
        }
        return _json({'success': false}, status: 404);
      }));

      final state = _PortalAppState(
        testRole: AppRole.distributor,
        displayName: 'Marc Dubois',
        email: 'marc@eurohub.fr',
        orgName: 'EuroHub Distribution SAS',
        contentRepository: ContentRepository(apiClient: apiClient),
      );
      state.documentItems = List<Document>.from(_mixedRoleDocs);

      await tester.pumpWidget(
        ChangeNotifierProvider<AppState>.value(
          value: state,
          child: const MaterialApp(home: DistributorPortalScreen()),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('EuroHub Distribution SAS'), findsOneWidget);
      expect(find.text('Territory: Western Europe Hub'), findsOneWidget);

      final vScroll = find.byType(Scrollable).first;
      await tester.scrollUntilVisible(find.text('NordTrack Distribution GmbH'), 180,
          scrollable: vScroll);
      await tester.pumpAndSettle();
      expect(find.text('NordTrack Distribution GmbH'), findsOneWidget);

      // Strict role document isolation
      await tester.scrollUntilVisible(
          find.text('Distributor Container Allocation Matrix'), 180,
          scrollable: vScroll);
      await tester.pumpAndSettle();
      expect(find.text('Distributor Container Allocation Matrix'), findsOneWidget);
      expect(find.text('Dealer Margin Schedule 2026'), findsNothing);
      expect(find.text('CEAT Engineering Compound Standard'), findsNothing);

      // Navigate to Distributor Network screen and into Detail screen
      await tester.scrollUntilVisible(find.text('View All'), -180,
          scrollable: vScroll);
      await tester.pumpAndSettle();
      await tester.tap(find.text('View All'));
      await tester.pumpAndSettle();
      expect(find.text('DISTRIBUTOR NETWORK'), findsOneWidget);
      expect(find.text('NordTrack Distribution GmbH'), findsOneWidget);

      await tester.tap(find.text('NordTrack Distribution GmbH'));
      await tester.pumpAndSettle();
      expect(find.text('DISTRIBUTOR DETAILS'), findsOneWidget);
      expect(find.text('+49 40 123456'), findsOneWidget);
      expect(find.text('nord@camso.test'), findsOneWidget);
    });

    testWidgets('DistributorSupportScreen handles empty API response without fabricating mock distributors', (tester) async {
      final apiClient = ApiClient();
      apiClient.setClientForTesting(_PortalHttpClient((_) async {
        return _json({'success': true, 'data': []});
      }));

      final state = _PortalAppState(
        testRole: AppRole.distributor,
        contentRepository: ContentRepository(apiClient: apiClient),
      );

      await tester.pumpWidget(
        ChangeNotifierProvider<AppState>.value(
          value: state,
          child: const MaterialApp(home: DistributorSupportScreen()),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('No distributor network records available'),
          findsOneWidget);
      expect(find.textContaining('CEAT Specialty Tires'), findsNothing);
    });
  });

  group('Employee Portal & Role-Based Navigation (G, H, I)', () {
    testWidgets('EmployeePortalScreen loads CMS contacts & employee documents without hardcoded fake contacts', (tester) async {
      final apiClient = ApiClient();
      apiClient.setClientForTesting(_PortalHttpClient((req) async {
        if (req.url.path == '/api/v1/business/employee/portal') {
          return _json({
            'success': true,
            'data': {
              'engineering_contacts': [
                {
                  'name': 'Field Engineering Desk EU',
                  'role': 'Application Engineering',
                  'email': 'eng-eu@camso.test',
                  'phone': '+49 89 0000 1111',
                },
              ],
              'resources': [
                {
                  'title': 'Track Compound Test Protocol',
                  'description': 'Official lab procedure',
                  'category': 'R&D',
                },
              ],
            },
          });
        }
        return _json({'success': false}, status: 404);
      }));

      final state = _PortalAppState(
        testRole: AppRole.employee,
        displayName: 'Jean Schmidt',
        email: 'jean@ceat.com',
        orgName: 'CEAT Specialty Tyres Ltd.',
        contentRepository: ContentRepository(apiClient: apiClient),
      );
      state.documentItems = List<Document>.from(_mixedRoleDocs);

      await tester.pumpWidget(
        ChangeNotifierProvider<AppState>.value(
          value: state,
          child: const MaterialApp(home: EmployeePortalScreen()),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Welcome, Jean Schmidt'), findsOneWidget);
      // Old hardcoded fake contacts must never appear
      expect(find.textContaining('Dr. Ramesh Patel'), findsNothing);
      expect(find.textContaining('Stefan Meier'), findsNothing);

      final vScroll = find.byType(Scrollable).first;
      // Strict employee document isolation
      await tester.scrollUntilVisible(
          find.text('CEAT Engineering Compound Standard'), 150,
          scrollable: vScroll);
      await tester.pumpAndSettle();
      expect(find.text('CEAT Engineering Compound Standard'), findsOneWidget);
      expect(find.text('Dealer Margin Schedule 2026'), findsNothing);
      expect(find.text('Distributor Container Allocation Matrix'), findsNothing);

      // Actual CMS contacts & resources appear
      await tester.scrollUntilVisible(find.text('Field Engineering Desk EU'), 150,
          scrollable: vScroll);
      await tester.pumpAndSettle();
      expect(find.text('Field Engineering Desk EU'), findsOneWidget);

      await tester.scrollUntilVisible(
          find.text('Track Compound Test Protocol'), 150,
          scrollable: vScroll);
      await tester.pumpAndSettle();
      expect(find.text('Track Compound Test Protocol'), findsOneWidget);
    });

    testWidgets('EmployeePortalScreen shows explicit empty state when CMS contacts are absent', (tester) async {
      final apiClient = ApiClient();
      apiClient.setClientForTesting(
          _PortalHttpClient((_) async => _json({'success': false}, status: 404)));

      final state = _PortalAppState(
        testRole: AppRole.employee,
        contentRepository: ContentRepository(apiClient: apiClient),
      );
      state.documentItems = [];

      await tester.pumpWidget(
        ChangeNotifierProvider<AppState>.value(
          value: state,
          child: const MaterialApp(home: EmployeePortalScreen()),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('No internal employee documents available'),
          findsOneWidget);
      await tester.ensureVisible(
          find.text('Engineering directory contacts unavailable'));
      expect(find.text('Engineering directory contacts unavailable'),
          findsOneWidget);
    });

    testWidgets('SupportScreen enforces role-based navigation visibility and suppresses role cards while loading', (tester) async {
      // 1) Role loading hides role portals
      final loadingState = _PortalAppState(
        testRole: AppRole.dealer,
        initialInitialized: false,
      );
      await tester.pumpWidget(
        ChangeNotifierProvider<AppState>.value(
          value: loadingState,
          child: const MaterialApp(home: SupportScreen()),
        ),
      );
      await tester.pump();
      expect(find.text('ROLE-SPECIFIC RESOURCES'), findsNothing);
      expect(find.text('Dealer Portal'), findsNothing);

      // 2) Guest sees public features only, not Dealer/Distributor/Employee/OEM portals
      final guestState = _PortalAppState(
        testRole: AppRole.guest,
        initialInitialized: true,
      );
      await tester.pumpWidget(
        ChangeNotifierProvider<AppState>.value(
          key: const ValueKey('guest_support'),
          value: guestState,
          child: const MaterialApp(home: SupportScreen()),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Dealer Locator'), findsOneWidget);
      expect(find.text('Employee Portal'), findsNothing);
      expect(find.text('OEM Partner'), findsNothing);
      expect(find.text('Authorized Dealer Portal'), findsNothing);

      // 3) Dealer sees Authorized Dealer Portal only, not Employee or Distributor portals
      final dealerState = _PortalAppState(
        testRole: AppRole.dealer,
        initialInitialized: true,
      );
      await tester.pumpWidget(
        ChangeNotifierProvider<AppState>.value(
          key: const ValueKey('dealer_support'),
          value: dealerState,
          child: const MaterialApp(home: SupportScreen()),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Authorized Dealer Portal'), findsOneWidget);
      expect(find.text('Regional Distributor Portal'), findsNothing);
      expect(find.text('Employee Resources'), findsNothing);
    });

    testWidgets('DealerPortalScreen and DistributorPortalScreen fetch dedicated role document & network endpoints', (tester) async {
      final apiClient = ApiClient();
      apiClient.setClientForTesting(_PortalHttpClient((req) async {
        if (req.url.path == '/api/v1/business/dealer/portal') {
          return _json({
            'success': true,
            'data': {'portal': 'DEALER_PORTAL', 'authorized_features': []},
          });
        }
        if (req.url.path == '/api/v1/business/dealer/documents') {
          return _json({
            'success': true,
            'data': [
              {
                'id': 'doc_live_dealer',
                'title': 'Live Dealer Commercial Schedule',
                'document_type': 'BROCHURE',
                'access_level': 'DEALER',
                'format': 'PDF',
              },
            ],
          });
        }
        if (req.url.path == '/api/v1/business/distributor/portal') {
          return _json({
            'success': true,
            'data': {'portal': 'DISTRIBUTOR_PORTAL', 'authorized_features': []},
          });
        }
        if (req.url.path == '/api/v1/business/distributor/documents') {
          return _json({
            'success': true,
            'data': [
              {
                'id': 'doc_live_dist',
                'title': 'Live Distributor Allocation Guide',
                'document_type': 'GUIDE',
                'access_level': 'DISTRIBUTOR',
                'format': 'PDF',
              },
            ],
          });
        }
        if (req.url.path == '/api/v1/business/distributor/network') {
          return _json({
            'success': true,
            'data': [
              {
                'id': 'net_eu_1',
                'name': 'Live Benelux Hub',
                'city': 'Rotterdam',
                'country': 'NL',
              },
            ],
          });
        }
        return _json({'success': false}, status: 404);
      }));

      final dealerState = _PortalAppState(
        testRole: AppRole.dealer,
        contentRepository: ContentRepository(apiClient: apiClient),
      );
      await tester.pumpWidget(
        ChangeNotifierProvider<AppState>.value(
          value: dealerState,
          child: const MaterialApp(home: DealerPortalScreen()),
        ),
      );
      await tester.pumpAndSettle();
      final dealerScroll = find.byType(Scrollable).first;
      await tester.scrollUntilVisible(
          find.text('Live Dealer Commercial Schedule'), 160,
          scrollable: dealerScroll);
      expect(find.text('Live Dealer Commercial Schedule'), findsOneWidget);

      final distState = _PortalAppState(
        testRole: AppRole.distributor,
        contentRepository: ContentRepository(apiClient: apiClient),
      );
      await tester.pumpWidget(
        ChangeNotifierProvider<AppState>.value(
          value: distState,
          child: const MaterialApp(home: DistributorPortalScreen()),
        ),
      );
      await tester.pumpAndSettle();
      final distScroll = find.byType(Scrollable).first;
      await tester.scrollUntilVisible(find.text('Live Benelux Hub'), 160,
          scrollable: distScroll);
      expect(find.text('Live Benelux Hub'), findsOneWidget);
      await tester.scrollUntilVisible(
          find.text('Live Distributor Allocation Guide'), 160,
          scrollable: distScroll);
      expect(find.text('Live Distributor Allocation Guide'), findsOneWidget);
    });
  });
}
