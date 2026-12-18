import 'dart:async';
import 'dart:convert';

import 'package:camso_mobile/components/calculator_ui.dart';
import 'package:camso_mobile/core/api/api_client.dart';
import 'package:camso_mobile/core/auth/auth_session.dart';
import 'package:camso_mobile/models/app_role.dart';
import 'package:camso_mobile/repositories/document_repository.dart';
import 'package:camso_mobile/repositories/technical_calculator_repository.dart';
import 'package:camso_mobile/screens/ag_pressure_calculator_screen.dart';
import 'package:camso_mobile/screens/calculation_history_screen.dart';
import 'package:camso_mobile/screens/calculators_screen.dart';
import 'package:camso_mobile/screens/locs_calculator_screen.dart';
import 'package:camso_mobile/screens/mhe_intensity_calculator_screen.dart';
import 'package:camso_mobile/screens/product_selector_screen.dart';
import 'package:camso_mobile/screens/reverse_track_selector_screen.dart';
import 'package:camso_mobile/screens/rubber_pad_selector_screen.dart';
import 'package:camso_mobile/screens/tkph_calculator_screen.dart';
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

class _CalcTestAppState extends AppState {
  final AppRole _role;
  final AuthSession? _authSession;

  _CalcTestAppState({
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

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  tearDown(() {
    ApiClient().resetClient();
  });

  Future<AppState> createAppState({bool signedIn = true}) async {
    final apiClient = ApiClient();
    final downloadService = DocumentDownloadService(
      storage: _MemoryLocalStorage(),
      platformActions: _NoopPlatformActions(),
    );
    await downloadService.init();

    return _CalcTestAppState(
      role: signedIn ? AppRole.dealer : AppRole.guest,
      session: signedIn
          ? const AuthSession(
              userId: 'u_calc',
              email: 'calc@camso.test',
              displayName: 'Test Engineer',
              role: AppRole.dealer,
            )
          : AuthSession.guest(),
      documentRepository: DocumentRepository(apiClient: apiClient),
      documentDownloadService: downloadService,
    );
  }

  group('Calculators Hub & Discovery Reuse (Tools 1–7)', () {
    testWidgets('Hub displays all 7 tools + history, reuses existing selectors, and fits 360px screen', (tester) async {
      await tester.binding.setSurfaceSize(const Size(360, 640));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final apiClient = ApiClient();
      apiClient.setClientForTesting(_TestHttpClient((req) async {
        if (req.url.path == '/api/v1/products') {
          return _jsonStreamed({'success': true, 'data': []});
        }
        return _jsonStreamed({'message': 'Not found'}, status: 404);
      }));

      final appState = await createAppState();
      final calcRepo = TechnicalCalculatorRepository(apiClient: apiClient);

      await tester.pumpWidget(
        ChangeNotifierProvider<AppState>.value(
          value: appState,
          child: MaterialApp(
            home: CalculatorsScreen(calculatorRepository: calcRepo),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Product Selector'), findsOneWidget);
      expect(find.text('Reverse Track Selector'), findsOneWidget);
      expect(find.text('Rubber Pad Selector'), findsOneWidget);
      expect(find.text('Pressure Advisor'), findsOneWidget);
      expect(find.text('TKPH Selector'), findsOneWidget);
      await tester.ensureVisible(find.text('LOCS Calculator'));
      expect(find.text('LOCS Calculator'), findsOneWidget);
      await tester.ensureVisible(find.text('MHE Intensity Calculator'));
      expect(find.text('MHE Intensity Calculator'), findsOneWidget);
      await tester.ensureVisible(find.text('Saved Calculation History'));
      expect(find.text('Saved Calculation History'), findsOneWidget);

      // Reuses existing selector screens without duplication
      await tester.ensureVisible(find.text('Product Selector'));
      await tester.tap(find.text('Product Selector'));
      await tester.pumpAndSettle();
      expect(find.byType(ProductSelectorScreen), findsOneWidget);
      Navigator.of(tester.element(find.byType(ProductSelectorScreen))).pop();
      await tester.pumpAndSettle();

      await tester.tap(find.text('Reverse Track Selector'));
      await tester.pumpAndSettle();
      expect(find.byType(ReverseTrackSelectorScreen), findsOneWidget);
      Navigator.of(tester.element(find.byType(ReverseTrackSelectorScreen))).pop();
      await tester.pumpAndSettle();

      await tester.tap(find.text('Rubber Pad Selector'));
      await tester.pumpAndSettle();
      expect(find.byType(RubberPadSelectorScreen), findsOneWidget);
    });
  });

  group('Pressure Advisor & TKPH Selector Tests (Tools 4 & 5)', () {
    testWidgets('Pressure Advisor supports bar/psi toggle, approved bounds validation, loading, result, preserve on back, and save', (tester) async {
      final apiClient = ApiClient();
      final calcCompleter = Completer<void>();
      Map<String, dynamic>? capturedInputs;
      var savedToHistory = false;

      apiClient.setClientForTesting(_TestHttpClient((req) async {
        if (req.url.path == '/api/v1/calculators/PRESSURE_ADVISOR/config') {
          return _jsonStreamed({
            'success': true,
            'data': {
              'formula_configured': true,
              'safety_information': [
                'Always inspect valve stems and rim condition before inflating.',
              ],
              'bounds': {
                'axle_load_kg': {'min': 500, 'max': 20000},
              },
            },
          });
        }
        if (req.url.path == '/api/v1/calculators/PRESSURE_ADVISOR/calculate') {
          if (req is http.Request) {
            capturedInputs = jsonDecode(req.body) as Map<String, dynamic>;
          }
          await calcCompleter.future;
          return _jsonStreamed({
            'success': true,
            'data': {
              'primary_label': 'Recommended Inflation Pressure',
              'primary_value': '46',
              'primary_unit': 'psi',
              'summary': 'Calculated for 4200 kg axle load on 2 tyres.',
              'safety_information': ['Do not exceed sidewall max rating.'],
            },
          });
        }
        if (req.url.path == '/api/v1/calculators/history' &&
            req.method == 'POST') {
          savedToHistory = true;
          return _jsonStreamed({
            'success': true,
            'data': {'id': 'hist_1'},
          });
        }
        return _jsonStreamed({'message': 'Not found'}, status: 404);
      }));

      final appState = await createAppState(signedIn: true);
      final repo = TechnicalCalculatorRepository(apiClient: apiClient);

      await tester.pumpWidget(
        ChangeNotifierProvider<AppState>.value(
          value: appState,
          child: MaterialApp(home: AgPressureCalculatorScreen(repository: repo)),
        ),
      );
      await tester.pumpAndSettle();

      // Safety guidance from config
      expect(
        find.text('Always inspect valve stems and rim condition before inflating.'),
        findsOneWidget,
      );

      // Select psi unit
      await tester.tap(find.text('psi'));
      await tester.pumpAndSettle();

      // Bounds validation (< 500 kg)
      await tester.enterText(
        find.widgetWithText(TextFormField, 'e.g. 4200'),
        '100',
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, 'e.g. 2'),
        '2',
      );
      await tester.ensureVisible(find.text('CALCULATE PRESSURE'));
      await tester.tap(find.text('CALCULATE PRESSURE'));
      await tester.pumpAndSettle();
      expect(find.text('Value must be at least 500.0 kg.'), findsOneWidget);

      // Valid input + loading indicator + result screen
      await tester.enterText(
        find.widgetWithText(TextFormField, 'e.g. 4200'),
        '4200',
      );
      await tester.ensureVisible(find.text('CALCULATE PRESSURE'));
      await tester.tap(find.text('CALCULATE PRESSURE'));
      await tester.pump();
      expect(find.text('CALCULATING...'), findsOneWidget);

      calcCompleter.complete();
      await tester.pumpAndSettle();

      expect(capturedInputs?['unit'], 'psi');
      expect(find.byType(CalculatorResultScreen), findsOneWidget);
      expect(find.text('46'), findsOneWidget);
      expect(find.text('psi'), findsOneWidget);
      expect(find.textContaining('Do not exceed sidewall max rating.'), findsOneWidget);

      // Save to history
      await tester.ensureVisible(find.text('SAVE TO HISTORY'));
      await tester.tap(find.text('SAVE TO HISTORY'));
      await tester.pumpAndSettle();
      expect(savedToHistory, isTrue);
      expect(find.text('SAVED TO HISTORY'), findsOneWidget);

      // Modify Inputs preserves entered values
      await tester.ensureVisible(find.text('MODIFY INPUTS'));
      await tester.tap(find.text('MODIFY INPUTS'));
      await tester.pumpAndSettle();
      expect(find.text('4200'), findsOneWidget);
    });

    testWidgets('TKPH Selector displays product recommendations and handles no-result & pending states cleanly', (tester) async {
      final apiClient = ApiClient();
      var returnNoResult = false;
      apiClient.setClientForTesting(_TestHttpClient((req) async {
        if (req.url.path == '/api/v1/calculators/TKPH_SELECTOR/calculate') {
          if (returnNoResult) {
            return _jsonStreamed({
              'success': true,
              'data': {
                'no_result': true,
                'summary': 'No tyre matches the specified TKPH requirement.',
              },
            });
          }
          return _jsonStreamed({
            'success': true,
            'data': {
              'primary_label': 'Site TKPH Requirement',
              'primary_value': '140.4',
              'primary_unit': 'TKPH',
              'recommended_products': [
                {
                  'id': 'prod_1',
                  'name': 'MH 701 Telehandler Tire',
                  'pid': 'MH701-460-70R24',
                  'category': 'telehandler',
                  'category_name': 'Telehandler',
                  'size': '460/70R24',
                },
              ],
            },
          });
        }
        return _jsonStreamed({'message': 'Not found'}, status: 404);
      }));

      final appState = await createAppState();
      final repo = TechnicalCalculatorRepository(apiClient: apiClient);

      await tester.pumpWidget(
        ChangeNotifierProvider<AppState>.value(
          value: appState,
          child: MaterialApp(home: TkphCalculatorScreen(repository: repo)),
        ),
      );
      await tester.pumpAndSettle();

      await tester.enterText(find.widgetWithText(TextFormField, 'e.g. 3.5'), '3.5');
      await tester.enterText(find.widgetWithText(TextFormField, 'e.g. 6.2'), '6.2');
      await tester.enterText(find.widgetWithText(TextFormField, 'e.g. 2.4'), '2.4');
      await tester.enterText(find.widgetWithText(TextFormField, 'e.g. 6'), '6');

      await tester.ensureVisible(find.text('CALCULATE TKPH'));
      await tester.tap(find.text('CALCULATE TKPH'));
      await tester.pumpAndSettle();

      expect(find.text('140.4'), findsOneWidget);
      expect(find.text('MH 701 Telehandler Tire'), findsOneWidget);

      await tester.ensureVisible(find.text('MODIFY INPUTS'));
      await tester.tap(find.text('MODIFY INPUTS'));
      await tester.pumpAndSettle();

      returnNoResult = true;
      await tester.ensureVisible(find.text('CALCULATE TKPH'));
      await tester.tap(find.text('CALCULATE TKPH'));
      await tester.pumpAndSettle();
      expect(find.text('No matching results returned'), findsOneWidget);
    });
  });

  group('LOCS, MHE Intensity & History Tests (Tools 6 & 7)', () {
    testWidgets('LOCS Calculator handles missing spec/404 pending notice without fabricating results', (tester) async {
      final apiClient = ApiClient();
      apiClient.setClientForTesting(_TestHttpClient((req) async {
        return _jsonStreamed({'message': 'Not implemented'}, status: 501);
      }));

      final appState = await createAppState();
      final repo = TechnicalCalculatorRepository(apiClient: apiClient);

      await tester.pumpWidget(
        ChangeNotifierProvider<AppState>.value(
          value: appState,
          child: MaterialApp(home: LocsCalculatorScreen(repository: repo)),
        ),
      );
      await tester.pumpAndSettle();

      expect(
        find.textContaining('Approved LOCS specification & formula service is pending backend integration.'),
        findsOneWidget,
      );

      // Empty validation
      await tester.ensureVisible(find.text('CALCULATE LOCS'));
      await tester.tap(find.text('CALCULATE LOCS'));
      await tester.pumpAndSettle();
      expect(find.text('Enter a valid positive operating load.'), findsOneWidget);

      // Submit while pending -> shows explicit formula pending message
      await tester.enterText(find.widgetWithText(TextFormField, 'e.g. 5000'), '5000');
      await tester.enterText(find.widgetWithText(TextFormField, 'e.g. 18'), '18');
      await tester.enterText(find.widgetWithText(TextFormField, 'e.g. 250'), '250');

      await tester.ensureVisible(find.text('CALCULATE LOCS'));
      await tester.tap(find.text('CALCULATE LOCS'));
      await tester.pumpAndSettle();

      expect(
        find.textContaining('CEAT-approved formula service'),
        findsOneWidget,
      );
    });

    testWidgets('MHE Intensity Calculator loads config dropdown, calculates intensity & recommendations, and History reopens entries', (tester) async {
      final apiClient = ApiClient();
      apiClient.setClientForTesting(_TestHttpClient((req) async {
        if (req.url.path == '/api/v1/calculators/MHE_INTENSITY_CALCULATOR/config') {
          return _jsonStreamed({
            'success': true,
            'data': {
              'formula_configured': true,
              'dropdown_options': {
                'equipment_type': ['Electric Forklift', 'Reach Stacker'],
              },
            },
          });
        }
        if (req.url.path == '/api/v1/calculators/MHE_INTENSITY_CALCULATOR/calculate') {
          return _jsonStreamed({
            'success': true,
            'data': {
              'primary_label': 'MHE Intensity Index',
              'primary_value': 'Heavy Duty',
              'recommendations': [
                'Use high-duty resilient solid tyre compound for continuous shift operation.',
              ],
            },
          });
        }
        if (req.url.path == '/api/v1/calculators/history') {
          return _jsonStreamed({
            'success': true,
            'data': [
              {
                'id': 'h_9',
                'tool_code': 'MHE_INTENSITY_CALCULATOR',
                'tool_name': 'MHE Intensity Calculator',
                'created_at': '2026-10-12T10:00:00Z',
                'input_summary': 'Electric Forklift · Load: 2500 kg',
                'result_summary': 'Intensity: Heavy Duty',
                'inputs': {
                  'equipment_type': 'Electric Forklift',
                  'rated_load_kg': 2500,
                  'avg_distance_per_cycle_m': 120,
                  'cycles_per_shift': 85,
                  'shift_duration_hrs': 8,
                },
              },
            ],
          });
        }
        return _jsonStreamed({'message': 'Not found'}, status: 404);
      }));

      final appState = await createAppState();
      final repo = TechnicalCalculatorRepository(apiClient: apiClient);

      await tester.pumpWidget(
        ChangeNotifierProvider<AppState>.value(
          value: appState,
          child: MaterialApp(home: CalculationHistoryScreen(repository: repo)),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('MHE Intensity Calculator'), findsOneWidget);
      expect(find.text('Intensity: Heavy Duty'), findsOneWidget);

      // Reopen saved MHE calculation -> restores inputs cleanly
      await tester.tap(find.text('Intensity: Heavy Duty'));
      await tester.pumpAndSettle();

      expect(find.byType(MheIntensityCalculatorScreen), findsOneWidget);
      expect(find.text('Electric Forklift'), findsOneWidget);
      expect(find.text('2500'), findsOneWidget);

      await tester.ensureVisible(find.text('CALCULATE MHE INTENSITY'));
      await tester.tap(find.text('CALCULATE MHE INTENSITY'));
      await tester.pumpAndSettle();

      expect(find.text('Heavy Duty'), findsOneWidget);
      expect(
        find.textContaining('Use high-duty resilient solid tyre compound'),
        findsOneWidget,
      );
    });
  });
}
