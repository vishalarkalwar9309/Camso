import 'package:firebase_analytics/firebase_analytics.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/widgets.dart';

/// Centralized Firebase Analytics wrapper.
///
/// Safely degrades to a no-op when Firebase has not been initialized
/// (e.g. widget tests or platforms missing native Firebase config files).
class AnalyticsService {
  static final AnalyticsService _instance = AnalyticsService._internal();
  factory AnalyticsService() => _instance;
  AnalyticsService._internal();

  bool _enabled = true;

  bool get isReady => Firebase.apps.isNotEmpty;

  FirebaseAnalytics? get _analytics =>
      isReady ? FirebaseAnalytics.instance : null;

  NavigatorObserver? get navigatorObserver {
    final analytics = _analytics;
    if (analytics == null) return null;
    return FirebaseAnalyticsObserver(analytics: analytics);
  }

  Future<void> setCollectionEnabled(bool enabled) async {
    _enabled = enabled;
    final analytics = _analytics;
    if (analytics == null) return;
    try {
      await analytics.setAnalyticsCollectionEnabled(enabled);
    } catch (_) {}
  }

  Future<void> logScreenView(String screenName, {String? screenClass}) async {
    if (!_enabled) return;
    final analytics = _analytics;
    if (analytics == null) return;
    try {
      await analytics.logScreenView(
        screenName: screenName,
        screenClass: screenClass ?? screenName,
      );
    } catch (_) {}
  }

  Future<void> logSearch({
    required String query,
    String? region,
    String? category,
  }) async {
    if (!_enabled || query.trim().isEmpty) return;
    final analytics = _analytics;
    if (analytics == null) return;
    try {
      await analytics.logSearch(
        searchTerm: query.trim(),
        parameters: {
          if (region != null && region.isNotEmpty) 'region': region,
          if (category != null && category.isNotEmpty) 'category': category,
        },
      );
    } catch (_) {}
  }

  Future<void> logProductView({
    required String productId,
    required String pid,
    required String name,
  }) async {
    if (!_enabled) return;
    final analytics = _analytics;
    if (analytics == null) return;
    try {
      await analytics.logViewItem(
        items: [
          AnalyticsEventItem(
            itemId: pid.isNotEmpty ? pid : productId,
            itemName: name,
          ),
        ],
      );
    } catch (_) {}
  }

  Future<void> logDocumentDownload({
    required String documentId,
    required String title,
    required String type,
  }) async {
    if (!_enabled) return;
    final analytics = _analytics;
    if (analytics == null) return;
    try {
      await analytics.logEvent(
        name: 'document_download',
        parameters: {
          'document_id': documentId,
          'document_title': title,
          'document_type': type,
        },
      );
    } catch (_) {}
  }

  Future<void> logBookmark({
    required String targetId,
    required bool added,
  }) async {
    if (!_enabled) return;
    final analytics = _analytics;
    if (analytics == null) return;
    try {
      await analytics.logEvent(
        name: added ? 'bookmark_added' : 'bookmark_removed',
        parameters: {'target_id': targetId},
      );
    } catch (_) {}
  }

  Future<void> logCalculation(String toolCode) async {
    if (!_enabled) return;
    final analytics = _analytics;
    if (analytics == null) return;
    try {
      await analytics.logEvent(
        name: 'technical_calculation',
        parameters: {'tool_code': toolCode},
      );
    } catch (_) {}
  }
}
