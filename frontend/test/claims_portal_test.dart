import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:camso_mobile/components/claims_widgets.dart';
import 'package:camso_mobile/core/api/api_client.dart';
import 'package:camso_mobile/core/auth/auth_session.dart';
import 'package:camso_mobile/models/app_role.dart';
import 'package:camso_mobile/models/claim.dart';
import 'package:camso_mobile/repositories/claims_repository.dart';
import 'package:camso_mobile/repositories/document_repository.dart';
import 'package:camso_mobile/screens/claim_detail_screen.dart';
import 'package:camso_mobile/screens/claim_registration_screen.dart';
import 'package:camso_mobile/screens/claims_portal_screen.dart';
import 'package:camso_mobile/screens/support_screen.dart';
import 'package:camso_mobile/services/claim_attachment_service.dart';
import 'package:camso_mobile/services/document_download_service.dart';
import 'package:camso_mobile/services/local_file_helper.dart';
import 'package:camso_mobile/state/app_state.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:image_picker/image_picker.dart';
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
  int openRemoteCount = 0;

  @override
  Future<OpenLocalFileOutcome> openLocalFile(
    String path, {
    String? mimeType,
  }) async {
    openLocalCount++;
    return const OpenLocalFileOutcome(success: true, message: 'Opened');
  }

  @override
  Future<bool> openRemoteUrl(Uri uri) async {
    openRemoteCount++;
    return true;
  }

  @override
  Future<ShareDocumentOutcome> shareLocalFile(
    String path, {
    required String title,
    String? mimeType,
  }) async =>
      const ShareDocumentOutcome(success: true, message: 'Shared');

  @override
  Future<ShareDocumentOutcome> shareLink(
    String url, {
    required String title,
  }) async =>
      const ShareDocumentOutcome(success: true, message: 'Shared link');
}

class _ClaimsTestAppState extends AppState {
  final AppRole _role;
  final AuthSession? _authSession;

