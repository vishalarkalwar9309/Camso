import 'dart:async';
import 'dart:convert';

import 'package:camso_mobile/core/api/api_client.dart';
import 'package:camso_mobile/models/training.dart';
import 'package:camso_mobile/repositories/document_repository.dart';
import 'package:camso_mobile/repositories/training_repository.dart';
import 'package:camso_mobile/screens/lesson_viewer_screen.dart';
import 'package:camso_mobile/screens/support_screen.dart';
import 'package:camso_mobile/screens/training_assessment_screen.dart';
import 'package:camso_mobile/screens/training_centre_screen.dart';
import 'package:camso_mobile/screens/training_module_detail_screen.dart';
import 'package:camso_mobile/screens/training_quiz_screen.dart';
import 'package:camso_mobile/screens/video_player_screen.dart';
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
    return const ShareDocumentOutcome(success: true, message: 'Shared');
  }

  @override
  Future<ShareDocumentOutcome> shareLink(
    String url, {
    required String title,
  }) async =>
      const ShareDocumentOutcome(success: true, message: 'Shared link');
}

class _FakeVideoSession implements VideoPlayerSession {
  final Duration _duration = const Duration(seconds: 120);
  Duration _position = Duration.zero;
  bool _isPlaying = false;
  bool _hasError = false;
  String? _errorDescription;
  final bool failInit;
  final List<VoidCallback> _listeners = [];
  Duration? lastSeekTarget;

  _FakeVideoSession({this.failInit = false});

  @override
  Duration get duration => _duration;

  @override
  Duration get position => _position;

  @override
  bool get isPlaying => _isPlaying;

  @override
  bool get hasError => _hasError;

  @override
  String? get errorDescription => _errorDescription;

  @override
  double get aspectRatio => 16 / 9;

  @override
  void addListener(VoidCallback listener) => _listeners.add(listener);

  @override
  void removeListener(VoidCallback listener) => _listeners.remove(listener);

  void _notify() {
    for (final l in List<VoidCallback>.from(_listeners)) {
      l();
    }
  }

  @override
  Future<void> initialize() async {
    if (failInit) {
      _hasError = true;
      _errorDescription = 'Training video stream failed to load.';
      return;
    }
    _isPlaying = true;
  }

  @override
  Future<void> pause() async {
    _isPlaying = false;
    _notify();
  }

  @override
  Future<void> play() async {
    _isPlaying = true;
    _notify();
  }

  @override
  Future<void> seekTo(Duration target) async {
    _position = target;
    lastSeekTarget = target;
    _notify();
  }

  @override
  Widget buildPlayerWidget(BuildContext context) {
    return Container(
      key: const ValueKey('training_video_surface'),
      color: Colors.black,
      alignment: Alignment.center,
      child: Text(
        _isPlaying ? 'Playing Training Video' : 'Paused Training Video',
        style: const TextStyle(color: Colors.white),
      ),
    );
  }

