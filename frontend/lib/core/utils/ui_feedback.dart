import 'package:flutter/material.dart';

import '../auth/auth_service.dart';
import '../../theme/colors.dart';

/// Shared frontend user-feedback and safe error sanitization helpers.
class CamsoFeedback {
  CamsoFeedback._();

  static const String defaultNetworkError =
      'Unable to connect to the server. Please check your internet connection and try again.';
  static const String defaultGenericError =
      'Something went wrong. Please try again.';

  static final RegExp _urlPattern = RegExp(r'https?:\/\/[^\s]+');

  /// Converts raw exceptions into clean, user-friendly messages without exposing
  /// stack traces, internal exception class names, or host URLs.
  static String sanitizeError(
    Object error, {
    String fallback = defaultGenericError,
  }) {
    if (error is AuthException) {
      return _cleanText(error.message, fallback: fallback);
    }

    final raw = error.toString().trim();
    if (raw.isEmpty) return fallback;

    final lower = raw.toLowerCase();

    if (lower.contains('socketexception') ||
        lower.contains('handshakeexception') ||
        lower.contains('clientexception') ||
        lower.contains('failed host lookup') ||
        lower.contains('connection refused') ||
        lower.contains('network is unreachable') ||
        lower.contains('xmlhttprequest') ||
        lower.contains('timeoutexception') ||
        lower.contains('timed out')) {
      return defaultNetworkError;
    }

    if (lower.contains('formatexception') ||
        lower.contains('typeerror') ||
        lower.contains('rangeerror') ||
        lower.contains('stateerror') ||
        lower.contains('nosuchmethoderror') ||
        lower.contains('is not a subtype of') ||
        lower.contains('package:') ||
        lower.contains('#0 ')) {
      return fallback;
    }

    return _cleanText(raw, fallback: fallback);
  }

  static String _cleanText(String raw, {required String fallback}) {
    var text = raw.trim();
    if (text.startsWith('Exception:')) {
      text = text.substring('Exception:'.length).trim();
    }
    text = text.replaceAll(_urlPattern, '').trim();
    if (text.isEmpty || text.length > 260) {
      return fallback;
    }
    return text;
  }

  static void showSuccess(
    BuildContext context,
    String message, {
    Duration duration = const Duration(seconds: 2),
  }) {
    _show(
      context,
      message,
      backgroundColor: AppColors.blue,
      duration: duration,
    );
  }

  static void showError(
    BuildContext context,
    String message, {
    Duration duration = const Duration(seconds: 3),
  }) {
    _show(
      context,
      message,
      backgroundColor: const Color(0xFFDC2626),
      duration: duration,
    );
  }

  static void showInfo(
    BuildContext context,
    String message, {
    Duration duration = const Duration(seconds: 2),
  }) {
    _show(
      context,
      message,
      backgroundColor: const Color(0xFF1F2937),
      duration: duration,
    );
  }

  static void _show(
    BuildContext context,
    String message, {
    required Color backgroundColor,
    required Duration duration,
  }) {
    final messenger = ScaffoldMessenger.maybeOf(context);
    if (messenger == null) return;
    messenger.hideCurrentSnackBar();
    messenger.showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: backgroundColor,
        duration: duration,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(10),
        ),
      ),
    );
  }
}
