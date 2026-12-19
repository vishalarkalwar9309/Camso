import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../data/mock_data.dart';
import '../state/app_state.dart';
import '../theme/colors.dart';
import '../theme/typography.dart';
import 'about_screen.dart';
import 'error_screen.dart';
import 'language_screen.dart';
import 'legal_screen.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  Future<void> _updateNotificationPref(
    AppState state, {
    bool? productUpdates,
    bool? technicalBulletins,
    bool? promotions,
    bool? dealerAlerts,
  }) async {
    final ok = await state.updateNotificationPreference(
      productUpdates: productUpdates,
      technicalBulletins: technicalBulletins,
      promotions: promotions,
      dealerAlerts: dealerAlerts,
    );
    if (!mounted) return;
    _showPrefFeedback(state, ok);
  }

  Future<void> _updatePrivacyPref(
    AppState state, {
    bool? usageAnalytics,
    bool? crashReports,
  }) async {
    final ok = await state.updatePrivacyPreference(
      usageAnalytics: usageAnalytics,
      crashReports: crashReports,
    );
    if (!mounted) return;
    _showPrefFeedback(state, ok);
  }

  void _showPrefFeedback(AppState state, bool ok) {
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          ok ? state.tr('set_pref_saved') : state.tr('set_pref_save_failed'),
        ),
        backgroundColor: ok ? AppColors.blue : const Color(0xFFEF4444),
        duration: const Duration(seconds: 1),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final currentLang = languages.firstWhere(
      (l) => l['code'] == state.language,
      orElse: () => languages.first,
    );
    final activeLanguageLabel =
        currentLang['native'] ?? currentLang['name'] ?? 'English';

    return Scaffold(
      backgroundColor: AppColors.bg,
      appBar: AppBar(
        title: Text(
          state.tr('header_settings'),
          style: AppTypography.heading(24),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          // ==========================================================
          // NOTIFICATIONS
          // ==========================================================
          _sectionLabel(state.tr('set_notifications')),
          const SizedBox(height: 8),
          _settingsCard(
            children: [
              _toggleTile(
                title: state.tr('set_product_updates'),
                subtitle: state.tr('set_product_updates_sub'),
                value: state.prefProductUpdates,
                onChanged: (value) =>
                    _updateNotificationPref(state, productUpdates: value),
                showBorder: true,
              ),
              _toggleTile(
                title: state.tr('set_technical_bulletins'),
                subtitle: state.tr('set_technical_bulletins_sub'),
                value: state.prefTechnicalBulletins,
                onChanged: (value) =>
                    _updateNotificationPref(state, technicalBulletins: value),
                showBorder: true,
              ),
              _toggleTile(
                title: state.tr('set_promotions'),
                subtitle: state.tr('set_promotions_sub'),
                value: state.prefPromotions,
                onChanged: (value) =>
                    _updateNotificationPref(state, promotions: value),
                showBorder: true,
              ),
              _toggleTile(
                title: state.tr('set_dealer_alerts'),
                subtitle: state.tr('set_dealer_alerts_sub'),
                value: state.prefDealerAlerts,
                onChanged: (value) =>
                    _updateNotificationPref(state, dealerAlerts: value),
                showBorder: false,
              ),
            ],
          ),

          const SizedBox(height: 24),

          // ==========================================================
          // PRIVACY
          // ==========================================================
          _sectionLabel(state.tr('set_privacy')),
          const SizedBox(height: 8),
          _settingsCard(
            children: [
              _toggleTile(
                title: state.tr('set_usage_analytics'),
                subtitle: state.tr('set_usage_analytics_sub'),
                value: state.prefUsageAnalytics,
                onChanged: (value) =>
                    _updatePrivacyPref(state, usageAnalytics: value),
                showBorder: true,
              ),
              _toggleTile(
                title: state.tr('set_crash_reports'),
                subtitle: state.tr('set_crash_reports_sub'),
                value: state.prefCrashReports,
                onChanged: (value) =>
                    _updatePrivacyPref(state, crashReports: value),
                showBorder: false,
              ),
            ],
          ),

          const SizedBox(height: 24),

          // ==========================================================
          // APPLICATION
          // ==========================================================
          _sectionLabel(state.tr('set_application')),
          const SizedBox(height: 8),
          _settingsCard(
            children: [
              _navigationTile(
                context,
                title: state.tr('prof_language'),
                value: activeLanguageLabel,
                onTap: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => const LanguageScreen()),
                  );
                },
                showBorder: true,
              ),
              _navigationTile(
                context,
                title: state.tr('prof_about'),
                onTap: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => const AboutScreen()),
                  );
                },
                showBorder: true,
              ),
              _navigationTile(
                context,
                title: state.tr('set_terms'),
                onTap: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => const LegalScreen(initialSection: 'terms'),
                    ),
                  );
                },
                showBorder: true,
              ),
              _navigationTile(
                context,
                title: state.tr('set_privacy_policy'),
                onTap: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) =>
                          const LegalScreen(initialSection: 'privacy'),
                    ),
                  );
                },
                showBorder: false,
              ),
            ],
          ),

          const SizedBox(height: 24),

          // ==========================================================
          // DIAGNOSTICS & SYSTEM STATUS
          // ==========================================================
          _sectionLabel(state.tr('set_system_status')),
          const SizedBox(height: 8),
          _settingsCard(
            children: [
              _navigationTile(
                context,
                title: state.tr('set_offline_preview'),
                value: state.tr('set_preview'),
                onTap: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => const ErrorScreen.noInternet(),
                    ),
                  );
                },
                showBorder: true,
              ),
              _navigationTile(
                context,
                title: state.tr('set_server_error_preview'),
                value: state.tr('set_preview'),
                onTap: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => const ErrorScreen.serverError(),
                    ),
                  );
                },
                showBorder: true,
              ),
              _navigationTile(
                context,
                title: state.tr('set_general_error_preview'),
                value: state.tr('set_preview'),
                onTap: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => const ErrorScreen()),
                  );
                },
                showBorder: false,
              ),
            ],
          ),

          const SizedBox(height: 24),

          // ==========================================================
          // VERSION / APP INFO
          // ==========================================================
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: AppColors.border),
            ),
            child: Column(
              children: [
                Text(
                  'CAMSO by CEAT',
                  style: AppTypography.body(
                    14,
                    color: AppColors.blue,
                    weight: FontWeight.w600,
                  ).copyWith(letterSpacing: 1.2),
                ),
                const SizedBox(height: 6),
                Text(
                  'Version 1.0.0 (Build 100)',
                  style: AppTypography.body(11, color: AppColors.muted),
                ),
                const SizedBox(height: 3),
                Text(
                  '© 2024 CEAT Limited. All rights reserved.',
                  textAlign: TextAlign.center,
                  style: AppTypography.body(11, color: AppColors.muted),
                ),
              ],
            ),
          ),

          const SizedBox(height: 20),
        ],
      ),
    );
  }

  Widget _sectionLabel(String title) {
    return Padding(
      padding: const EdgeInsets.only(left: 4),
      child: Text(
        title,
        style: AppTypography.body(
          11,
          color: AppColors.muted,
          weight: FontWeight.w700,
        ).copyWith(letterSpacing: 1.2),
      ),
    );
  }

  Widget _settingsCard({required List<Widget> children}) {
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.border),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(children: children),
    );
  }

  Widget _toggleTile({
    required String title,
    required String subtitle,
    required bool value,
    required ValueChanged<bool> onChanged,
    required bool showBorder,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
      decoration: BoxDecoration(
        border: showBorder
            ? const Border(bottom: BorderSide(color: Color(0xFFF2F4F8)))
            : null,
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: AppTypography.body(
                    13,
                    color: const Color(0xFF333333),
                    weight: FontWeight.w500,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  subtitle,
                  style: AppTypography.body(11, color: AppColors.muted),
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          GestureDetector(
            onTap: () => onChanged(!value),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 180),
              width: 48,
              height: 24,
              padding: const EdgeInsets.all(2),
              decoration: BoxDecoration(
                color: value ? AppColors.blue : AppColors.border,
                borderRadius: BorderRadius.circular(20),
              ),
              child: AnimatedAlign(
                duration: const Duration(milliseconds: 180),
                alignment:
                    value ? Alignment.centerRight : Alignment.centerLeft,
                child: Container(
                  width: 20,
                  height: 20,
                  decoration: const BoxDecoration(
                    color: Colors.white,
                    shape: BoxShape.circle,
                    boxShadow: [
                      BoxShadow(
                        color: Color(0x22000000),
                        blurRadius: 3,
                        offset: Offset(0, 1),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _navigationTile(
    BuildContext context, {
    required String title,
    String? value,
    required VoidCallback onTap,
    required bool showBorder,
  }) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
          decoration: BoxDecoration(
            border: showBorder
                ? const Border(bottom: BorderSide(color: Color(0xFFF2F4F8)))
                : null,
          ),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  title,
                  style: AppTypography.body(
                    13,
                    color: const Color(0xFF333333),
                  ),
                ),
              ),
              if (value != null)
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: Text(
                    value,
                    style: AppTypography.body(11, color: AppColors.muted),
                  ),
                ),
              const Icon(
                Icons.chevron_right,
                size: 18,
                color: AppColors.border,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
