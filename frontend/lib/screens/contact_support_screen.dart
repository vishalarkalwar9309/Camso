import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../components/regional_csr_card.dart';
import '../repositories/content_repository.dart';
import '../services/contact_launcher_service.dart';
import '../state/app_state.dart';
import '../theme/colors.dart';
import '../theme/typography.dart';

class _SupportChannel {
  final String title;
  final String description;
  final String phone;
  final String email;
  final String hours;
  final String icon;
  final String? emailSubject;

  const _SupportChannel({
    required this.title,
    required this.description,
    required this.phone,
    required this.email,
    required this.hours,
    required this.icon,
    this.emailSubject,
  });
}

class ContactSupportScreen extends StatefulWidget {
  final ContentRepository? contentRepository;
  final ContactLauncherService? launcherService;
  final String? initialCountry;

  const ContactSupportScreen({
    super.key,
    this.contentRepository,
    this.launcherService,
    this.initialCountry,
  });

  @override
  State<ContactSupportScreen> createState() => _ContactSupportScreenState();
}

class _ContactSupportScreenState extends State<ContactSupportScreen> {
  late final ContactLauncherService _launcher =
      widget.launcherService ?? ContactLauncherService();

  static const String _defaultEmergencyPhone = '+1 800 265 0999';
  static const List<_SupportChannel> _defaultChannels = [
    _SupportChannel(
      title: 'Technical Support',
      description: 'Product specifications, installation, compatibility',
      phone: '+1 800 265 0623',
      email: 'techsupport@camso.co',
      hours: 'Mon–Fri 08:00–17:00 EST',
      icon: '🔧',
      emailSubject: 'CAMSO Technical Support Inquiry',
    ),
    _SupportChannel(
      title: 'Dealer Support',
      description: 'Dealer inquiries, new dealer onboarding',
      phone: '+1 800 265 0624',
      email: 'dealer@camso.co',
      hours: 'Mon–Fri 08:00–17:00 EST',
      icon: '🏪',
      emailSubject: 'CAMSO Dealer Support Inquiry',
    ),
    _SupportChannel(
      title: 'Warranty Claims',
      description: 'Warranty inquiries and claim submissions',
      phone: '+1 800 265 0625',
      email: 'warranty@camso.co',
      hours: 'Mon–Fri 09:00–16:00 EST',
      icon: '🛡️',
      emailSubject: 'CAMSO Warranty Claims Inquiry',
    ),
  ];

  String _emergencyLine = _defaultEmergencyPhone;
  List<_SupportChannel> _channels = List.from(_defaultChannels);

  String? _countryCode;
  CsrContactInfo? _csrContact;
  bool _csrLoading = false;
  String? _csrError;

  ContentRepository _resolveRepo() {
    if (widget.contentRepository != null) return widget.contentRepository!;
    try {
      return Provider.of<AppState>(context, listen: false).contentRepository;
    } catch (_) {
      return ContentRepository();
    }
  }

