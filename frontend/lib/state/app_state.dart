import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/analytics/analytics_service.dart';
import '../core/api/api_client.dart';
import '../core/auth/auth_service.dart';
import '../core/auth/auth_session.dart';
import '../core/localization/app_strings.dart';
import '../core/permissions/permission_service.dart';
import '../data/mock_data.dart';
import '../models/app_role.dart';
import '../models/document.dart';
import '../models/notification.dart';
import '../models/product.dart';
import '../repositories/bookmark_repository.dart';
import '../repositories/document_repository.dart';
import '../repositories/notification_repository.dart';
import '../repositories/product_repository.dart';
import '../repositories/search_repository.dart';
import '../repositories/content_repository.dart';
import '../services/document_download_service.dart';
import '../services/push_notification_service.dart';

/// Central application state manager.
///
/// Unifies authentication session, role-based permissions, and data repositories.
/// Ready for backend integration via the [AuthService] and repositories.
class AppState extends ChangeNotifier {
  AppState({
    DocumentRepository? documentRepository,
    DocumentDownloadService? documentDownloadService,
    ContentRepository? contentRepository,
    NotificationRepository? notificationRepository,
    bool autoInit = true,
    bool? initialInitialized,
  })  : documentRepository = documentRepository ?? DocumentRepository(),
        documentDownloadService =
            documentDownloadService ?? DocumentDownloadService(),
        contentRepository = contentRepository ?? ContentRepository(),
        notificationRepository =
            notificationRepository ?? NotificationRepository() {
    this.documentDownloadService.addListener(_onDownloadServiceChanged);
    if (autoInit) {
      _initialized = initialInitialized ?? false;
      _initFuture = _init();
    } else {
      _initialized = initialInitialized ?? true;
    }
  }

  // --- Services and Repositories ---
  final AuthService authService = AuthService();
  final ProductRepository productRepository = ProductRepository();
  final DocumentRepository documentRepository;
  final DocumentDownloadService documentDownloadService;
  final NotificationRepository notificationRepository;
  final SearchRepository searchRepository = SearchRepository();
  final BookmarkRepository bookmarkRepository = BookmarkRepository();
  final ContentRepository contentRepository;

  bool documentsLoading = false;
  String? documentsError;

  void _onDownloadServiceChanged() {
    notifyListeners();
  }

  @override
  void dispose() {
    documentDownloadService.removeListener(_onDownloadServiceChanged);
    documentDownloadService.dispose();
    super.dispose();
  }

  // --- Preference Keys ---
  static const String languagePrefKey = 'camso_preferred_language';
  static const String prefProductUpdatesKey = 'camso_pref_product_updates';
  static const String prefTechnicalBulletinsKey =
      'camso_pref_technical_bulletins';
  static const String prefPromotionsKey = 'camso_pref_promotions';
  static const String prefDealerAlertsKey = 'camso_pref_dealer_alerts';
  static const String prefUsageAnalyticsKey = 'camso_pref_usage_analytics';
  static const String prefCrashReportsKey = 'camso_pref_crash_reports';

  /// Optional integration hook for persisting notification/privacy settings
  /// when a backend preferences API is connected by Person 4.
  Future<bool> Function(Map<String, bool> prefs)? onSavePreferences;

  // --- State Variables ---
  int tab = 0;
  String language = 'en';
  bool _initialized = false;
  Future<void>? _initFuture;
  bool get isInitialized => _initialized;
  Future<void>? get initFuture => _initFuture;
  bool get isRoleLoading => !_initialized;
  bool liveProductsLoaded = false;
  bool liveCategoriesLoaded = false;

  bool prefProductUpdates = true;
  bool prefTechnicalBulletins = true;
  bool prefPromotions = false;
  bool prefDealerAlerts = true;
  bool prefUsageAnalytics = true;
  bool prefCrashReports = true;

  bool bookmarkSyncing = false;
  bool? lastBookmarkSyncSuccess;
  String? bookmarkSyncError;
  int lastSyncedBookmarkCount = 0;

  bool profileLoading = false;
  String? profileError;
  DateTime? profileCreatedAt;

  AuthSession? _session;
  AuthSession? get session => _session;

  AppRole get role => _session?.role ?? AppRole.guest;
  bool get loggedIn => _session != null && !_session!.isGuest;
  bool get isEndUserSession => loggedIn && role == AppRole.guest;
  String get businessRole =>
      isEndUserSession ? 'end_user' : role.id;
  String get roleLabel =>
      isEndUserSession ? tr('prof_end_user_role') : role.label;
  String get userDisplayName => _session?.displayName ?? (loggedIn ? 'User' : 'Guest');
  String? get userEmail => _session?.email;
  String? get userPhone => _session?.phone;
  String? get organizationName => _session?.organizationName;
  String? get organizationCode => _session?.organizationCode;

