import 'dart:convert';

import 'package:camso_mobile/app.dart';
import 'package:camso_mobile/components/bottom_nav.dart';
import 'package:camso_mobile/core/api/api_client.dart';
import 'package:camso_mobile/core/localization/app_strings.dart';
import 'package:camso_mobile/models/app_role.dart';
import 'package:camso_mobile/models/notification.dart';
import 'package:camso_mobile/screens/bookmarks_screen.dart';
import 'package:camso_mobile/screens/language_screen.dart';
import 'package:camso_mobile/screens/login_screen.dart';
import 'package:camso_mobile/screens/notifications_screen.dart';
import 'package:camso_mobile/screens/profile_screen.dart';
import 'package:camso_mobile/screens/register_screen.dart';
import 'package:camso_mobile/screens/settings_screen.dart';
import 'package:camso_mobile/state/app_state.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _MockHttpClient extends http.BaseClient {
  final Future<http.Response> Function(http.BaseRequest request) handler;

  _MockHttpClient(this.handler);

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

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    ApiClient().setAuthToken(null);
    ApiClient().resetClient();
  });

  tearDown(() {
    ApiClient().setAuthToken(null);
    ApiClient().resetClient();
  });

  group('Login & End-User Registration (A, B, F)', () {
    testWidgets(
      'LoginScreen validates email/password, toggles visibility, and shows 401 failure',
      (tester) async {
        ApiClient().setClientForTesting(
          _MockHttpClient((request) async {
            if (request.url.path == '/api/v1/business-auth/login') {
              return http.Response(
                jsonEncode({'message': 'Invalid email or password.'}),
                401,
                headers: {'content-type': 'application/json'},
              );
            }
            return http.Response(
              jsonEncode({'success': true, 'data': []}),
              200,
              headers: {'content-type': 'application/json'},
            );
          }),
        );

        final state = AppState(autoInit: false, initialInitialized: true);
        await tester.pumpWidget(
          ChangeNotifierProvider.value(
            value: state,
            child: const MaterialApp(home: LoginScreen()),
          ),
        );
        await tester.pumpAndSettle();

        // Enter invalid email -> field error
        await tester.enterText(find.byType(TextField).at(0), 'not-an-email');
        await tester.ensureVisible(find.text('SIGN IN AS DEALER'));
        await tester.tap(find.text('SIGN IN AS DEALER'));
        await tester.pumpAndSettle();

        expect(find.text('Please enter a valid email address.'), findsOneWidget);
        expect(find.text('Please enter your password.'), findsOneWidget);

        // Toggle password visibility
        TextField pwdField = tester.widget<TextField>(find.byType(TextField).at(1));
        expect(pwdField.obscureText, isTrue);
        await tester.tap(find.byIcon(Icons.visibility_outlined));
        await tester.pumpAndSettle();
        pwdField = tester.widget<TextField>(find.byType(TextField).at(1));
        expect(pwdField.obscureText, isFalse);

        // Valid format but wrong credentials -> 401 error banner
        await tester.enterText(find.byType(TextField).at(0), 'dealer@camso.test');
        await tester.enterText(find.byType(TextField).at(1), 'wrongpass');
        await tester.ensureVisible(find.text('SIGN IN AS DEALER'));
        await tester.tap(find.text('SIGN IN AS DEALER'));
        await tester.pumpAndSettle();

        expect(find.text('Invalid email or password.'), findsOneWidget);
        expect(state.loggedIn, isFalse);
      },
    );

    testWidgets(
      'RegisterScreen validates mandatory fields, password rules, handles 409 error, and registers via /auth/register',
      (tester) async {
        bool duplicateMode = true;
        Map<String, dynamic>? lastRegisterBody;

        ApiClient().setClientForTesting(
          _MockHttpClient((request) async {
            if (request.url.path == '/api/v1/auth/register') {
              lastRegisterBody = jsonDecode((request as http.Request).body)
                  as Map<String, dynamic>;
              if (duplicateMode) {
                return http.Response(
                  jsonEncode({
                    'message': 'An account with this email already exists.',
                  }),
                  409,
                  headers: {'content-type': 'application/json'},
                );
              }
              return http.Response(
                jsonEncode({
                  'success': true,
                  'data': {
                    'tokens': {
                      'access_token': 'new_user_token_123',
                      'refresh_token': 'new_refresh_123',
                    },
                    'user': {
                      'id': 'usr_new_1',
                      'email': lastRegisterBody!['email'],
                      'display_name': lastRegisterBody!['display_name'],
                      'preferred_language': 'en',
                    },
                  },
                }),
                201,
                headers: {'content-type': 'application/json'},
              );
            }
            return http.Response(
              jsonEncode({'success': true, 'data': []}),
              200,
              headers: {'content-type': 'application/json'},
            );
          }),
        );

        final state = AppState(autoInit: false, initialInitialized: true);
        await tester.pumpWidget(
          ChangeNotifierProvider.value(
            value: state,
            child: MaterialApp(
              routes: {
                '/profile': (_) => const ProfileScreen(),
                '/login': (_) => const LoginScreen(),
              },
              home: const RegisterScreen(),
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Empty submit validates mandatory fields
        final registerBtn = find.widgetWithText(ElevatedButton, 'CREATE ACCOUNT');
        await tester.ensureVisible(registerBtn);
        await tester.tap(registerBtn);
        await tester.pumpAndSettle();

        expect(find.text('Please enter your email address.'), findsOneWidget);
        expect(find.text('Please enter your password.'), findsOneWidget);
        expect(find.text('Please confirm your password.'), findsOneWidget);

        // Short password and mismatch
        await tester.enterText(find.byType(TextField).at(0), 'Alice Operator');
        await tester.enterText(find.byType(TextField).at(1), 'alice@example.com');
        await tester.enterText(find.byType(TextField).at(2), 'short');
        await tester.enterText(find.byType(TextField).at(3), 'different');
        await tester.ensureVisible(registerBtn);
        await tester.tap(registerBtn);
        await tester.pumpAndSettle();

        expect(
          find.text('Password must be at least 8 characters.'),
          findsOneWidget,
        );
        expect(find.text('Passwords do not match.'), findsOneWidget);

        // Valid input, duplicate email -> 409 error
        await tester.enterText(find.byType(TextField).at(2), 'SecretPass123');
        await tester.enterText(find.byType(TextField).at(3), 'SecretPass123');
        await tester.ensureVisible(registerBtn);
        await tester.tap(registerBtn);
        await tester.pumpAndSettle();

        expect(
          find.text('An account with this email already exists.'),
          findsOneWidget,
        );
        expect(state.loggedIn, isFalse);

        // Retry with non-duplicate -> navigates to ProfileScreen as End User
        duplicateMode = false;
        await tester.ensureVisible(registerBtn);
        await tester.tap(registerBtn);
        await tester.pumpAndSettle();

        expect(state.loggedIn, isTrue);
        expect(state.userDisplayName, 'Alice Operator');
        expect(state.userEmail, 'alice@example.com');
        expect(find.text('Alice Operator'), findsOneWidget);
        expect(find.text('END USER'), findsOneWidget);
      },
    );
  });

  group('Guest Access, Guest & Registered Bookmarks & Sync (C, D, E, F)', () {
    testWidgets(
      'Guest can bookmark products, view BookmarksScreen, remove items, and see empty state',
      (tester) async {
        final state = AppState(autoInit: false, initialInitialized: true);
        expect(state.loggedIn, isFalse);
        expect(state.toggleBookmark('p001'), isTrue);

        await tester.pumpWidget(
          ChangeNotifierProvider.value(
            value: state,
            child: const MaterialApp(home: BookmarksScreen()),
          ),
        );
        await tester.pumpAndSettle();

        // ProductCard displays bookmarked product p001 and guest sync banner
        expect(find.text('SKS S1 Skid Steer Tire'), findsOneWidget);
        expect(
          find.textContaining('Browsing as Guest'),
          findsOneWidget,
        );

        // Remove bookmark -> empty state appears immediately
        state.toggleBookmark('p001');
        await tester.pumpAndSettle();

        expect(find.text('SKS S1 Skid Steer Tire'), findsNothing);
        expect(find.text('No bookmarked products yet'), findsOneWidget);
      },
    );

    testWidgets(
      'Registered user BookmarksScreen displays loading, error/retry, and live products',
      (tester) async {
        bool shouldFail = true;

        ApiClient().setClientForTesting(
          _MockHttpClient((request) async {
            if (request.url.path == '/api/v1/bookmarks') {
              if (shouldFail) {
                return http.Response(
                  jsonEncode({'message': 'Database unavailable'}),
                  500,
                  headers: {'content-type': 'application/json'},
                );
              }
              return http.Response(
                jsonEncode({
                  'success': true,
                  'data': [
                    {
                      'product_id': 'live_p1',
                      'product': {
                        'id': 'live_p1',
                        'name': 'CTL 400 Live Track',
                        'category': 'rubber-tracks',
                        'category_name': 'Rubber Tracks',
                        'pid': 'CTL-400-LIVE',
                      },
                    },
                  ],
                }),
                200,
                headers: {'content-type': 'application/json'},
              );
            }
            return http.Response(
              jsonEncode({'success': true, 'data': []}),
              200,
              headers: {'content-type': 'application/json'},
            );
          }),
        );

        final state = AppState(autoInit: false, initialInitialized: true);
        await state.signIn(
          email: 'user@camso.test',
          password: 'password123',
          role: AppRole.guest,
        ).catchError((_) {});

        // Sign in cleanly using real mock token
        ApiClient().setClientForTesting(
          _MockHttpClient((request) async {
            if (request.url.path == '/api/v1/auth/login') {
              return http.Response(
                jsonEncode({
                  'success': true,
                  'data': {
                    'tokens': {'access_token': 'live_tok_1'},
                    'user': {'id': 'u_1', 'display_name': 'Registered User'},
                  },
                }),
                200,
                headers: {'content-type': 'application/json'},
              );
            }
            if (request.url.path == '/api/v1/bookmarks') {
              if (shouldFail) {
                return http.Response(
                  jsonEncode({'message': 'Database unavailable'}),
                  500,
                  headers: {'content-type': 'application/json'},
                );
              }
              return http.Response(
                jsonEncode({
                  'success': true,
                  'data': [
                    {
                      'product_id': 'live_p1',
                      'product': {
                        'id': 'live_p1',
                        'name': 'CTL 400 Live Track',
                        'category': 'rubber-tracks',
                        'category_name': 'Rubber Tracks',
                        'pid': 'CTL-400-LIVE',
                      },
                    },
                  ],
                }),
                200,
                headers: {'content-type': 'application/json'},
              );
            }
            return http.Response(
              jsonEncode({'success': true, 'data': []}),
              200,
              headers: {'content-type': 'application/json'},
            );
          }),
        );

        await state.signIn(
          email: 'user@camso.test',
          password: 'password123',
          role: AppRole.guest,
        );

        await tester.pumpWidget(
          ChangeNotifierProvider.value(
            value: state,
            child: const MaterialApp(home: BookmarksScreen()),
          ),
        );
        await tester.pumpAndSettle();

        // Error state shown cleanly with Retry
        expect(find.textContaining('Database unavailable'), findsOneWidget);
        expect(find.text('Retry'), findsOneWidget);

        // Retry succeeds -> live product displayed
        shouldFail = false;
        await tester.tap(find.text('Retry'));
        await tester.pumpAndSettle();

        expect(find.text('CTL 400 Live Track'), findsOneWidget);
        expect(find.text('CTL-400-LIVE'), findsOneWidget);
      },
    );

    test(
      'Login preserves guest bookmarks and reports failure truthfully when /bookmarks/sync fails',
      () async {
        bool syncShouldSucceed = false;

        ApiClient().setClientForTesting(
          _MockHttpClient((request) async {
            if (request.url.path == '/api/v1/auth/login') {
              return http.Response(
                jsonEncode({
                  'success': true,
                  'data': {
                    'tokens': {'access_token': 'real_token_sync'},
                    'user': {'id': 'u_sync', 'display_name': 'Sync Tester'},
                  },
                }),
                200,
                headers: {'content-type': 'application/json'},
              );
            }
            if (request.url.path == '/api/v1/bookmarks/sync') {
              if (!syncShouldSucceed) {
                return http.Response(
                  jsonEncode({'message': 'Sync server error'}),
                  500,
                  headers: {'content-type': 'application/json'},
                );
              }
              return http.Response(
                jsonEncode({'success': true, 'data': {'synced_count': 1}}),
                200,
                headers: {'content-type': 'application/json'},
              );
            }
            return http.Response(
              jsonEncode({'success': true, 'data': []}),
              200,
              headers: {'content-type': 'application/json'},
            );
          }),
        );

        final state = AppState(autoInit: false, initialInitialized: true);
        state.toggleBookmark('p001');
        expect(state.isBookmarked('p001'), isTrue);

        // Failed sync must NOT falsely indicate success, and preserves p001
        await state.signIn(
          email: 'sync@camso.test',
          password: 'password123',
          role: AppRole.guest,
        );
        expect(state.loggedIn, isTrue);
        expect(state.lastBookmarkSyncSuccess, isFalse);
        expect(state.bookmarkSyncError, isNotNull);
        expect(state.isBookmarked('p001'), isTrue);

        // Now test successful sync path
        await state.signOut();
        expect(state.isBookmarked('p001'), isTrue);
        syncShouldSucceed = true;

        await state.signIn(
          email: 'sync@camso.test',
          password: 'password123',
          role: AppRole.guest,
        );
        expect(state.lastBookmarkSyncSuccess, isTrue);
        expect(state.lastSyncedBookmarkCount, 1);
        expect(state.bookmarkSyncError, isNull);
        expect(state.isBookmarked('p001'), isTrue);
      },
    );
  });

  group('Profile Screen, Editing, Logout & Guest Entry Points (C, G, H)', () {
    testWidgets(
      'ProfileScreen loads supplied details, edits display name via PATCH /users/me, and confirms logout to Guest',
      (tester) async {
        String currentName = 'Marco Rossi';

        ApiClient().setClientForTesting(
          _MockHttpClient((request) async {
            if (request.url.path == '/api/v1/auth/login') {
              return http.Response(
                jsonEncode({
                  'success': true,
                  'data': {
                    'tokens': {'access_token': 'live_prof_token'},
                    'user': {
                      'id': 'u_prof',
                      'email': 'marco@ceat.test',
                      'display_name': currentName,
                    },
                  },
                }),
                200,
                headers: {'content-type': 'application/json'},
              );
            }
            if (request.url.path == '/api/v1/users/me' &&
                request.method == 'GET') {
              return http.Response(
                jsonEncode({
                  'success': true,
                  'data': {
                    'id': 'u_prof',
                    'email': 'marco@ceat.test',
                    'phone': '+39 02 1234567',
                    'display_name': currentName,
                    'created_at': '2026-08-15T10:00:00.000Z',
                  },
                }),
                200,
                headers: {'content-type': 'application/json'},
              );
            }
            if (request.url.path == '/api/v1/users/me' &&
                request.method == 'PATCH') {
              final body = jsonDecode((request as http.Request).body)
                  as Map<String, dynamic>;
              currentName = body['display_name']?.toString() ?? currentName;
              return http.Response(
                jsonEncode({
                  'success': true,
                  'data': {'display_name': currentName},
                }),
                200,
                headers: {'content-type': 'application/json'},
              );
            }
            return http.Response(
              jsonEncode({'success': true, 'data': []}),
              200,
              headers: {'content-type': 'application/json'},
            );
          }),
        );

        final state = AppState(autoInit: false, initialInitialized: true);
        await state.signIn(
          email: 'marco@ceat.test',
          password: 'password123',
          role: AppRole.guest,
        );

        await tester.pumpWidget(
          ChangeNotifierProvider.value(
            value: state,
            child: const MaterialApp(home: ProfileScreen()),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Marco Rossi'), findsOneWidget);
        expect(find.text('marco@ceat.test'), findsOneWidget);
        expect(find.text('+39 02 1234567'), findsOneWidget);
        expect(find.textContaining('Aug 15, 2026'), findsOneWidget);

        // Open Edit Profile dialog, validate empty input, then save new name
        await tester.tap(find.byIcon(Icons.edit_outlined));
        await tester.pumpAndSettle();

        await tester.enterText(find.byType(TextField).last, '   ');
        await tester.tap(find.text('SAVE'));
        await tester.pumpAndSettle();
        expect(find.text('Display name cannot be empty.'), findsOneWidget);

        await tester.enterText(find.byType(TextField).last, 'Marco V.');
        await tester.tap(find.text('SAVE'));
        await tester.pumpAndSettle();

        expect(state.userDisplayName, 'Marco V.');
        expect(find.text('Marco V.'), findsOneWidget);

        // Wait for edit-success SnackBar to dismiss, then scroll to SIGN OUT
        await tester.pump(const Duration(seconds: 5));
        await tester.pumpAndSettle();
        final signOutBtn = find.text('SIGN OUT');
        await tester.scrollUntilVisible(signOutBtn, 250);
        await tester.pumpAndSettle();
        await tester.tap(signOutBtn);
        await tester.pumpAndSettle();

        expect(find.text('Log out of account?'), findsOneWidget);
        await tester.tap(find.text('Log Out'));
        await tester.pumpAndSettle();

        expect(state.loggedIn, isFalse);
        expect(find.text('Browsing as Guest'), findsOneWidget);
        expect(find.text('CREATE ACCOUNT'), findsOneWidget);
      },
    );
  });

  group('Settings, Language Persistence & Multilingual UI (I, J, K, L, M, N)',
      () {
    testWidgets(
      'LanguageScreen displays all 4 languages safely from API, updates UI, and persists selection across restart',
      (tester) async {
        ApiClient().setClientForTesting(
          _MockHttpClient((request) async {
            if (request.url.path == '/api/v1/languages') {
              return http.Response(
                jsonEncode({
                  'success': true,
                  'data': [
                    {'code': 'en', 'name': 'English', 'native_name': 'English'},
                    {'code': 'fr', 'name': 'French', 'native_name': 'Français'},
                    {'code': 'de', 'name': 'German', 'native_name': 'Deutsch'},
                    {'code': 'it', 'name': 'Italian', 'native_name': 'Italiano'},
                  ],
                }),
                200,
                headers: {'content-type': 'application/json'},
              );
            }
            return http.Response(
              jsonEncode({'success': true, 'data': []}),
              200,
              headers: {'content-type': 'application/json'},
            );
          }),
        );

        final state = AppState(autoInit: false, initialInitialized: true);
        await tester.pumpWidget(
          ChangeNotifierProvider.value(
            value: state,
            child: const MaterialApp(home: LanguageScreen()),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Français'), findsOneWidget);
        expect(find.text('Deutsch'), findsOneWidget);
        expect(find.text('Italiano'), findsOneWidget);

        await tester.tap(find.text('French'));
        await tester.pumpAndSettle();

        expect(state.language, 'fr');
        expect(find.text('LANGUE'), findsOneWidget);
        expect(find.text('ENREGISTRER'), findsOneWidget);

        // Verify preference retained when a fresh AppState initializes
        await tester.runAsync(() async {
          final reopened = AppState();
          await Future<void>.delayed(const Duration(milliseconds: 120));
          expect(reopened.language, 'fr');
          expect(reopened.tr('nav_products'), 'Produits');
          reopened.dispose();
        });
      },
    );

    testWidgets(
      'SettingsScreen displays selected language, persists notification & privacy toggles, and handles save errors',
      (tester) async {
        final state = AppState(autoInit: false, initialInitialized: true);
        state.setLanguage('de');

        await tester.pumpWidget(
          ChangeNotifierProvider.value(
            value: state,
            child: const MaterialApp(home: SettingsScreen()),
          ),
        );
        await tester.pumpAndSettle();

        // Localized German headings and dynamic active language label
        expect(find.text('EINSTELLUNGEN'), findsOneWidget);
        expect(find.text('BENACHRICHTIGUNGEN'), findsOneWidget);
        expect(find.text('DATENSCHUTZ'), findsOneWidget);

        Finder toggleFor(String label) => find.descendant(
              of: find.ancestor(
                of: find.text(label),
                matching: find.byType(Row),
              ),
              matching: find.byType(GestureDetector),
            );

        // Toggle Promotions (currently false -> true)
        expect(state.prefPromotions, isFalse);
        await tester.tap(toggleFor('Aktionen'));
        await tester.pumpAndSettle();
        expect(state.prefPromotions, isTrue);

        // Dismiss SnackBar before tapping lower Crash Reports toggle
        await tester.pump(const Duration(seconds: 2));
        await tester.pumpAndSettle();
        await tester.scrollUntilVisible(find.text('Absturzberichte'), 150);
        await tester.pumpAndSettle();
        await tester.tap(toggleFor('Absturzberichte'));
        await tester.pumpAndSettle();
        expect(state.prefCrashReports, isFalse);

        // Scroll down to verify active selected language label in Application section
        await tester.scrollUntilVisible(find.text('Deutsch'), 200);
        expect(find.text('Deutsch'), findsOneWidget);

        // Reopen AppState -> notification & privacy preferences persisted
        await tester.runAsync(() async {
          final reopened = AppState();
          await Future<void>.delayed(const Duration(milliseconds: 120));
          expect(reopened.prefPromotions, isTrue);
          expect(reopened.prefCrashReports, isFalse);
          reopened.dispose();
        });

        // If backend preference callback rejects, toggle reverts cleanly
        state.onSavePreferences = (_) async => false;
        await tester.scrollUntilVisible(find.text('Nutzungsanalyse'), -200);
        await tester.pump(const Duration(seconds: 2));
        await tester.pumpAndSettle();
        await tester.tap(toggleFor('Nutzungsanalyse'));
        await tester.pumpAndSettle();
        expect(state.prefUsageAnalytics, isTrue);
        expect(
          find.text(state.tr('set_pref_save_failed')),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'AppStrings covers EN/FR/DE/IT and localizes navigation tabs and notification dates',
      (tester) async {
        for (final lang in AppStrings.supportedLanguages) {
          expect(AppStrings.tr('header_settings', lang), isNot(equals('header_settings')));
          expect(AppStrings.tr('nav_calculators', lang), isNot(equals('nav_calculators')));
          expect(AppStrings.tr('auth_register_btn', lang), isNot(equals('auth_register_btn')));
        }

        expect(
          AppStrings.formatDate(DateTime(2026, 8, 15), 'en'),
          'Aug 15, 2026',
        );
        expect(
          AppStrings.formatDate(DateTime(2026, 8, 15), 'fr'),
          '15 août 2026',
        );
        expect(
          AppStrings.formatDate(DateTime(2026, 8, 15), 'de'),
          '15. Aug 2026',
        );
        expect(
          AppStrings.formatDate(DateTime(2026, 8, 15), 'it'),
          '15 ago 2026',
        );

        final state = AppState(autoInit: false, initialInitialized: true);
        state.setLanguage('it');
        state.notificationItems = [
          AppNotification(
            id: 'n1',
            title: 'Test Notice',
            body: 'Body',
            type: 'UPDATE',
            date: '2026-08-15T14:30:00.000Z',
            icon: 'update',
            isRead: false,
          ),
        ];

        await tester.pumpWidget(
          ChangeNotifierProvider.value(
            value: state,
            child: MaterialApp(
              home: Scaffold(
                body: const NotificationsScreen(),
                bottomNavigationBar: const CamsoBottomNav(),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('NOTIFICHE'), findsOneWidget);
        expect(find.text('Segna tutto letto'), findsOneWidget);
        expect(find.textContaining('15 ago 2026'), findsOneWidget);
        expect(find.text('Prodotti'), findsOneWidget);
        expect(find.text('Cerca'), findsOneWidget);
        expect(find.text('Supporto'), findsOneWidget);
        expect(find.text('Calcolatori'), findsOneWidget);

        // Also check MainNavigation builds cleanly in Italian
        await tester.pumpWidget(
          ChangeNotifierProvider.value(
            value: state,
            child: const MaterialApp(home: MainNavigation()),
          ),
        );
        await tester.pump(const Duration(milliseconds: 50));
        expect(find.text('Calcolatori'), findsOneWidget);
      },
    );
  });
}
