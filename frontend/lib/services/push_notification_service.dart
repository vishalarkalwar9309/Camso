import 'dart:async';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';

/// Top-level background handler required by firebase_messaging.
@pragma('vm:entry-point')
Future<void> camsoFirebaseBackgroundHandler(RemoteMessage message) async {
  try {
    if (Firebase.apps.isEmpty) {
      await Firebase.initializeApp();
    }
  } catch (_) {}
}

/// Manages Firebase Cloud Messaging initialization, token retrieval/refresh,
/// and foreground/tap notification callbacks.
class PushNotificationService {
  static final PushNotificationService _instance =
      PushNotificationService._internal();
  factory PushNotificationService() => _instance;
  PushNotificationService._internal();

  StreamSubscription<String>? _tokenRefreshSub;
  StreamSubscription<RemoteMessage>? _onMessageSub;
  StreamSubscription<RemoteMessage>? _onOpenedSub;
  String? _latestToken;

  String? get latestToken => _latestToken;

  bool get isReady => Firebase.apps.isNotEmpty;

  Future<String?> init({
    required Future<void> Function(String token) onToken,
    void Function(RemoteMessage message)? onForegroundMessage,
    void Function(RemoteMessage message)? onNotificationOpened,
  }) async {
    if (!isReady) return null;

    try {
      final messaging = FirebaseMessaging.instance;
      await messaging.requestPermission(
        alert: true,
        badge: true,
        sound: true,
      );

      final token = await messaging.getToken();
      if (token != null && token.trim().isNotEmpty) {
        _latestToken = token.trim();
        await onToken(_latestToken!);
      }

      await _tokenRefreshSub?.cancel();
      _tokenRefreshSub = messaging.onTokenRefresh.listen((newToken) {
        if (newToken.trim().isNotEmpty) {
          _latestToken = newToken.trim();
          unawaited(onToken(_latestToken!));
        }
      });

      await _onMessageSub?.cancel();
      _onMessageSub = FirebaseMessaging.onMessage.listen((msg) {
        onForegroundMessage?.call(msg);
      });

      await _onOpenedSub?.cancel();
      _onOpenedSub = FirebaseMessaging.onMessageOpenedApp.listen((msg) {
        onNotificationOpened?.call(msg);
      });

      final initialMsg = await messaging.getInitialMessage();
      if (initialMsg != null) {
        onNotificationOpened?.call(initialMsg);
      }

      return _latestToken;
    } catch (e) {
      debugPrint('[PushNotificationService] FCM init skipped: $e');
      return null;
    }
  }

  Future<void> dispose() async {
    await _tokenRefreshSub?.cancel();
    await _onMessageSub?.cancel();
    await _onOpenedSub?.cancel();
  }
}