  @override
  void dispose() => _listeners.clear();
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

Map<String, dynamic> _sampleDashboardPayload() => {
      'progress': {
        'completed_lessons': 3,
        'pending_lessons': 2,
        'completed_modules': 1,
        'ongoing_modules': 1,
        'overall_progress_percent': 60,
      },
      'modules': [
        {
          'id': 'mod_ctl',
          'title': 'Compact Track Loader Undercarriage Fundamentals',
          'description': 'Inspection, tensioning, and rubber track replacement.',
          'category': 'Tracks & Undercarriage',
          'duration': '45 min',
          'status': 'in_progress',
          'completed_lessons_count': 1,
          'total_lessons_count': 2,
          'progress_percent': 50,
          'lessons': [
            {
              'id': 'les_vid',
              'title': 'Track Tension Verification Video',
              'description': 'Step-by-step sag measurement on CTL models.',
              'lesson_type': 'VIDEO',
              'video_url': 'https://cdn.camso.test/training/ctl_tension.mp4',
              'duration': '12 min',
              'is_completed': false,
              'resume_position_seconds': 30,
              'content': 'Always verify track sag with machine raised safely.',
            },
            {
              'id': 'les_txt',
              'title': 'Sprocket Wear Inspection Guide',
              'description': 'Visual checks before fitting replacement tracks.',
              'lesson_type': 'TEXT',
              'duration': '10 min',
              'is_completed': true,
              'content': 'Inspect drive lugs and rollers before mounting tracks.',
            },
          ],
          'quiz': {
            'id': 'quiz_ctl',
            'title': 'Undercarriage Knowledge Check',
            'description': 'Verify key tension and wear indicators.',
            'questions': [
              {
                'id': 'q1',
                'prompt': 'When should sprockets be replaced?',
                'question_type': 'single_choice',
                'is_required': true,
                'options': [
                  {'id': 'a', 'label': 'When hook wear reaches service limit'},
                  {'id': 'b', 'label': 'Only every ten years'},
                ],
              },
              {
                'id': 'q2',
                'prompt': 'Select items inspected during preventative service.',
                'question_type': 'multiple_choice',
                'is_required': true,
                'options': [
                  {'id': 'roller', 'label': 'Bottom Rollers'},
                  {'id': 'idler', 'label': 'Front Idlers'},
                ],
              },
            ],
          },
          'assessment': {
            'id': 'assess_ctl',
            'title': 'CTL Field Readiness Assessment',
            'instructions': 'Answer all mandatory items for evaluation.',
            'questions': [
              {
                'id': 'aq1',
                'prompt': 'Is high-speed reversing recommended over curbs?',
                'question_type': 'true_false',
                'is_required': true,
              },
              {
                'id': 'aq2',
                'prompt': 'Summarize proper sag measurement steps.',
                'question_type': 'short_text',
                'is_required': true,
              },
            ],
          },
        },
        {
          'id': 'mod_tires',
          'title': 'Skid Steer Tire Selection Essentials',
          'description': 'Choosing compound and tread for jobsite surfaces.',
          'category': 'Tires',
          'duration': '30 min',
          'status': 'completed',
          'completed_lessons_count': 2,
          'total_lessons_count': 2,
          'progress_percent': 100,
          'lessons': [],
        },
        {
          'id': 'mod_noprogress',
          'title': 'Rubber Pad Mounting Overview',
          'description': 'Module without backend progress fields yet.',
          'category': 'Rubber Pads',
          'status': 'not_started',
          'lessons': [],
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

  group('Training Models & Progress Integrity', () {
    test('Only exposes progress values when supplied by backend (no fabricated %)', () {
      final parsed = _sampleDashboardPayload()['modules'] as List;
      final modWithProgress =
          TrainingModule.fromJson(Map<String, dynamic>.from(parsed[0] as Map));
      final modWithoutProgress =
          TrainingModule.fromJson(Map<String, dynamic>.from(parsed[2] as Map));

      expect(modWithProgress.hasSuppliedProgress, isTrue);
      expect(modWithProgress.progressPercent, 50);
      expect(modWithProgress.pendingLessonsCount, 1);

      expect(modWithoutProgress.hasSuppliedProgress, isFalse);
      expect(modWithoutProgress.progressPercent, isNull);
      expect(modWithoutProgress.completedLessonsCount, isNull);
    });
  });

  group('Training Centre Navigation, Modules & Certifications Tests', () {
    testWidgets('Navigates from SupportScreen quick nav and handles pending 404 state', (tester) async {
      final apiClient = ApiClient();
      apiClient.setClientForTesting(_TestHttpClient((req) async {
        if (req.url.path.startsWith('/api/v1/training') ||
            req.url.path == '/api/v1/content/training-centre') {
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

      final appState = AppState(
        documentDownloadService: downloadService,
        autoInit: false,
      );

      await tester.pumpWidget(
        ChangeNotifierProvider<AppState>.value(
          value: appState,
          child: const MaterialApp(home: SupportScreen()),
        ),
      );
      await tester.pumpAndSettle();

      await tester.ensureVisible(find.text('Training Centre'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Training Centre'));
      await tester.pumpAndSettle();

      expect(find.byType(TrainingCentreScreen), findsOneWidget);
      expect(find.text('TRAINING CENTRE'), findsOneWidget);
      expect(
        find.text('Training Centre awaiting backend integration'),
        findsOneWidget,
      );

      // Switch to Certifications tab -> pending integration state
      await tester.tap(find.text('CERTIFICATIONS'));
      await tester.pumpAndSettle();
      expect(
        find.text('Certifications awaiting backend integration'),
        findsOneWidget,
      );
    });

    testWidgets('Displays dashboard error retry, supplied progress, Ongoing/Completed filters, and Certifications downloads', (tester) async {
      var failOnce = true;
      final apiClient = ApiClient();
      apiClient.setClientForTesting(_TestHttpClient((req) async {
        if (req.url.path == '/api/v1/training/modules') {
          if (failOnce) {
            failOnce = false;
            return _jsonStreamed({'message': 'Server error'}, status: 500);
          }
          return _jsonStreamed({'success': true, 'data': _sampleDashboardPayload()});
        }
        if (req.url.path == '/api/v1/training/certificates') {
          return _jsonStreamed({
            'success': true,
            'data': {
              'certificates': [
                {
                  'id': 'cert_101',
                  'title': 'CAMSO Certified CTL Specialist',
                  'course_title': 'Compact Track Loader Undercarriage Fundamentals',
                  'status': 'Active',
                  'issued_at': '2026-10-15',
                  'certificate_number': 'CAM-2026-0101',
                  'download_url': 'https://cdn.camso.test/certs/cam-2026-0101.pdf',
                },
              ],
            },
          });
        }
        if (req.url.path == '/api/v1/training/certificates/cert_101/download') {
          return _jsonStreamed({
            'success': true,
            'data': {
              'download_url': 'https://cdn.camso.test/certs/cam-2026-0101.pdf',
            },
          });
        }
        return _jsonStreamed({'success': true, 'data': {}});
      }));

      final storage = _MemoryLocalStorage();
      final platform = _FakePlatformActions();
      final downloadService = DocumentDownloadService(
        storage: storage,
        platformActions: platform,
        httpClientFactory: () => _TestHttpClient((_) async {
          return http.StreamedResponse(
            Stream.value(List<int>.filled(256, 5)),
            200,
            contentLength: 256,
          );
        }),
      );
      await downloadService.init();

      final appState = AppState(
        documentRepository: DocumentRepository(apiClient: apiClient),
        documentDownloadService: downloadService,
        autoInit: false,
      );
      final repo = TrainingRepository(apiClient: apiClient);

      await tester.pumpWidget(
        ChangeNotifierProvider<AppState>.value(
          value: appState,
          child: MaterialApp(
            home: TrainingCentreScreen(
              repository: repo,
              downloadService: downloadService,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Error state + Retry
      expect(find.text('Retry'), findsOneWidget);
      await tester.tap(find.text('Retry'));
      await tester.pumpAndSettle();

      expect(find.text('YOUR TRAINING PROGRESS'), findsOneWidget);
      expect(find.text('60%'), findsOneWidget);
      expect(
        find.text('Compact Track Loader Undercarriage Fundamentals'),
        findsOneWidget,
      );

      // Filter: Completed
      await tester.tap(find.text('Completed'));
      await tester.pumpAndSettle();
      expect(find.text('Skid Steer Tire Selection Essentials'), findsOneWidget);
      expect(
        find.text('Compact Track Loader Undercarriage Fundamentals'),
        findsNothing,
      );

      // Certifications tab -> View & Download certificate
      await tester.tap(find.text('CERTIFICATIONS'));
      await tester.pumpAndSettle();
      expect(find.text('CAMSO Certified CTL Specialist'), findsOneWidget);
      expect(find.text('VIEW CERTIFICATE'), findsOneWidget);

      await tester.tap(find.text('Download'));
      await tester.pumpAndSettle();
      expect(find.text('Saved'), findsOneWidget);

      await tester.tap(find.text('VIEW CERTIFICATE'));
      await tester.pumpAndSettle();
      expect(platform.openLocalCount, 1);
    });

    testWidgets('Certifications empty state renders gracefully when no certificates earned', (tester) async {
      final apiClient = ApiClient();
      apiClient.setClientForTesting(_TestHttpClient((req) async {
        if (req.url.path == '/api/v1/training/certificates') {
          return _jsonStreamed({'success': true, 'data': {'certificates': []}});
        }
        return _jsonStreamed({'success': true, 'data': {'modules': []}});
      }));

      final service = DocumentDownloadService(
        storage: _MemoryLocalStorage(),
        platformActions: _FakePlatformActions(),
      );
      await service.init();

      final appState = AppState(documentDownloadService: service, autoInit: false);
      final repo = TrainingRepository(apiClient: apiClient);

      await tester.pumpWidget(
        ChangeNotifierProvider<AppState>.value(
          value: appState,
          child: MaterialApp(
            home: TrainingCentreScreen(
              repository: repo,
              downloadService: service,
              initialTabIndex: 1,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('No certifications earned yet'), findsOneWidget);
    });
  });

  group('Module Detail, Video Lesson Viewer, Quiz & Assessment Tests', () {
    testWidgets('LessonViewer plays/pauses/seeks video, resumes position, navigates prev/next, and marks complete', (tester) async {
      final apiClient = ApiClient();
      var markedComplete = false;
      apiClient.setClientForTesting(_TestHttpClient((req) async {
        if (req.url.path == '/api/v1/training/lessons/les_vid/complete') {
          markedComplete = true;
          return _jsonStreamed({
            'success': true,
            'data': {
              'is_completed': true,
              'completed_lessons_count': 2,
              'total_lessons_count': 2,
              'progress_percent': 100,
              'module_status': 'completed',
            },
          });
        }
        if (req.url.path == '/api/v1/training/certificates/cert_101/download') {
          return _jsonStreamed({
            'success': true,
            'data': {
              'download_url': 'https://cdn.camso.test/certs/cam-2026-0101.pdf',
            },
          });
        }
        return _jsonStreamed({'success': true, 'data': {}});
      }));

      final service = DocumentDownloadService(
        storage: _MemoryLocalStorage(),
        platformActions: _FakePlatformActions(),
      );
      await service.init();
      final appState = AppState(documentDownloadService: service, autoInit: false);
      final repo = TrainingRepository(apiClient: apiClient);

      final rawMod =
          (_sampleDashboardPayload()['modules'] as List).first as Map<String, dynamic>;
      final module = TrainingModule.fromJson(rawMod);

      final fakeVideo = _FakeVideoSession();

      await tester.pumpWidget(
        ChangeNotifierProvider<AppState>.value(
          value: appState,
          child: MaterialApp(
            home: TrainingModuleDetailScreen(
              module: module,
              repository: repo,
              videoSessionFactory: (_, {required isLocalFile}) => fakeVideo,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('LESSONS (2)'), findsOneWidget);
      expect(find.text('Track Tension Verification Video'), findsOneWidget);

      await tester.tap(find.text('Track Tension Verification Video'));
      await tester.pumpAndSettle();

      expect(find.byType(LessonViewerScreen), findsOneWidget);
      expect(find.text('Playing Training Video'), findsOneWidget);
      // Resumed from resumePositionSeconds: 30
      expect(fakeVideo.lastSeekTarget, const Duration(seconds: 30));

      // Pause video
      await tester.ensureVisible(find.byTooltip('Pause'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Pause'));
      await tester.pumpAndSettle();
      expect(find.text('Paused Training Video'), findsOneWidget);

      // Next Lesson & Previous Lesson
      await tester.tap(find.text('Next Lesson'));
      await tester.pumpAndSettle();
      expect(find.text('Sprocket Wear Inspection Guide'), findsOneWidget);

      await tester.tap(find.text('Previous Lesson'));
      await tester.pumpAndSettle();
      expect(find.text('Track Tension Verification Video'), findsOneWidget);

      // Mark Lesson Complete
      await tester.ensureVisible(find.text('MARK LESSON COMPLETE'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('MARK LESSON COMPLETE'));
      await tester.pumpAndSettle();
      expect(markedComplete, isTrue);
    });

    testWidgets('Video lesson displays playback error and retries cleanly', (tester) async {
      final service = DocumentDownloadService(
        storage: _MemoryLocalStorage(),
        platformActions: _FakePlatformActions(),
      );
      await service.init();
      final appState = AppState(documentDownloadService: service, autoInit: false);

      final rawMod =
          (_sampleDashboardPayload()['modules'] as List).first as Map<String, dynamic>;
      final module = TrainingModule.fromJson(rawMod);

      var failVideo = true;

      await tester.pumpWidget(
        ChangeNotifierProvider<AppState>.value(
          value: appState,
          child: MaterialApp(
            home: LessonViewerScreen(
              module: module,
              lessons: module.lessons,
              initialIndex: 0,
              repository: TrainingRepository(),
              videoSessionFactory: (_, {required isLocalFile}) {
                final attemptFail = failVideo;
                failVideo = false;
                return _FakeVideoSession(failInit: attemptFail);
              },
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(
        find.text('Training video stream failed to load.'),
        findsOneWidget,
      );
      await tester.tap(find.text('Retry Video'));
      await tester.pumpAndSettle();
      expect(find.text('Playing Training Video'), findsOneWidget);
    });

    testWidgets('TrainingQuizScreen validates required answers, navigates prev/next, and submits to backend', (tester) async {
      final apiClient = ApiClient();
      Map<String, dynamic>? submittedBody;
      apiClient.setClientForTesting(_TestHttpClient((req) async {
        if (req.url.path == '/api/v1/training/quizzes/quiz_ctl/submit') {
          if (req is http.Request) {
            submittedBody = jsonDecode(req.body) as Map<String, dynamic>;
          }
          return _jsonStreamed({
            'success': true,
            'data': {
              'submission_id': 'sub_q1',
              'status': 'Passed',
              'passed': true,
              'score': 100,
              'feedback': 'All answers verified by backend.',
            },
          });
        }
        if (req.url.path == '/api/v1/training/certificates/cert_101/download') {
          return _jsonStreamed({
            'success': true,
            'data': {
              'download_url': 'https://cdn.camso.test/certs/cam-2026-0101.pdf',
            },
          });
        }
        return _jsonStreamed({'success': true, 'data': {}});
      }));

      final rawMod =
          (_sampleDashboardPayload()['modules'] as List).first as Map<String, dynamic>;
      final quiz = TrainingModule.fromJson(rawMod).quiz!;

      await tester.pumpWidget(
        MaterialApp(
          home: TrainingQuizScreen(
            quiz: quiz,
            repository: TrainingRepository(apiClient: apiClient),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Attempt Next Question without answering -> validation error
      await tester.tap(find.text('Next Question'));
      await tester.pumpAndSettle();
      expect(
        find.text('Please select or enter an answer before continuing.'),
        findsOneWidget,
      );

      // Select Q1 option and advance
      await tester.tap(find.text('When hook wear reaches service limit'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Next Question'));
      await tester.pumpAndSettle();

      expect(find.text('QUESTION 2 OF 2'), findsOneWidget);

      // Select multi-choice options & submit
      await tester.tap(find.text('Bottom Rollers'));
      await tester.tap(find.text('Front Idlers'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('SUBMIT QUIZ'));
      await tester.pumpAndSettle();

      expect(submittedBody?['answers']?['q1'], 'a');
      expect(find.text('Quiz Submitted'), findsOneWidget);
      expect(find.text('Result: 100%'), findsOneWidget);
    });

    testWidgets('TrainingAssessmentScreen validates mandatory responses and supports retry on failed submit', (tester) async {
      final apiClient = ApiClient();
      var failOnce = true;
      apiClient.setClientForTesting(_TestHttpClient((req) async {
        if (req.url.path == '/api/v1/training/modules/assess_ctl/assess' ||
            req.url.path == '/api/v1/training/assessments/assess_ctl/submit') {
          if (failOnce) {
            failOnce = false;
            return _jsonStreamed({'message': 'Gateway timeout'}, status: 503);
          }
          return _jsonStreamed({
            'success': true,
            'data': {
              'submission_id': 'sub_a1',
              'status': 'Pending Review',
              'feedback': 'Assessment submitted to training coordinator.',
            },
          });
        }
        if (req.url.path == '/api/v1/training/certificates/cert_101/download') {
          return _jsonStreamed({
            'success': true,
            'data': {
              'download_url': 'https://cdn.camso.test/certs/cam-2026-0101.pdf',
            },
          });
        }
        return _jsonStreamed({'success': true, 'data': {}});
      }));

      final rawMod =
          (_sampleDashboardPayload()['modules'] as List).first as Map<String, dynamic>;
      final assessment = TrainingModule.fromJson(rawMod).assessment!;

      await tester.pumpWidget(
        MaterialApp(
          home: TrainingAssessmentScreen(
            assessment: assessment,
            repository: TrainingRepository(apiClient: apiClient),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Submit empty form -> validation errors appear
      await tester.ensureVisible(find.text('SUBMIT ASSESSMENT'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('SUBMIT ASSESSMENT'));
      await tester.pumpAndSettle();

      expect(find.text('This response is required.'), findsNWidgets(2));

      // Fill required fields
      await tester.ensureVisible(find.text('False'));
      await tester.tap(find.text('False'));
      await tester.enterText(
        find.byType(TextField),
        'Raise machine on jack stands and measure midpoint clearance.',
      );
      await tester.pumpAndSettle();

      // First submit fails -> shows Retry banner
      await tester.ensureVisible(find.text('SUBMIT ASSESSMENT'));
      await tester.tap(find.text('SUBMIT ASSESSMENT'));
      await tester.pumpAndSettle();

      expect(find.text('Retry'), findsOneWidget);

      // Retry succeeds
      await tester.tap(find.text('Retry'));
      await tester.pumpAndSettle();
      expect(find.text('Assessment Submitted'), findsOneWidget);
      expect(
        find.text('Assessment submitted to training coordinator.'),
        findsOneWidget,
      );
    });
  });
}