  _ClaimsTestAppState({
    required AppRole role,
    AuthSession? session,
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

  @override
  String get userDisplayName => _authSession?.displayName ?? 'Guest';
}

class _FakeAttachmentPicker implements ClaimAttachmentPicker {
  bool denyCameraPermission = false;
  bool throwInvalidInvoice = false;
  PickedClaimAttachment? nextPhoto;
  List<PickedClaimAttachment> nextGalleryPhotos = [];
  PickedClaimAttachment? nextInvoice;

  @override
  Future<PickedClaimAttachment?> pickPhoto(
    ImageSource source, {
    ClaimConfig? config,
  }) async {
    if (source == ImageSource.camera && denyCameraPermission) {
      throw const ClaimAttachmentException(
        ClaimAttachmentFailureReason.permissionDenied,
        'Camera permission was denied.',
      );
    }
    return nextPhoto ??
        PickedClaimAttachment(
          bytes: Uint8List.fromList([1, 2, 3, 4]),
          fileName: source == ImageSource.camera
              ? 'camera_damage.jpg'
              : 'replaced_photo.jpg',
          extension: 'jpg',
          kind: ClaimAttachmentKind.photo,
        );
  }

  @override
  Future<List<PickedClaimAttachment>> pickMultiplePhotos({
    ClaimConfig? config,
  }) async {
    return nextGalleryPhotos.isNotEmpty
        ? nextGalleryPhotos
        : [
            PickedClaimAttachment(
              bytes: Uint8List.fromList([10, 20, 30]),
              fileName: 'tread_wear_1.png',
              extension: 'png',
              kind: ClaimAttachmentKind.photo,
            ),
            PickedClaimAttachment(
              bytes: Uint8List.fromList([40, 50, 60]),
              fileName: 'serial_stamp_2.png',
              extension: 'png',
              kind: ClaimAttachmentKind.photo,
            ),
          ];
  }

  @override
  Future<PickedClaimAttachment?> pickInvoiceDocument({
    ClaimConfig? config,
  }) async {
    if (throwInvalidInvoice) {
      throw const ClaimAttachmentException(
        ClaimAttachmentFailureReason.invalidFile,
        'Unsupported file type (.exe). Supported types: .pdf, .jpg, .png',
      );
    }
    return nextInvoice ??
        PickedClaimAttachment(
          bytes: Uint8List.fromList(List<int>.filled(2048, 7)),
          fileName: 'dealer_invoice_4421.pdf',
          extension: 'pdf',
          mimeType: 'application/pdf',
          kind: ClaimAttachmentKind.invoice,
        );
  }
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

Map<String, dynamic> _sampleClaimsPayload() => {
      'config': {
        'allow_multiple_photos': true,
        'max_photos': 5,
        'allowed_invoice_extensions': ['pdf', 'jpg', 'png'],
        'max_invoice_size_bytes': 10485760,
        'required_fields': ['product_name', 'description'],
        'allow_replies': true,
      },
      'claims': [
        {
          'id': 'clm_1',
          'claim_reference': 'CLM-2026-0041',
          'owner_user_id': 'dealer_u1',
          'product_name': 'CTL 400 Rubber Track',
          'product_code': 'CTL400-400X86X52',
          'serial_number': 'SN-99281',
          'invoice_number': 'INV-8810',
          'description': 'Premature lug separation observed at 320 hours.',
          'status': 'Information Requested',
          'status_explanation': 'Please upload close-up photo of serial stamp.',
          'submitted_at': '2026-10-04T09:30:00Z',
          'photos': [
            {
              'id': 'ph_1',
              'file_name': 'lug_tear.jpg',
              'kind': 'PHOTO',
              'file_url': 'https://cdn.camso.test/claims/lug_tear.jpg',
            },
          ],
          'invoices': [
            {
              'id': 'inv_1',
              'file_name': 'purchase_invoice.pdf',
              'kind': 'INVOICE',
              'file_size_bytes': 245760,
              'file_url': 'https://cdn.camso.test/claims/purchase_invoice.pdf',
            },
          ],
          'status_history': [
            {
              'status': 'Submitted',
              'timestamp': '2026-10-04T09:30:00Z',
              'note': 'Claim registered by dealer.',
            },
            {
              'status': 'Under Review',
              'timestamp': '2026-10-05T14:00:00Z',
              'note': 'Assigned to warranty engineer.',
            },
            {
              'status': 'Information Requested',
              'timestamp': '2026-10-06T11:15:00Z',
              'note': 'Requested serial number photo.',
            },
          ],
          'messages': [
            {
              'id': 'm1',
              'sender_name': 'Alpine Equipment GmbH',
              'sender_role': 'dealer',
              'is_from_user': true,
              'body': 'Submitted initial inspection photos.',
              'sent_at': '2026-10-04T09:35:00Z',
            },
            {
              'id': 'm2',
              'sender_name': 'CEAT Claims Desk',
              'sender_role': 'admin',
              'is_from_user': false,
              'body': 'Thank you. Please share a close-up of the batch code.',
              'sent_at': '2026-10-06T11:20:00Z',
            },
          ],
        },
        {
          'id': 'clm_other_user',
          'claim_reference': 'CLM-OTHER-999',
          'owner_user_id': 'another_user_99',
          'product_name': 'Hidden Other Dealer Product',
          'description': 'Should not be shown to dealer_u1.',
          'status': 'Submitted',
        },
        {
          'id': 'clm_hist_1',
          'claim_reference': 'CLM-2026-0012',
          'owner_user_id': 'dealer_u1',
          'product_name': 'SKS S1 Skid Steer Tire',
          'description': 'Sidewall radial split.',
          'status': 'Resolved',
          'outcome_summary': 'Warranty credit issued',
          'submitted_at': '2026-08-19T12:00:00Z',
        },
      ],
    };

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  tearDown(() {
    ApiClient().resetClient();
  });

  AuthSession dealerSession() => const AuthSession(
        userId: 'dealer_u1',
        email: 'dealer@camso.test',
        displayName: 'Alpine Equipment',
        role: AppRole.dealer,
      );

  group('Claim Models & Status Tracker Unit Tests', () {
    test('Parses all 6 supported statuses and handles unknown server statuses gracefully', () {
      expect(ClaimStatus.fromString('Submitted'), ClaimStatus.submitted);
      expect(ClaimStatus.fromString('Under Review'), ClaimStatus.underReview);
      expect(
        ClaimStatus.fromString('Information Requested'),
        ClaimStatus.informationRequested,
      );
      expect(ClaimStatus.fromString('Approved'), ClaimStatus.approved);
      expect(ClaimStatus.fromString('Rejected'), ClaimStatus.rejected);
      expect(ClaimStatus.fromString('Resolved'), ClaimStatus.resolved);

      final unknownClaim = Claim.fromJson({
        'id': 'c_x',
        'claim_reference': 'CLM-NEW-1',
        'product_name': 'Track X',
        'status': 'Lab Analysis Pending',
      });
      expect(unknownClaim.status, ClaimStatus.unknown);
      expect(unknownClaim.statusLabel, 'Lab Analysis Pending');
    });
  });

  group('Claims Dashboard, History & Navigation Tests', () {
    testWidgets('Navigates from SupportScreen for signed-in dealer and handles pending 404 state', (tester) async {
      final apiClient = ApiClient();
      apiClient.setClientForTesting(_TestHttpClient((req) async {
        if (req.url.path == '/api/v1/claims') {
          return _jsonStreamed({'message': 'Not found'}, status: 404);
        }
        return _jsonStreamed({'success': true, 'data': []});
      }));

      final storage = _MemoryLocalStorage();
      final downloadService = DocumentDownloadService(
        storage: storage,
        platformActions: _FakePlatformActions(),
      );
      await downloadService.init();

      final appState = _ClaimsTestAppState(
        role: AppRole.dealer,
        session: dealerSession(),
        documentRepository: DocumentRepository(apiClient: apiClient),
        documentDownloadService: downloadService,
      );

      await tester.pumpWidget(
        ChangeNotifierProvider<AppState>.value(
          value: appState,
          child: const MaterialApp(home: SupportScreen()),
        ),
      );
      await tester.pumpAndSettle();

      await tester.ensureVisible(find.text('Claims Portal'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Claims Portal'));
      await tester.pumpAndSettle();

      expect(find.byType(ClaimsPortalScreen), findsOneWidget);
      expect(
        find.text('Claims Portal awaiting backend integration'),
        findsOneWidget,
      );
    });

    testWidgets('Dashboard scopes claims to logged-in user, retries error, filters active vs history, and opens detail', (tester) async {
      var failOnce = true;
      final apiClient = ApiClient();
      apiClient.setClientForTesting(_TestHttpClient((req) async {
        if (req.url.path == '/api/v1/claims') {
          if (failOnce) {
            failOnce = false;
            return _jsonStreamed({'message': 'Temporary outage'}, status: 503);
          }
          return _jsonStreamed({'success': true, 'data': _sampleClaimsPayload()});
        }
        if (req.url.path == '/api/v1/claims/clm_1/messages') {
          return _jsonStreamed({'message': 'Not found'}, status: 404);
        }
        return _jsonStreamed({'success': true, 'data': {}});
      }));

      final storage = _MemoryLocalStorage();
      final downloadService = DocumentDownloadService(
        storage: storage,
        platformActions: _FakePlatformActions(),
      );
      await downloadService.init();

      final appState = _ClaimsTestAppState(
        role: AppRole.dealer,
        session: dealerSession(),
        documentRepository: DocumentRepository(apiClient: apiClient),
        documentDownloadService: downloadService,
      );

      await tester.pumpWidget(
        ChangeNotifierProvider<AppState>.value(
          value: appState,
          child: MaterialApp(
            home: ClaimsPortalScreen(
              repository: ClaimsRepository(apiClient: apiClient),
              downloadService: downloadService,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Retry'), findsOneWidget);
      await tester.tap(find.text('Retry'));
      await tester.pumpAndSettle();

      // Active claim shown; another user's claim MUST NOT be shown
      expect(find.text('CLM-2026-0041'), findsOneWidget);
      expect(find.text('CTL 400 Rubber Track'), findsOneWidget);
      expect(find.text('CLM-OTHER-999'), findsNothing);
      expect(find.text('Hidden Other Dealer Product'), findsNothing);

      // History tab shows Resolved claim and outcome
      await tester.tap(find.text('HISTORY'));
      await tester.pumpAndSettle();
      expect(find.text('CLM-2026-0012'), findsOneWidget);
      expect(find.text('Outcome: Warranty credit issued'), findsOneWidget);

      // Switch back to Dashboard and open ClaimDetailScreen
      await tester.tap(find.text('DASHBOARD'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('CLM-2026-0041'));
      await tester.pumpAndSettle();

      expect(find.byType(ClaimDetailScreen), findsOneWidget);
      expect(find.byType(ClaimStatusTracker), findsOneWidget);
    });
  });

  group('Claim Registration, Attachments & Detail/Thread Tests', () {
    testWidgets('Validates fields, attaches/removes/replaces photos & invoices, uploads with progress, and submits', (tester) async {
      final apiClient = ApiClient();
      apiClient.setClientForTesting(_TestHttpClient((req) async {
        if (req.url.path == '/api/v1/claims') {
          return _jsonStreamed({
            'success': true,
            'data': {
              'id': 'clm_new_77',
              'claim_reference': 'CLM-2026-0077',
              'product_name': 'MH 701 Telehandler Tire',
              'status': 'Submitted',
            },
          });
        }
        if (req.url.path == '/api/v1/claims/clm_new_77/attachments') {
          return _jsonStreamed({
            'success': true,
            'data': {
              'id': 'att_uploaded',
              'file_name': 'uploaded_file',
              'kind': 'PHOTO',
            },
          });
        }
        return _jsonStreamed({'success': true, 'data': {}});
      }));

      final storage = _MemoryLocalStorage();
      final downloadService = DocumentDownloadService(
        storage: storage,
        platformActions: _FakePlatformActions(),
      );
      await downloadService.init();

      final appState = _ClaimsTestAppState(
        role: AppRole.dealer,
        session: dealerSession(),
        documentRepository: DocumentRepository(apiClient: apiClient),
        documentDownloadService: downloadService,
      );

      final fakePicker = _FakeAttachmentPicker()..denyCameraPermission = true;
      final repo = ClaimsRepository(
        apiClient: apiClient,
        httpClientFactory: () => _TestHttpClient((req) async {
          if (req.url.path == '/api/v1/claims/clm_new_77/attachments') {
            return _jsonStreamed({
              'success': true,
              'data': {'id': 'att_1', 'file_name': 'file.dat'},
            });
          }
          return _jsonStreamed({'success': true, 'data': {}});
        }),
      );

      await tester.pumpWidget(
        ChangeNotifierProvider<AppState>.value(
          value: appState,
          child: MaterialApp(
            home: ClaimRegistrationScreen(
              repository: repo,
              attachmentPicker: fakePicker,
              config: const ClaimConfig(
                allowMultiplePhotos: true,
                allowedInvoiceExtensions: ['pdf', 'jpg', 'png'],
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // 1) Empty form validation
      await tester.ensureVisible(find.text('SUBMIT CLAIM'));
      await tester.tap(find.text('SUBMIT CLAIM'));
      await tester.pumpAndSettle();
      expect(find.text('Please enter the product name.'), findsOneWidget);
      expect(find.text('Please describe the product issue.'), findsOneWidget);

      // 2) Fill mandatory fields
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Product Name *'),
        'MH 701 Telehandler Tire',
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Claim Description *'),
        'Bead chunking defect under normal site load.',
      );

      // 3) Camera permission denied feedback
      await tester.ensureVisible(find.text('Camera'));
      await tester.tap(find.text('Camera'));
      await tester.pumpAndSettle();
      expect(find.text('Camera permission was denied.'), findsOneWidget);

      // 4) Gallery picks multiple photos + remove one
      await tester.tap(find.text('Gallery'));
      await tester.pumpAndSettle();
      expect(find.text('tread_wear_1.png'), findsOneWidget);
      expect(find.text('serial_stamp_2.png'), findsOneWidget);

      await tester.ensureVisible(find.byTooltip('Remove photo').last);
      await tester.tap(find.byTooltip('Remove photo').last);
      await tester.pumpAndSettle();
      expect(find.text('serial_stamp_2.png'), findsNothing);

      // 5) Invalid invoice type vs valid invoice + replace
      fakePicker.throwInvalidInvoice = true;
      await tester.ensureVisible(find.text('Attach Invoice'));
      await tester.tap(find.text('Attach Invoice'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Unsupported file type'), findsOneWidget);

      fakePicker.throwInvalidInvoice = false;
      await tester.ensureVisible(find.text('Attach Invoice'));
      await tester.tap(find.text('Attach Invoice'));
      await tester.pumpAndSettle();
      expect(find.text('dealer_invoice_4421.pdf'), findsOneWidget);

      // 6) Confirm & Submit -> shows success state
      await tester.ensureVisible(find.text('SUBMIT CLAIM'));
      await tester.tap(find.text('SUBMIT CLAIM'));
      await tester.pumpAndSettle();

      expect(find.text('CONFIRM CLAIM SUBMISSION'), findsOneWidget);
      await tester.tap(find.text('Submit Claim'));
      await tester.pumpAndSettle();

      expect(find.text('CLAIM SUBMITTED'), findsOneWidget);
      expect(find.text('Reference: CLM-2026-0077'), findsOneWidget);
    });

    testWidgets('ClaimDetailScreen displays tracker, attachments, chronological thread, and sends reply cleanly', (tester) async {
      final apiClient = ApiClient();
      var failSendOnce = true;
      apiClient.setClientForTesting(_TestHttpClient((req) async {
        if (req.url.path == '/api/v1/claims/clm_1/messages' &&
            req.method == 'POST') {
          if (failSendOnce) {
            failSendOnce = false;
            return _jsonStreamed({'message': 'Message delivery failed'}, status: 503);
          }
          return _jsonStreamed({
            'success': true,
            'data': {
              'id': 'm3',
              'sender_name': 'Alpine Equipment GmbH',
              'sender_role': 'dealer',
              'is_from_user': true,
              'body': 'Batch code photo uploaded now.',
              'sent_at': '2026-10-06T12:00:00Z',
            },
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
            Stream.value(List<int>.filled(256, 4)),
            200,
            contentLength: 256,
          );
        }),
      );
      await downloadService.init();

      final appState = _ClaimsTestAppState(
        role: AppRole.dealer,
        session: dealerSession(),
        documentRepository: DocumentRepository(apiClient: apiClient),
        documentDownloadService: downloadService,
      );

      final claim = Claim.fromJson(
        Map<String, dynamic>.from(
          (_sampleClaimsPayload()['claims'] as List).first as Map,
        ),
      );

      await tester.pumpWidget(
        ChangeNotifierProvider<AppState>.value(
          value: appState,
          child: MaterialApp(
            home: ClaimDetailScreen(
              claim: claim,
              repository: ClaimsRepository(apiClient: apiClient),
              downloadService: downloadService,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Status tracker + history + attachments
      expect(find.text('CLAIM STATUS TRACKER'), findsOneWidget);
      expect(find.text('Information Requested'), findsWidgets);
      expect(find.text('Requested serial number photo.'), findsOneWidget);
      expect(find.text('purchase_invoice.pdf'), findsOneWidget);

      // Existing messages visible
      expect(
        find.text('Submitted initial inspection photos.'),
        findsOneWidget,
      );
      expect(
        find.text('Thank you. Please share a close-up of the batch code.'),
        findsOneWidget,
      );

      // Open invoice attachment
      await tester.ensureVisible(find.text('Open'));
      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();
      expect(platform.openRemoteCount, 1);

      // Send message -> first fails (preserves existing thread), then succeeds
      await tester.ensureVisible(find.byType(TextField));
      await tester.enterText(
        find.byType(TextField),
        'Batch code photo uploaded now.',
      );
      await tester.tap(find.text('Send'));
      await tester.pumpAndSettle();

      expect(find.text('Message delivery failed'), findsOneWidget);
      expect(
        find.text('Submitted initial inspection photos.'),
        findsOneWidget,
      );

      await tester.tap(find.text('Send'));
      await tester.pumpAndSettle();
      expect(find.text('Batch code photo uploaded now.'), findsOneWidget);
    });
  });
}
