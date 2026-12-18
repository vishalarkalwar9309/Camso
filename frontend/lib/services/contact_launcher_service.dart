import 'package:url_launcher/url_launcher.dart';

class ContactLaunchOutcome {
  final bool success;
  final String message;
  final Uri? uri;

  const ContactLaunchOutcome({
    required this.success,
    required this.message,
    this.uri,
  });
}

typedef ExternalUrlLauncher = Future<bool> Function(Uri uri);

class ContactLauncherService {
  final ExternalUrlLauncher _launchUrl;

  ContactLauncherService({ExternalUrlLauncher? urlLauncher})
      : _launchUrl = urlLauncher ?? ((uri) => launchUrl(uri));

  static Uri? buildPhoneUri(String? rawPhone) {
    if (rawPhone == null) return null;
    final cleaned = rawPhone.trim().replaceAll(RegExp(r'[^\d+]'), '');
    if (cleaned.isEmpty) return null;
    return Uri(scheme: 'tel', path: cleaned);
  }

  static Uri? buildEmailUri(
    String? rawEmail, {
    String? subject,
    String? body,
  }) {
    final trimmed = rawEmail?.trim() ?? '';
    if (trimmed.isEmpty || !trimmed.contains('@')) return null;

    final params = <String, String>{};
    if (subject != null && subject.trim().isNotEmpty) {
      params['subject'] = subject.trim();
    }
    if (body != null && body.trim().isNotEmpty) {
      params['body'] = body.trim();
    }

    return Uri(
      scheme: 'mailto',
      path: trimmed,
      queryParameters: params.isEmpty ? null : params,
    );
  }

  Future<ContactLaunchOutcome> launchPhone(String? rawPhone) async {
    final uri = buildPhoneUri(rawPhone);
    if (uri == null) {
      return const ContactLaunchOutcome(
        success: false,
        message: 'Phone number is unavailable.',
      );
    }
    try {
      final launched = await _launchUrl(uri);
      if (!launched) {
        return ContactLaunchOutcome(
          success: false,
          uri: uri,
          message: 'Could not open the phone application for ${rawPhone?.trim()}.',
        );
      }
      return ContactLaunchOutcome(
        success: true,
        uri: uri,
        message: 'Opening phone dialer...',
      );
    } catch (e) {
      return ContactLaunchOutcome(
        success: false,
        uri: uri,
        message: 'Unable to launch phone application: $e',
      );
    }
  }

  Future<ContactLaunchOutcome> launchEmail(
    String? rawEmail, {
    String? subject,
    String? body,
  }) async {
    final uri = buildEmailUri(rawEmail, subject: subject, body: body);
    if (uri == null) {
      return const ContactLaunchOutcome(
        success: false,
        message: 'Email address is unavailable.',
      );
    }
    try {
      final launched = await _launchUrl(uri);
      if (!launched) {
        return ContactLaunchOutcome(
          success: false,
          uri: uri,
          message: 'Could not open the email application for ${rawEmail?.trim()}.',
        );
      }
      return ContactLaunchOutcome(
        success: true,
        uri: uri,
        message: 'Opening email client...',
      );
    } catch (e) {
      return ContactLaunchOutcome(
        success: false,
        uri: uri,
        message: 'Unable to launch email application: $e',
      );
    }
  }
}