  PermissionService get permissions => PermissionService(role);

  final Set<String> bookmarks = <String>{};
  final List<String> recent = List<String>.from(recentSearches);
  late List<AppNotification> notificationItems = List<AppNotification>.from(notifications);
  late List<Document> documentItems = List<Document>.from(documents);
  late List<Product> productItems = List<Product>.from(products);
  late List<Map<String, dynamic>> categoryItems = List<Map<String, dynamic>>.from(categories);

  int get unreadCount => notificationItems.where((n) => !n.isRead).length;

  Future<void> _init() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final savedLang = prefs.getString(languagePrefKey);
      if (savedLang != null &&
          AppStrings.supportedLanguages.contains(savedLang)) {
        language = savedLang;
      }
      prefProductUpdates = prefs.getBool(prefProductUpdatesKey) ?? true;
      prefTechnicalBulletins =
          prefs.getBool(prefTechnicalBulletinsKey) ?? true;
      prefPromotions = prefs.getBool(prefPromotionsKey) ?? false;
      prefDealerAlerts = prefs.getBool(prefDealerAlertsKey) ?? true;
      prefUsageAnalytics = prefs.getBool(prefUsageAnalyticsKey) ?? true;
      prefCrashReports = prefs.getBool(prefCrashReportsKey) ?? true;
    } catch (_) {}

    final restored = await authService.restoreSession();
    if (restored != null) {
      _session = restored;
      if (language == 'en' &&
          AppStrings.supportedLanguages.contains(restored.preferredLanguage)) {
        language = restored.preferredLanguage;
      }
    } else {
      _session = AuthSession.guest();
    }

    await documentDownloadService.init();

    final isDemo = _session?.accessToken?.startsWith('demo_mode_') == true;
    // Load account-isolated local bookmarks first
    final localGuestIds = await bookmarkRepository.loadLocalGuestBookmarks();
    if (!loggedIn) {
      if (localGuestIds.isNotEmpty) {
        bookmarks.addAll(localGuestIds);
      }
      // Attempt live guest bookmark bootstrap without blocking startup
      try {
        final hasLiveGuestToken = _session?.accessToken != null &&
            !ApiClient.isFakeLocalToken(_session?.accessToken);
        if (hasLiveGuestToken) {
          final ids = await bookmarkRepository.getBookmarks();
          bookmarks
            ..clear()
            ..addAll(ids);
          if (localGuestIds.isNotEmpty) {
            bookmarks.addAll(localGuestIds);
          }
        }
      } catch (_) {}
    } else if (isDemo && _session != null) {
      final demoIds =
          await bookmarkRepository.loadLocalAccountBookmarks(_session!.userId);
      bookmarks
        ..clear()
        ..addAll(demoIds);
    } else {
      try {
        final ids = await bookmarkRepository.getBookmarks();
        bookmarks
          ..clear()
          ..addAll(ids);
      } catch (_) {}
    }

    try {
      final notifs = await notificationRepository.getNotifications();
      if (notifs.isNotEmpty) {
        notificationItems = notifs;
      }
    } catch (_) {}

    documentsLoading = true;
    try {
      final docs = await documentRepository.getDocuments(pageSize: 100);
      documentsError = null;
      if (docs.isNotEmpty) {
        documentItems = docs;
      }
    } catch (e) {
      documentsError = e.toString();
    } finally {
      documentsLoading = false;
    }

    try {
      final prods = await productRepository.getProducts(pageSize: 100);
      if (prods.isNotEmpty) {
        productItems = prods;
        liveProductsLoaded = true;
      }
    } catch (_) {}

    try {
      final cats = await productRepository.getCategories();
      if (cats.isNotEmpty) {
        categoryItems = cats;
        liveCategoriesLoaded = true;
      }
    } catch (_) {}

    try {
      final prefs = await SharedPreferences.getInstance();
      final deviceId = prefs.getString(AuthService.guestDeviceIdKey) ?? _session?.userId;
      await AnalyticsService().setCollectionEnabled(prefUsageAnalytics);
      if (deviceId != null && deviceId.isNotEmpty) {
        String? fcmToken;
        final push = PushNotificationService();
        if (push.isReady) {
          fcmToken = await push.init(
            onToken: (newToken) async {
              await notificationRepository.registerDevice(
                deviceId: deviceId,
                platform: defaultTargetPlatform == TargetPlatform.iOS ? 'IOS' : 'ANDROID',
                appVersion: '1.0.0',
                fcmToken: newToken,
              );
            },
            onForegroundMessage: (_) {
              unawaited(
                notificationRepository.getNotifications().then((notifs) {
                  if (notifs.isNotEmpty) {
                    notificationItems = notifs;
                    notifyListeners();
                  }
                }).catchError((_) {}),
              );
            },
          );
        }
        await notificationRepository.registerDevice(
          deviceId: deviceId,
          platform: defaultTargetPlatform == TargetPlatform.iOS ? 'IOS' : 'ANDROID',
          appVersion: '1.0.0',
          fcmToken: fcmToken,
        );
      }
    } catch (_) {}

    _initialized = true;
    notifyListeners();
  }


  void setTab(int value) {
    if (value < 0 || value > 4 || tab == value) return;
    tab = value;
    const tabNames = ['home', 'products', 'search', 'support', 'calculators'];
    unawaited(AnalyticsService().logScreenView(tabNames[value]));
    notifyListeners();
  }

  void setLanguage(String code) {
    if (!AppStrings.supportedLanguages.contains(code)) return;
    if (language == code) return;
    language = code;
    _persistLanguage(code);
    notifyListeners();
  }

  Future<void> _persistLanguage(String code) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(languagePrefKey, code);
    } catch (_) {}
  }

  Future<bool> syncLanguagePreference(String code) async {
    if (!AppStrings.supportedLanguages.contains(code)) return false;
    language = code;
    notifyListeners();
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(languagePrefKey, code);
    } catch (_) {
      return false;
    }

    final isEndUserJwt = loggedIn &&
        (role == AppRole.guest || role == AppRole.employee) &&
        _session?.accessToken != null &&
        !_session!.accessToken!.startsWith('demo_mode_');
    if (isEndUserJwt) {
      try {
        final res = await ApiClient().patch(
          '/users/me',
          body: {'preferred_language': code},
          timeout: const Duration(seconds: 3),
        );
        if (res.isSuccess && _session != null) {
          _session = AuthSession(
            userId: _session!.userId,
            email: _session!.email,
            displayName: _session!.displayName,
            role: _session!.role,
            organizationName: _session!.organizationName,
            organizationCode: _session!.organizationCode,
            accessToken: _session!.accessToken,
            refreshToken: _session!.refreshToken,
            isGuest: _session!.isGuest,
            phone: _session!.phone,
            preferredLanguage: code,
          );
          await authService.saveSession(_session!);
          notifyListeners();
        }
      } catch (_) {}
    }
    return true;
  }

  Future<bool> updateNotificationPreference({
    bool? productUpdates,
    bool? technicalBulletins,
    bool? promotions,
    bool? dealerAlerts,
  }) async {
    final prevProduct = prefProductUpdates;
    final prevTechnical = prefTechnicalBulletins;
    final prevPromotions = prefPromotions;
    final prevDealer = prefDealerAlerts;

    if (productUpdates != null) prefProductUpdates = productUpdates;
    if (technicalBulletins != null) prefTechnicalBulletins = technicalBulletins;
    if (promotions != null) prefPromotions = promotions;
    if (dealerAlerts != null) prefDealerAlerts = dealerAlerts;
    notifyListeners();

    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(prefProductUpdatesKey, prefProductUpdates);
      await prefs.setBool(prefTechnicalBulletinsKey, prefTechnicalBulletins);
      await prefs.setBool(prefPromotionsKey, prefPromotions);
      await prefs.setBool(prefDealerAlertsKey, prefDealerAlerts);

      if (onSavePreferences != null) {
        final ok = await onSavePreferences!(_currentPreferencesMap());
        if (!ok) {
          prefProductUpdates = prevProduct;
          prefTechnicalBulletins = prevTechnical;
          prefPromotions = prevPromotions;
          prefDealerAlerts = prevDealer;
          notifyListeners();
          return false;
        }
      }
      return true;
    } catch (_) {
      prefProductUpdates = prevProduct;
      prefTechnicalBulletins = prevTechnical;
      prefPromotions = prevPromotions;
      prefDealerAlerts = prevDealer;
      notifyListeners();
      return false;
    }
  }

  Future<bool> updatePrivacyPreference({
    bool? usageAnalytics,
    bool? crashReports,
  }) async {
    final prevAnalytics = prefUsageAnalytics;
    final prevCrash = prefCrashReports;

    if (usageAnalytics != null) prefUsageAnalytics = usageAnalytics;
    if (crashReports != null) prefCrashReports = crashReports;
    notifyListeners();

    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(prefUsageAnalyticsKey, prefUsageAnalytics);
      await prefs.setBool(prefCrashReportsKey, prefCrashReports);

      if (usageAnalytics != null) {
        unawaited(AnalyticsService().setCollectionEnabled(prefUsageAnalytics));
      }
      if (onSavePreferences != null) {
        final ok = await onSavePreferences!(_currentPreferencesMap());
        if (!ok) {
          prefUsageAnalytics = prevAnalytics;
          prefCrashReports = prevCrash;
          notifyListeners();
          return false;
        }
      }
      return true;
    } catch (_) {
      prefUsageAnalytics = prevAnalytics;
      prefCrashReports = prevCrash;
      notifyListeners();
      return false;
    }
  }

  Map<String, bool> _currentPreferencesMap() => {
        'productUpdates': prefProductUpdates,
        'technicalBulletins': prefTechnicalBulletins,
        'promotions': prefPromotions,
        'dealerAlerts': prefDealerAlerts,
        'usageAnalytics': prefUsageAnalytics,
        'crashReports': prefCrashReports,
      };

  /// Translate a key based on current active language.
  String tr(String key) => AppStrings.tr(key, language);

  /// Translate a key with placeholder parameter substitution.
  String trFormat(String key, Map<String, String> params) =>
      AppStrings.trFormat(key, params, language);

  /// Locale-aware date formatting helper.
  String formatDate(DateTime date) => AppStrings.formatDate(date, language);

  /// Locale-aware ISO date string formatting helper.
  String formatDateString(String raw) =>
      AppStrings.formatDateString(raw, language);

  // --- Authentication Actions ---

  /// Sign in with specific role and credentials.
  Future<void> signIn({
    required String email,
    required String password,
    required AppRole role,
  }) async {
    final previousSession = _session;
    final wasGuestSession = previousSession == null || previousSession.isGuest;
    final guestBookmarks =
        wasGuestSession ? Set<String>.from(bookmarks) : const <String>{};

    final session = await authService.login(
      email: email,
      password: password,
      role: role,
    );
    _session = session;
    profileError = null;
    bookmarks.clear();
    bookmarkRepository.clearCache();

    await _syncGuestBookmarksAfterAuth(guestBookmarks, previousSession);
    notifyListeners();
  }

  /// Register a new End-User account using existing /auth/register contract
  /// or an injected Person 4 registration handler.
  Future<void> registerEndUser({
    required String email,
    required String password,
    String? displayName,
    Future<AuthSession> Function({
      required String email,
      required String password,
      String? displayName,
      required String preferredLanguage,
    })? onRegister,
  }) async {
    final cleanEmail = email.trim().toLowerCase();
    final cleanName = displayName?.trim() ?? '';
    final previousSession = _session;
    final wasGuestSession = previousSession == null || previousSession.isGuest;
    final guestBookmarks =
        wasGuestSession ? Set<String>.from(bookmarks) : const <String>{};

    late final AuthSession newSession;
    if (onRegister != null) {
      newSession = await onRegister(
        email: cleanEmail,
        password: password,
        displayName: cleanName.isEmpty ? null : cleanName,
        preferredLanguage: language,
      );
    } else {
      final body = <String, dynamic>{
        'email': cleanEmail,
        'password': password,
        'preferred_language': language,
      };
      if (cleanName.isNotEmpty) {
        body['display_name'] = cleanName;
      }

      final res = await ApiClient().post(
        '/auth/register',
        body: body,
        timeout: const Duration(seconds: 5),
      );

      if (!res.isSuccess) {
        throw AuthException(
          res.errorMessage ?? tr('auth_register_failed'),
          statusCode: res.statusCode,
        );
      }

      final data = res.data;
      if (data is! Map) {
        throw AuthException(tr('auth_register_failed'), statusCode: 500);
      }

      String? accessToken;
      String? refreshToken;
      if (data['tokens'] is Map) {
        final tokensMap = data['tokens'] as Map;
        accessToken = tokensMap['access_token']?.toString() ??
            tokensMap['accessToken']?.toString();
        refreshToken = tokensMap['refresh_token']?.toString() ??
            tokensMap['refreshToken']?.toString();
      }
      accessToken ??= data['access_token']?.toString() ??
          data['accessToken']?.toString() ??
          data['token']?.toString();
      refreshToken ??=
          data['refresh_token']?.toString() ?? data['refreshToken']?.toString();

      if (accessToken == null || accessToken.isEmpty) {
        throw AuthException(tr('auth_register_failed'), statusCode: 500);
      }

      final userObj = data['user'] is Map ? data['user'] as Map : const {};
      final resolvedName = userObj['display_name']?.toString().trim();
      final fallbackName = cleanName.isNotEmpty
          ? cleanName
          : cleanEmail.split('@').first;

      newSession = AuthSession(
        userId: userObj['id']?.toString() ?? 'usr_${cleanEmail.hashCode.abs()}',
        email: userObj['email']?.toString() ?? cleanEmail,
        displayName: (resolvedName != null && resolvedName.isNotEmpty)
            ? resolvedName
            : fallbackName,
        role: AppRole.guest,
        organizationName: null,
        organizationCode: 'END_USER',
        accessToken: accessToken,
        refreshToken: refreshToken,
        isGuest: false,
        phone: userObj['phone']?.toString(),
        preferredLanguage:
            userObj['preferred_language']?.toString() ?? language,
      );
      ApiClient().setAuthToken(accessToken);
      await authService.saveSession(newSession);
    }

    _session = newSession;
    profileError = null;
    bookmarks.clear();
    bookmarkRepository.clearCache();
    await _syncGuestBookmarksAfterAuth(guestBookmarks, previousSession);
    notifyListeners();
  }

  /// One-click quick demo sign in for testing any of the 6 roles.
  Future<void> signInAsDemo(AppRole role) async {
    final previousSession = _session;
    final wasGuestSession = previousSession == null || previousSession.isGuest;
    final guestBookmarks =
        wasGuestSession ? Set<String>.from(bookmarks) : const <String>{};

    final session = await authService.loginAsDemoRole(role);
    _session = session;
    profileError = null;
    bookmarks.clear();
    bookmarkRepository.clearCache();

    await _syncGuestBookmarksAfterAuth(guestBookmarks, previousSession);
    notifyListeners();
  }

  Future<void> _syncGuestBookmarksAfterAuth(
    Set<String> guestBookmarks,
    AuthSession? previousSession,
  ) async {
    bookmarkSyncError = null;
    lastSyncedBookmarkCount = 0;

    final isDemo = _session?.accessToken?.startsWith('demo_mode_') == true;
    if (isDemo && _session != null) {
      final accountScope = _session!.userId;
      final existingAccountIds =
          await bookmarkRepository.loadLocalAccountBookmarks(accountScope);
      bookmarks
        ..clear()
        ..addAll(existingAccountIds);
      if (guestBookmarks.isNotEmpty) {
        bookmarks.addAll(guestBookmarks);
        await bookmarkRepository.saveLocalAccountBookmarks(
            accountScope, bookmarks);
        await bookmarkRepository.saveLocalGuestBookmarks(const <String>{});
        lastBookmarkSyncSuccess = true;
        lastSyncedBookmarkCount = guestBookmarks.length;
      } else {
        lastBookmarkSyncSuccess = null;
      }
      return;
    }

    if (guestBookmarks.isEmpty) {
      try {
        final serverIds = await bookmarkRepository.getBookmarks();
        bookmarks
          ..clear()
          ..addAll(serverIds);
      } catch (_) {}
      lastBookmarkSyncSuccess = null;
      return;
    }

    bookmarkSyncing = true;
    notifyListeners();

    final synced = await bookmarkRepository.syncBookmarks(
      guestBookmarks,
      guestToken: previousSession?.isGuest == true
          ? previousSession?.accessToken
          : null,
      deviceId: previousSession?.userId,
    );

    bookmarkSyncing = false;
    if (synced) {
      bookmarks.addAll(guestBookmarks);
      try {
        final serverIds = await bookmarkRepository.getBookmarks();
        bookmarks.addAll(serverIds);
      } catch (_) {}
      await bookmarkRepository.saveLocalGuestBookmarks(const <String>{});
      lastBookmarkSyncSuccess = true;
      lastSyncedBookmarkCount = guestBookmarks.length;
      bookmarkSyncError = null;
    } else {
      // Preserve guest bookmarks locally without falsely claiming sync succeeded
      bookmarks.addAll(guestBookmarks);
      await bookmarkRepository.saveLocalGuestBookmarks(guestBookmarks);
      lastBookmarkSyncSuccess = false;
      lastSyncedBookmarkCount = 0;
      bookmarkSyncError = tr('bm_sync_failed');
    }
  }

  /// Start or reset to guest session.
  Future<void> continueAsGuest() async {
    final session = await authService.startGuestSession();
    _session = session;
    profileError = null;
    bookmarks.clear();
    bookmarkRepository.clearCache();
    final localGuest = await bookmarkRepository.loadLocalGuestBookmarks();
    bookmarks.addAll(localGuest);
    final hasLiveGuestToken = _session?.accessToken != null &&
        !ApiClient.isFakeLocalToken(_session?.accessToken);
    if (hasLiveGuestToken) {
      try {
        final serverGuestIds = await bookmarkRepository.getBookmarks();
        bookmarks.addAll(serverGuestIds);
      } catch (_) {}
    }
    notifyListeners();
  }

  /// Sign out and return to Guest session.
  Future<void> signOut() async {
    await authService.logout();
    _session = AuthSession.guest();
    profileCreatedAt = null;
    profileError = null;
    lastBookmarkSyncSuccess = null;
    bookmarkSyncError = null;
    lastSyncedBookmarkCount = 0;
    bookmarks.clear();
    bookmarkRepository.clearCache();
    final localGuest = await bookmarkRepository.loadLocalGuestBookmarks();
    bookmarks.addAll(localGuest);
    tab = 0;
    notifyListeners();
  }

  /// Refresh profile details from backend endpoints where supported.
  Future<void> refreshUserProfile() async {
    if (!loggedIn || _session == null) return;
    if (_session!.accessToken?.startsWith('demo_mode_') == true) {
      profileError = null;
      return;
    }

    profileLoading = true;
    profileError = null;
    notifyListeners();

    try {
      String endpoint;
      if (role == AppRole.admin) {
        endpoint = '/admin-auth/me';
      } else if (role == AppRole.dealer ||
          role == AppRole.distributor ||
          role == AppRole.oemPartner) {
        endpoint = '/business/organization';
      } else {
        endpoint = '/users/me';
      }

      final res = await ApiClient().get(
        endpoint,
        timeout: const Duration(seconds: 4),
      );
      if (!res.isSuccess) {
        profileError = res.errorMessage ?? tr('prof_refresh_error');
        profileLoading = false;
        notifyListeners();
        return;
      }

      final data = res.data;
      if (data is Map) {
        final userObj = (data['user'] is Map)
            ? data['user'] as Map
            : (data['admin'] is Map)
                ? data['admin'] as Map
                : data;

        final nextName = userObj['display_name']?.toString().trim() ??
            userObj['name']?.toString().trim();
        final nextEmail = userObj['email']?.toString().trim();
        final nextPhone = userObj['phone']?.toString().trim();
        final nextLang = userObj['preferred_language']?.toString().trim();
        final createdRaw = userObj['created_at']?.toString();
        if (createdRaw != null) {
          profileCreatedAt = DateTime.tryParse(createdRaw);
        }

        String? nextOrgName = _session!.organizationName;
        String? nextOrgCode = _session!.organizationCode;
        if (endpoint == '/business/organization') {
          nextOrgName = data['name']?.toString() ?? nextOrgName;
          nextOrgCode = data['type']?.toString() ?? nextOrgCode;
        } else if (userObj['organization'] is Map) {
          nextOrgName =
              userObj['organization']['name']?.toString() ?? nextOrgName;
          nextOrgCode =
              userObj['organization']['type']?.toString() ?? nextOrgCode;
        }

        _session = AuthSession(
          userId: _session!.userId,
          email: (nextEmail != null && nextEmail.isNotEmpty)
              ? nextEmail
              : _session!.email,
          displayName: (nextName != null && nextName.isNotEmpty)
              ? nextName
              : _session!.displayName,
          role: _session!.role,
          organizationName: nextOrgName,
          organizationCode: nextOrgCode,
          accessToken: _session!.accessToken,
          refreshToken: _session!.refreshToken,
          isGuest: _session!.isGuest,
          phone: (nextPhone != null && nextPhone.isNotEmpty)
              ? nextPhone
              : _session!.phone,
          preferredLanguage: (nextLang != null &&
                  AppStrings.supportedLanguages.contains(nextLang))
              ? nextLang
              : _session!.preferredLanguage,
        );
        await authService.saveSession(_session!);
      }
      profileLoading = false;
      notifyListeners();
    } catch (_) {
      profileError = tr('prof_refresh_error');
      profileLoading = false;
      notifyListeners();
    }
  }

  /// Update display name where supported (/users/me).
  Future<void> updateProfileDisplayName(String displayName) async {
    final trimmed = displayName.trim();
    if (trimmed.isEmpty) {
      throw AuthException(tr('prof_edit_name_required'), statusCode: 400);
    }
    if (trimmed.length > 100) {
      throw AuthException(tr('auth_display_name_max'), statusCode: 400);
    }
    if (!loggedIn || _session == null) {
      throw AuthException(tr('prof_edit_failed'), statusCode: 401);
    }

    final isDemo = _session!.accessToken?.startsWith('demo_mode_') == true;
    if (!isDemo) {
      final res = await ApiClient().patch(
        '/users/me',
        body: {'display_name': trimmed},
        timeout: const Duration(seconds: 4),
      );
      if (!res.isSuccess) {
        throw AuthException(
          res.errorMessage ?? tr('prof_edit_failed'),
          statusCode: res.statusCode,
        );
      }
    }

    _session = AuthSession(
      userId: _session!.userId,
      email: _session!.email,
      displayName: trimmed,
      role: _session!.role,
      organizationName: _session!.organizationName,
      organizationCode: _session!.organizationCode,
      accessToken: _session!.accessToken,
      refreshToken: _session!.refreshToken,
      isGuest: _session!.isGuest,
      phone: _session!.phone,
      preferredLanguage: _session!.preferredLanguage,
    );
    await authService.saveSession(_session!);
    notifyListeners();
  }

  /// Accepts role ID or name for backwards compatibility with existing screens.
  void setBusinessRole(String value) {
    final nextRole = AppRoleDetails.fromId(value);
    signInAsDemo(nextRole);
  }

  /// Backwards compatibility setter.
  void setLoggedIn(bool value) {
    if (!value) {
      signOut();
    }
  }

  // --- Bookmark Management ---

  bool toggleBookmark(String id) {
    if (!permissions.canBookmark) {
      return false;
    }
    final wasBookmarked = bookmarks.contains(id);
    if (wasBookmarked) {
      bookmarks.remove(id);
    } else {
      bookmarks.add(id);
    }
    unawaited(AnalyticsService().logBookmark(targetId: id, added: !wasBookmarked));
    final token = _session?.accessToken;
    final isDemo = token?.startsWith('demo_mode_') == true;
    if (!loggedIn) {
      bookmarkRepository.saveLocalGuestBookmarks(bookmarks);
      if (token != null && !ApiClient.isFakeLocalToken(token)) {
        unawaited(
          bookmarkRepository
              .toggleBookmark(id, deviceId: _session?.userId)
              .then<void>((_) {}, onError: (_) {}),
        );
      }
    } else if (isDemo && _session != null) {
      unawaited(
        bookmarkRepository.saveLocalAccountBookmarks(_session!.userId, bookmarks),
      );
    } else if (!isDemo) {
      unawaited(
        bookmarkRepository
            .toggleBookmark(id)
            .then<void>((_) {}, onError: (_) {}),
      );
    }
    notifyListeners();
    return true;
  }

  /// Replace in-memory bookmark IDs cleanly (for example after syncing live bookmarks).
  void replaceBookmarks(Iterable<String> ids) {
    final next = ids.toSet();
    if (next.length == bookmarks.length && next.containsAll(bookmarks)) return;
    bookmarks
      ..clear()
      ..addAll(next);
    notifyListeners();
  }

  /// Exact count of bookmarks currently visible in BookmarksScreen (Products + Docs + Stories).
  int get visibleBookmarkCount {
    final knownIds = <String>{
      for (final p in productItems) p.id,
      for (final p in products) p.id,
      for (final d in getVisibleDocuments()) d.id,
      for (final s in testimonials) s.id,
    };
    return bookmarks.where(knownIds.contains).length;
  }

  /// Merge multiple bookmark IDs and notify listeners if any new IDs were added.
  void addBookmarkIds(Iterable<String> ids) {
    final before = bookmarks.length;
    bookmarks.addAll(ids);
    if (bookmarks.length != before) {
      notifyListeners();
    }
  }

  bool isBookmarked(String id) => bookmarks.contains(id);

  // --- Recent Searches ---

  void addRecent(String value) {
    final v = value.trim();
    if (v.isEmpty) return;
    recent.removeWhere((x) => x.toLowerCase() == v.toLowerCase());
    recent.insert(0, v);
    if (recent.length > 6) recent.removeLast();
    searchRepository.addRecentSearch(v);
    notifyListeners();
  }

  void clearRecent() {
    recent.clear();
    searchRepository.clearRecentSearches();
    notifyListeners();
  }

  // --- Document Management & Role Filtering ---

  /// Get documents visible to the current role.
  ///
  /// When [offlineOnly] is `true`, returns only verified locally saved documents
  /// (including entries persisted offline even when live catalogue hasn't loaded).
  List<Document> getVisibleDocuments({
    String? category,
    String? query,
    bool offlineOnly = false,
  }) {
    final Iterable<Document> source;
    if (offlineOnly) {
      final byId = <String, Document>{};
      for (final d in documentItems) {
        if (documentDownloadService.isDownloaded(d.id)) {
          byId[d.id] = d.copyWith(isDownloaded: true);
        }
      }
      for (final saved in documentDownloadService.offlineSavedDocuments) {
        byId.putIfAbsent(saved.id, () => saved);
      }
      source = byId.values;
    } else {
      source = documentItems.map(
        (d) => d.copyWith(isDownloaded: documentDownloadService.isDownloaded(d.id)),
      );
    }

    return source.where((doc) {
      if (category != null &&
          category.isNotEmpty &&
          category.toLowerCase() != 'all') {
        final catLower = category.toLowerCase();
        if (catLower == 'videos') {
          if (!doc.isVideo && doc.category.toLowerCase() != 'videos') {
            return false;
          }
        } else if (doc.category.toLowerCase() != catLower) {
          return false;
        }
      }
      if (query != null && query.trim().isNotEmpty) {
        final q = query.trim().toLowerCase();
        final match = doc.title.toLowerCase().contains(q) ||
            doc.type.toLowerCase().contains(q) ||
            doc.description.toLowerCase().contains(q) ||
            doc.format.toLowerCase().contains(q);
        if (!match) return false;
      }
      return true;
    }).toList();
  }

  Future<void> refreshDocuments() async {
    documentsLoading = true;
    documentsError = null;
    notifyListeners();
    try {
      final docs = await documentRepository.getDocuments(pageSize: 100);
      documentsError = null;
      documentItems = docs;
    } catch (e) {
      documentsError = e.toString();
    } finally {
      documentsLoading = false;
      notifyListeners();
    }
  }

  Future<Document> addDocument(Document doc) async {
    final created = await documentRepository.addDocument(doc);
    documentItems = [created, ...documentItems.where((d) => d.id != created.id)];
    notifyListeners();
    await refreshDocuments();
    return created;
  }

  Future<void> updateDocument(Document doc) async {
    documentItems = [
      for (final item in documentItems) item.id == doc.id ? doc : item,
    ];
    notifyListeners();
    await documentRepository.updateDocument(doc);
    await refreshDocuments();
  }

  Future<void> removeDocument(String id) async {
    documentItems = documentItems.where((d) => d.id != id).toList();
    notifyListeners();
    await documentRepository.deleteDocument(id);
    await refreshDocuments();
  }

  // --- Product Management ---

  Future<void> refreshProducts() async {
    try {
      final prods = await productRepository.getProducts(pageSize: 100);
      if (prods.isNotEmpty) {
        productItems = prods;
        notifyListeners();
      }
    } catch (_) {}
  }

  Future<Product> addProduct(Product product) async {
    final created = await productRepository.addProduct(product);
    productItems = [created, ...productItems.where((p) => p.id != created.id)];
    notifyListeners();
    await refreshProducts();
    return created;
  }

  Future<void> updateProduct(Product product) async {
    productItems = [
      for (final p in productItems) p.id == product.id ? product : p,
    ];
    notifyListeners();
    await productRepository.updateProduct(product);
    await refreshProducts();
  }

  Future<void> removeProduct(String id) async {
    productItems = productItems.where((p) => p.id != id).toList();
    notifyListeners();
    await productRepository.deleteProduct(id);
    await refreshProducts();
  }

  // --- Category Management ---

  Future<void> refreshCategories() async {
    try {
      final cats = await productRepository.getCategories();
      if (cats.isNotEmpty) {
        categoryItems = cats;
        notifyListeners();
      }
    } catch (_) {}
  }

  Future<Map<String, dynamic>> addCategory(Map<String, dynamic> category) async {
    final created = await productRepository.addCategory(category);
    categoryItems = [created, ...categoryItems.where((c) => c['id'] != created['id'])];
    notifyListeners();
    await refreshCategories();
    return created;
  }

  Future<void> updateCategory(String id, Map<String, dynamic> category) async {
    await productRepository.updateCategory(id, category);
    await refreshCategories();
  }

  Future<void> removeCategory(String id) async {
    categoryItems = categoryItems.where((c) => c['id'] != id).toList();
    notifyListeners();
    await productRepository.deleteCategory(id);
    await refreshCategories();
  }

  // --- Notifications ---

  Future<AppNotification> addNotification(AppNotification notification) async {
    final created = await notificationRepository.addNotification(notification);
    notificationItems = [created, ...notificationItems.where((n) => n.id != created.id)];
    notifyListeners();
    await refreshNotifications();
    return created;
  }

  Future<void> updateNotification(AppNotification notification) async {
    await notificationRepository.updateNotification(notification);
    notificationItems = [
      for (final item in notificationItems)
        item.id == notification.id ? notification : item,
    ];
    notifyListeners();
    await refreshNotifications();
  }

  void replaceNotification(String id, AppNotification replacement) {
    notificationItems = [
      for (final item in notificationItems)
        item.id == id ? replacement : item,
    ];
    notifyListeners();
  }

  Future<void> removeNotification(String id) async {
    await notificationRepository.deleteNotification(id);
    notificationItems = notificationItems.where((item) => item.id != id).toList();
    notifyListeners();
  }

  void markRead(String id) {
    notificationItems = [
      for (final n in notificationItems)
        n.id == id ? n.copyWith(isRead: true) : n,
    ];
    notificationRepository.markAsRead(id);
    notifyListeners();
  }

  void markAllRead() {
    notificationItems = [
      for (final n in notificationItems) n.copyWith(isRead: true),
    ];
    notificationRepository.markAllAsRead();
    notifyListeners();
  }

  Future<void> refreshNotifications() async {
    try {
      final notifs = await notificationRepository.getNotifications();
      notificationItems = notifs;
      notifyListeners();
    } catch (_) {}
  }

  void notifyMockDataChanged() => notifyListeners();
}
