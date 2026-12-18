import 'dart:io';

import 'package:camso_mobile/app.dart';
import 'package:camso_mobile/components/camso_state_widgets.dart';
import 'package:camso_mobile/components/portal_summary_widgets.dart';
import 'package:camso_mobile/core/utils/ui_feedback.dart';
import 'package:camso_mobile/models/app_role.dart';
import 'package:camso_mobile/screens/admin_dashboard_screen.dart';
import 'package:camso_mobile/screens/error_screen.dart';
import 'package:camso_mobile/screens/feedback_success_screen.dart';
import 'package:camso_mobile/screens/login_screen.dart';
import 'package:camso_mobile/screens/oem_portal_screen.dart';
import 'package:camso_mobile/screens/profile_screen.dart';
import 'package:camso_mobile/screens/register_screen.dart';
import 'package:camso_mobile/screens/settings_screen.dart';
import 'package:camso_mobile/state/app_state.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _LoadingRoleAppState extends AppState {
  _LoadingRoleAppState({this.roleLoading = true})
      : super(autoInit: false, initialInitialized: !roleLoading);

  final bool roleLoading;

  @override
  bool get isRoleLoading => roleLoading;

  @override
  AppRole get role => AppRole.guest;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('CamsoFeedback Error Hygiene & Reusable State Widgets (C, D, E, F, G, H)',
      () {
    test(
      'sanitizeError hides socket, format, URL, and stack-trace details while keeping clean messages',
      () {
        expect(
          CamsoFeedback.sanitizeError(
            const SocketException('Failed host lookup: localhost'),
          ),
          CamsoFeedback.defaultNetworkError,
        );
        expect(
          CamsoFeedback.sanitizeError(
            Exception('ClientException: XMLHttpRequest error http://localhost:4000/api/v1/x'),
          ),
          CamsoFeedback.defaultNetworkError,
        );
        expect(
          CamsoFeedback.sanitizeError(
            const FormatException('Unexpected character (at offset 0)'),
          ),
          CamsoFeedback.defaultGenericError,
        );
        expect(
          CamsoFeedback.sanitizeError(
            Exception('TypeError: null is not a subtype #0 main (package:camso/x.dart:12)'),
          ),
          CamsoFeedback.defaultGenericError,
        );
        expect(
          CamsoFeedback.sanitizeError(
            Exception('Database unavailable http://127.0.0.1:4000/internal'),
          ),
          'Database unavailable',
        );
      },
    );

    testWidgets(
      'CamsoLoadingState, CamsoEmptyState, CamsoErrorState, and CamsoConfirmationDialog behave consistently',
      (tester) async {
        bool actionTriggered = false;
        bool retryTriggered = false;
        bool? confirmed;

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: Column(
                children: [
                  const CamsoLoadingState(message: 'Loading items...'),
                  CamsoEmptyState(
                    icon: Icons.inbox_outlined,
                    title: 'Nothing here',
                    subtitle: 'No records available.',
                    actionLabel: 'Browse',
                    onAction: () => actionTriggered = true,
                  ),
                  CamsoErrorState(
                    message: 'Request failed',
                    onRetry: () => retryTriggered = true,
                  ),
                  Builder(
                    builder: (ctx) => TextButton(
                      onPressed: () async {
                        confirmed = await CamsoConfirmationDialog.show(
                          ctx,
                          title: 'Confirm Action',
                          message: 'Proceed now?',
                        );
                      },
                      child: const Text('Open Dialog'),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );

        expect(find.text('Loading items...'), findsOneWidget);
        expect(find.text('Nothing here'), findsOneWidget);
        expect(find.text('Request failed'), findsOneWidget);

        await tester.tap(find.text('Browse'));
        await tester.tap(find.text('Retry'));
        expect(actionTriggered, isTrue);
        expect(retryTriggered, isTrue);

        await tester.tap(find.text('Open Dialog'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));
        expect(find.text('Confirm Action'), findsOneWidget);
        await tester.tap(find.text('Confirm'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));
        expect(confirmed, isTrue);
      },
    );
  });

  group('Navigation Consistency & Role-Loading Guards (A, B)', () {
    testWidgets(
      'AdminDashboardScreen and OemPortalScreen show PortalRoleLoadingView instead of unauthorized flash while loading',
      (tester) async {
        final loadingState = _LoadingRoleAppState(roleLoading: true);

        await tester.pumpWidget(
          ChangeNotifierProvider<AppState>.value(
            value: loadingState,
            child: const MaterialApp(home: AdminDashboardScreen()),
          ),
        );
        await tester.pump();
        expect(find.byType(PortalRoleLoadingView), findsOneWidget);
        expect(find.text('Admin access is required.'), findsNothing);

        await tester.pumpWidget(
          ChangeNotifierProvider<AppState>.value(
            value: loadingState,
            child: const MaterialApp(home: OemPortalScreen()),
          ),
        );
        await tester.pump();
        expect(find.byType(PortalRoleLoadingView), findsOneWidget);
        expect(find.text('Sign in as OEM Partner'), findsNothing);
      },
    );

    testWidgets(
      'FeedbackSuccessScreen preserves MainNavigation bottom navigation bar on Back to Home',
      (tester) async {
        final state = AppState(autoInit: false, initialInitialized: true);
        state.setTab(3);

        await tester.pumpWidget(
          ChangeNotifierProvider.value(
            value: state,
            child: const MaterialApp(home: FeedbackSuccessScreen()),
          ),
        );
        await tester.pumpAndSettle();

        final backBtn = find.text('BACK TO HOME');
        await tester.ensureVisible(backBtn);
        await tester.pump();
        await tester.tap(backBtn);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 400));

        expect(state.tab, 0);
        expect(find.byType(MainNavigation), findsOneWidget);
      },
    );

    testWidgets(
      'Unknown route resolves gracefully to ErrorScreen via CamsoApp',
      (tester) async {
        final state = AppState(autoInit: false, initialInitialized: true);

        await tester.pumpWidget(
          ChangeNotifierProvider.value(
            value: state,
            child: const CamsoApp(),
          ),
        );
        // Advance past SplashScreen 2.6s startup timer so no pending timer remains
        await tester.pump(const Duration(seconds: 3));
        await tester.pumpAndSettle();

        final navState = tester.state<NavigatorState>(find.byType(Navigator));
        navState.pushNamed('/non-existent-route-xyz');
        await tester.pumpAndSettle();

        expect(find.byType(ErrorScreen), findsOneWidget);
        expect(find.text('Something Went Wrong'), findsOneWidget);
      },
    );
  });

  group('Responsive Mobile Viewport & Keyboard Inset Stability (J)', () {
    testWidgets(
      'Key form and settings screens render cleanly at 360x640 without overflow',
      (tester) async {
        tester.view.physicalSize = const Size(360, 640);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);

        final state = AppState(autoInit: false, initialInitialized: true);
        final screens = <Widget>[
          const LoginScreen(),
          const RegisterScreen(),
          const ProfileScreen(),
          const SettingsScreen(),
        ];

        for (final screen in screens) {
          await tester.pumpWidget(
            ChangeNotifierProvider.value(
              value: state,
              child: MaterialApp(
                home: MediaQuery(
                  data: const MediaQueryData(
                    size: Size(360, 640),
                    viewInsets: EdgeInsets.only(bottom: 220),
                  ),
                  child: screen,
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
        }
      },
    );
  });
}