  bool _isLoggedIn() {
    try {
      return Provider.of<AppState>(context, listen: false).loggedIn;
    } catch (_) {
      return false;
    }
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _loadSupportAndCsr();
    });
  }

  Future<void> _loadSupportAndCsr() async {
    final repo = _resolveRepo();

    // Load optional CMS contact overrides cleanly without replacing defaults on 404
    try {
      final cms = await repo.getPublicContent('contact');
      final body = cms['content'] is Map
          ? Map<String, dynamic>.from(cms['content'] as Map)
          : cms;
      final dynamic rawChannels = body['channels'] ?? body['support_channels'];
      final List<_SupportChannel> parsedChannels = [];
      if (rawChannels is List) {
        for (final item in rawChannels) {
          if (item is Map) {
            final title = (item['title'] ?? '').toString().trim();
            if (title.isEmpty) continue;
            parsedChannels.add(
              _SupportChannel(
                title: title,
                description: (item['description'] ?? '').toString().trim(),
                phone: (item['phone'] ?? '').toString().trim(),
                email: (item['email'] ?? '').toString().trim(),
                hours: (item['hours'] ?? '').toString().trim(),
                icon: (item['icon'] ?? '📞').toString(),
                emailSubject: item['email_subject']?.toString(),
              ),
            );
          }
        }
      }
      final emergency = body['emergency_phone']?.toString().trim();
      if (mounted) {
        setState(() {
          if (parsedChannels.isNotEmpty) {
            _channels = parsedChannels;
          }
          if (emergency != null && emergency.isNotEmpty) {
            _emergencyLine = emergency;
          }
        });
      }
    } catch (_) {
      // Keep existing screen support cards when CMS override is unavailable
    }

    // Resolve user's country for Geo-Based Regional CSR
    String? resolvedCountry = widget.initialCountry?.trim();
    if ((resolvedCountry == null || resolvedCountry.isEmpty) && _isLoggedIn()) {
      try {
        final org = await repo.getBusinessOrganization();
        final orgCountry = org['country']?.toString().trim();
        if (orgCountry != null && orgCountry.isNotEmpty) {
          resolvedCountry = orgCountry;
        }
      } catch (_) {}
    }

    if (resolvedCountry == null || resolvedCountry.isEmpty) {
      final localeCountry =
          WidgetsBinding.instance.platformDispatcher.locale.countryCode?.trim();
      if (localeCountry != null && localeCountry.isNotEmpty) {
        resolvedCountry = localeCountry;
      }
    }

    if (!mounted) return;
    if (resolvedCountry != null && resolvedCountry.isNotEmpty) {
      await _fetchCsrForCountry(resolvedCountry);
    }
  }

  Future<void> _fetchCsrForCountry(String country) async {
    setState(() {
      _countryCode = country.trim().toUpperCase();
      _csrLoading = true;
      _csrError = null;
    });

    try {
      final raw = await _resolveRepo().getCsrContact(country: country);
      if (!mounted) return;
      setState(() {
        _csrContact = raw != null ? CsrContactInfo.fromJson(raw) : null;
        _csrLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _csrLoading = false;
        _csrError = e.toString();
      });
    }
  }

  Future<void> _promptCountryCode() async {
    String draft = _countryCode ?? '';
    final chosen = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(
          'Select Country Code',
          style: AppTypography.heading(18, color: AppColors.blue),
        ),
        content: TextFormField(
          initialValue: draft,
          textCapitalization: TextCapitalization.characters,
          onChanged: (v) => draft = v,
          decoration: const InputDecoration(
            labelText: 'Country Code (e.g. US, DE, CA, IN)',
            border: OutlineInputBorder(),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, draft.trim()),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.blue,
              foregroundColor: Colors.white,
            ),
            child: const Text('Lookup CSR'),
          ),
        ],
      ),
    );

    if (chosen != null && chosen.trim().length >= 2 && mounted) {
      await _fetchCsrForCountry(chosen);
    }
  }

  Future<void> _handlePhoneTap(String? phone) async {
    final outcome = await _launcher.launchPhone(phone);
    if (!mounted || outcome.success) return;
    _showFeedback(outcome.message, isError: true);
  }

  Future<void> _handleEmailTap(String? email, {String? subject}) async {
    final outcome = await _launcher.launchEmail(email, subject: subject);
    if (!mounted || outcome.success) return;
    _showFeedback(outcome.message, isError: true);
  }

  void _showFeedback(String message, {bool isError = false}) {
    ScaffoldMessenger.maybeOf(context)?.showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: isError ? const Color(0xFFDC2626) : AppColors.blue,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.bg,
      appBar: AppBar(
        title: Text(
          'CONTACT SUPPORT',
          style: AppTypography.heading(24),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          // ======================================================
          // EMERGENCY SUPPORT
          // ======================================================
          Material(
            color: const Color(0xFFFEF0E7),
            borderRadius: BorderRadius.circular(12),
            child: InkWell(
              borderRadius: BorderRadius.circular(12),
              onTap: () => _handlePhoneTap(_emergencyLine),
              child: Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: AppColors.orange),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('🚨', style: TextStyle(fontSize: 24)),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Emergency Support',
                            style: AppTypography.body(
                              13,
                              color: const Color(0xFFD4671A),
                              weight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            '24/7 critical issue line: $_emergencyLine',
                            style: AppTypography.body(
                              10,
                              color: const Color(0xFFD4671A),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const Icon(
                      Icons.phone_outlined,
                      size: 18,
                      color: Color(0xFFD4671A),
                    ),
                  ],
                ),
              ),
            ),
          ),

          const SizedBox(height: 16),

          // ======================================================
          // GEO-BASED REGIONAL CSR
          // ======================================================
          RegionalCsrCard(
            csr: _csrContact,
            countryCode: _countryCode,
            isLoading: _csrLoading,
            errorMessage: _csrError,
            onCall: _csrContact?.hasPhone == true
                ? () => _handlePhoneTap(_csrContact!.phone)
                : null,
            onEmail: _csrContact?.hasEmail == true
                ? () => _handleEmailTap(
                      _csrContact!.email,
                      subject: 'CAMSO Regional Support Inquiry',
                    )
                : null,
            onRetry: _countryCode != null
                ? () => _fetchCsrForCountry(_countryCode!)
                : null,
            onChangeCountry: _promptCountryCode,
            onFallbackSupport: _channels.isNotEmpty
                ? () => _handleEmailTap(
                      _channels.first.email,
                      subject: _channels.first.emailSubject,
                    )
                : null,
          ),

          const SizedBox(height: 16),

          // ======================================================
          // SUPPORT CHANNELS
          // ======================================================
          for (int i = 0; i < _channels.length; i++) ...[
            _supportCard(_channels[i]),
            SizedBox(height: i == _channels.length - 1 ? 20 : 16),
          ],
        ],
      ),
    );
  }

  // ============================================================
  // SUPPORT CARD
  // ============================================================

  Widget _supportCard(_SupportChannel channel) {
    final hasPhone = channel.phone.trim().isNotEmpty;
    final hasEmail = channel.email.trim().isNotEmpty;

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.border),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            color: AppColors.blue,
            child: Row(
              children: [
                Text(channel.icon, style: const TextStyle(fontSize: 20)),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    channel.title,
                    style: AppTypography.heading(16).copyWith(
                      color: Colors.white,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (channel.description.isNotEmpty) ...[
                  Text(
                    channel.description,
                    style: AppTypography.body(
                      10,
                      color: const Color(0xFF6B7280),
                    ),
                  ),
                  const SizedBox(height: 14),
                ],
                if (hasPhone) ...[
                  _infoRow(
                    Icons.phone_outlined,
                    channel.phone,
                    color: const Color(0xFF333333),
                  ),
                  const SizedBox(height: 9),
                ],
                if (hasEmail) ...[
                  _infoRow(
                    Icons.email_outlined,
                    channel.email,
                    color: const Color(0xFF333333),
                  ),
                  const SizedBox(height: 9),
                ],
                if (channel.hours.isNotEmpty) ...[
                  _infoRow(
                    Icons.access_time_outlined,
                    channel.hours,
                    color: AppColors.muted,
                  ),
                  const SizedBox(height: 14),
                ],
                Row(
                  children: [
                    Expanded(
                      child: SizedBox(
                        height: 36,
                        child: ElevatedButton(
                          onPressed: hasPhone
                              ? () => _handlePhoneTap(channel.phone)
                              : null,
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppColors.blue,
                            foregroundColor: Colors.white,
                            elevation: 0,
                            padding: EdgeInsets.zero,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(8),
                            ),
                          ),
                          child: Text(
                            'Call',
                            style: AppTypography.body(
                              11,
                              color: Colors.white,
                              weight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: SizedBox(
                        height: 36,
                        child: ElevatedButton(
                          onPressed: hasEmail
                              ? () => _handleEmailTap(
                                    channel.email,
                                    subject: channel.emailSubject,
                                  )
                              : null,
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppColors.lightBlue,
                            foregroundColor: AppColors.blue,
                            elevation: 0,
                            padding: EdgeInsets.zero,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(8),
                            ),
                          ),
                          child: Text(
                            'Email',
                            style: AppTypography.body(
                              11,
                              color: AppColors.blue,
                              weight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _infoRow(
    IconData icon,
    String text, {
    required Color color,
  }) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 14, color: AppColors.muted),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            text,
            style: AppTypography.body(10, color: color),
          ),
        ),
      ],
    );
  }
}
