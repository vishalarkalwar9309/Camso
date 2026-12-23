import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../app.dart';
import '../components/camso_state_widgets.dart';
import '../core/auth/auth_service.dart';
import '../core/utils/ui_feedback.dart';
import '../data/mock_data.dart';
import '../models/app_role.dart';
import '../state/app_state.dart';
import '../theme/colors.dart';
import '../theme/typography.dart';
import 'about_screen.dart';
import 'activity_screen.dart';
import 'admin_dashboard_screen.dart';
import 'bookmarks_screen.dart';
import 'contact_page_screen.dart';
import 'dealer_portal_screen.dart';
import 'distributor_portal_screen.dart';
import 'employee_portal_screen.dart';
import 'language_screen.dart';
import 'legal_screen.dart';
import 'login_screen.dart';
import 'notifications_screen.dart';
import 'oem_portal_screen.dart';
import 'product_updates_screen.dart';
import 'register_screen.dart';
import 'settings_screen.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  bool _signingOut = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final state = context.read<AppState>();
      if (state.loggedIn) {
        state.refreshUserProfile();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();

    if (state.isRoleLoading) {
      return Scaffold(
        backgroundColor: AppColors.bg,
        body: SafeArea(
          child: Column(
            children: [
              _buildHeader(context, state),
              const Expanded(
                child: Center(
                  child: CircularProgressIndicator(color: AppColors.blue),
                ),
              ),
            ],
          ),
        ),
      );
    }

    final currentLang = languages.firstWhere(
      (l) => l['code'] == state.language,
      orElse: () => languages.first,
    );

    if (!state.loggedIn) {
      return _buildLoggedOut(context, state, currentLang);
    }

    return _buildLoggedIn(context, state, currentLang);
  }

  // ================================================================
  // LOGGED OUT / GUEST VIEW
  // ================================================================

  Widget _buildLoggedOut(
    BuildContext context,
    AppState state,
    Map<String, String> currentLang,
  ) {
    final bookmarkCountText = state.trFormat(
      'prof_items_count',
      {'count': '${state.visibleBookmarkCount}'},
    );

    return Scaffold(
      backgroundColor: AppColors.bg,
      body: SafeArea(
        child: Column(
          children: [
            _buildHeader(context, state),
            Expanded(
              child: ListView(
                key: const ValueKey('profile_guest_list'),
                padding: const EdgeInsets.only(bottom: 24),
                children: [
                  // Sign-in Prompt Card
                  Container(
                    margin: const EdgeInsets.fromLTRB(20, 16, 20, 0),
                    padding: const EdgeInsets.all(22),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(color: AppColors.border),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.08),
                          blurRadius: 16,
                          offset: const Offset(0, 4),
                        ),
                      ],
                    ),
                    child: Column(
                      children: [
                        Container(
                          width: 60,
                          height: 60,
                          decoration: const BoxDecoration(
                            color: AppColors.lightBlue,
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(
                            Icons.person_outline,
                            size: 30,
                            color: AppColors.blue,
                          ),
                        ),
                        const SizedBox(height: 12),
                        Text(
                          state.tr('prof_guest_title'),
                          style: AppTypography.heading(16),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          state.tr('prof_guest_subtitle'),
                          textAlign: TextAlign.center,
                          style: AppTypography.body(11, color: AppColors.muted),
                        ),
                        const SizedBox(height: 16),
                        SizedBox(
                          width: double.infinity,
                          height: 44,
                          child: ElevatedButton(
                            onPressed: () {
                              Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (_) => const LoginScreen(),
                                ),
                              );
                            },
                            style: ElevatedButton.styleFrom(
                              backgroundColor: AppColors.blue,
                              foregroundColor: Colors.white,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                            ),
                            child: Text(state.tr('prof_sign_in')),
                          ),
                        ),
                        const SizedBox(height: 10),
                        SizedBox(
                          width: double.infinity,
                          height: 42,
                          child: OutlinedButton(
                            onPressed: () {
                              Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (_) => const RegisterScreen(),
                                ),
                              );
                            },
                            style: OutlinedButton.styleFrom(
                              foregroundColor: AppColors.blue,
                              side: const BorderSide(color: AppColors.border),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                            ),
                            child: Text(state.tr('auth_create_account')),
                          ),
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 20),

                  // Quick Demo Role Switcher
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _sectionTitle(state.tr('sec_test_roles')),
                        Container(
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(color: AppColors.border),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                state.tr('prof_test_roles_hint'),
                                style: AppTypography.body(11, color: AppColors.muted),
                              ),
                              const SizedBox(height: 10),
                              Wrap(
                                spacing: 8,
                                runSpacing: 8,
                                children: [
                                  _demoPill(context, state, AppRole.dealer, '🏪 Dealer'),
                                  _demoPill(context, state, AppRole.distributor, '🏭 Distributor'),
                                  _demoPill(context, state, AppRole.employee, '💼 Employee'),
                                  _demoPill(context, state, AppRole.oemPartner, '🚜 OEM Partner'),
                                  _demoPill(context, state, AppRole.admin, '⚙️ Admin'),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 20),

                  // Content Menu
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _sectionTitle(state.tr('sec_content_prefs')),
                        _menuCard(
                          context,
                          items: [
                            _MenuItem(
                              label: state.tr('prof_language'),
                              value: currentLang['name'] ?? 'English',
                              screen: 'language',
                            ),
                            _MenuItem(
                              label: state.tr('prof_saved_bookmarks'),
                              value: bookmarkCountText,
                              screen: 'bookmarks',
                            ),
                            _MenuItem(
                              label: state.tr('prof_app_settings'),
                              screen: 'settings',
                            ),
                          ],
                        ),
                        const SizedBox(height: 20),
                        _sectionTitle(state.tr('sec_more')),
                        _menuCard(
                          context,
                          items: [
                            _MenuItem(
                              label: state.tr('prof_about_ceat'),
                              screen: 'about',
                            ),
                            _MenuItem(
                              label: state.tr('prof_contact_support'),
                              screen: 'contact',
                            ),
                            _MenuItem(
                              label: state.tr('prof_legal_privacy'),
                              screen: 'legal',
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ================================================================
  // LOGGED IN VIEW
  // ================================================================

  Widget _buildLoggedIn(
    BuildContext context,
    AppState state,
    Map<String, String> currentLang,
  ) {
    final role = state.role;
    final initials = _getInitials(state.userDisplayName);

    return Scaffold(
      backgroundColor: AppColors.bg,
      body: SafeArea(
        child: Column(
          children: [
            _buildHeader(context, state),
            if (state.profileLoading)
              const LinearProgressIndicator(
                color: AppColors.orange,
                minHeight: 2,
              ),
            Expanded(
              child: ListView(
                key: const ValueKey('profile_user_list'),
                padding: const EdgeInsets.only(bottom: 24),
                children: [
                  if (state.profileError != null)
                    Container(
                      margin: const EdgeInsets.fromLTRB(20, 12, 20, 0),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 10,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFFFEF2F2),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: const Color(0xFFFECACA)),
                      ),
                      child: Row(
                        children: [
                          const Icon(
                            Icons.error_outline,
                            size: 16,
                            color: Color(0xFFEF4444),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              state.profileError!,
                              style: AppTypography.body(
                                11,
                                color: const Color(0xFFB91C1C),
                              ),
                            ),
                          ),
                          TextButton(
                            onPressed: state.refreshUserProfile,
                            child: Text(state.tr('home_retry')),
                          ),
                        ],
                      ),
                    ),

                  // Profile Identity Card
                  Container(
                    margin: const EdgeInsets.fromLTRB(20, 16, 20, 0),
                    padding: const EdgeInsets.all(18),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(color: AppColors.border),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.08),
                          blurRadius: 16,
                          offset: const Offset(0, 4),
                        ),
                      ],
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Container(
                              width: 54,
                              height: 54,
                              decoration: const BoxDecoration(
                                color: AppColors.blue,
                                shape: BoxShape.circle,
                              ),
                              child: Center(
                                child: Text(
                                  initials,
                                  style: AppTypography.heading(
                                    18,
                                    color: Colors.white,
                                    weight: FontWeight.w700,
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 14),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Expanded(
                                        child: Text(
                                          state.userDisplayName,
                                          style: AppTypography.body(
                                            14,
                                            weight: FontWeight.w700,
                                          ),
                                        ),
                                      ),
                                      IconButton(
                                        tooltip: state.tr('prof_edit_profile'),
                                        onPressed: () =>
                                            _openEditProfileDialog(context, state),
                                        padding: EdgeInsets.zero,
                                        constraints: const BoxConstraints(
                                          minWidth: 32,
                                          minHeight: 32,
                                        ),
                                        icon: const Icon(
                                          Icons.edit_outlined,
                                          size: 18,
                                          color: AppColors.blue,
                                        ),
                                      ),
                                    ],
                                  ),
                                  if ((state.userEmail ?? '').isNotEmpty) ...[
                                    const SizedBox(height: 2),
                                    Text(
                                      state.userEmail!,
                                      style: AppTypography.body(
                                        11,
                                        color: AppColors.muted,
                                      ),
                                    ),
                                  ],
                                  if ((state.userPhone ?? '').isNotEmpty) ...[
                                    const SizedBox(height: 2),
                                    Text(
                                      state.userPhone!,
                                      style: AppTypography.body(
                                        11,
                                        color: AppColors.muted,
                                      ),
                                    ),
                                  ],
                                  if ((state.organizationName ?? '').isNotEmpty) ...[
                                    const SizedBox(height: 2),
                                    Text(
                                      state.organizationName!,
                                      style: AppTypography.body(
                                        11,
                                        color: AppColors.body,
                                        weight: FontWeight.w500,
                                      ),
                                    ),
                                  ],
                                  if (state.profileCreatedAt != null) ...[
                                    const SizedBox(height: 2),
                                    Text(
                                      '${state.tr('prof_member_since')}: ${state.formatDate(state.profileCreatedAt!)}',
                                      style: AppTypography.body(
                                        10,
                                        color: AppColors.muted,
                                      ),
                                    ),
                                  ],
                                  const SizedBox(height: 6),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 8,
                                      vertical: 3,
                                    ),
                                    decoration: BoxDecoration(
                                      color: _getRoleBadgeColor(
                                        role,
                                        isEndUser: state.isEndUserSession,
                                      ),
                                      borderRadius: BorderRadius.circular(6),
                                    ),
                                    child: Text(
                                      state.roleLabel.toUpperCase(),
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontSize: 10,
                                        fontWeight: FontWeight.w700,
                                        letterSpacing: 0.5,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 12),

                  // Quick Stats Row
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    child: Row(
                      children: [
                        Expanded(
                          child: _statCard(
                            context,
                            value: state.visibleBookmarkCount.toString(),
                            label: state.tr('prof_bookmarks_stat'),
                            onTap: () {
                              Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (_) => const BookmarksScreen(),
                                ),
                              );
                            },
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: _statCard(
                            context,
                            value: '${state.unreadCount}',
                            label: state.tr('prof_unread_alerts'),
                            onTap: () {
                              Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (_) => const NotificationsScreen(),
                                ),
                              );
                            },
                          ),
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 14),

                  // Role-Specific Primary Portal Card
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    child: _buildRolePortalActionCard(context, state),
                  ),

                  if (!state.isEndUserSession) const SizedBox(height: 14),

                  // Activity Card
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    child: _activityCard(context, state),
                  ),

                  const SizedBox(height: 18),

                  // Role Switcher Bar for Evaluation
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _sectionTitle(state.tr('sec_role_preview')),
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(color: AppColors.border),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                state.tr('prof_switch_role_hint'),
                                style: AppTypography.body(
                                  11,
                                  color: AppColors.muted,
                                ),
                              ),
                              const SizedBox(height: 8),
                              Wrap(
                                spacing: 6,
                                runSpacing: 6,
                                children: [
                                  _demoPill(context, state, AppRole.guest, '👤 Guest'),
                                  _demoPill(context, state, AppRole.dealer, '🏪 Dealer'),
                                  _demoPill(context, state, AppRole.distributor, '🏭 Distributor'),
                                  _demoPill(context, state, AppRole.employee, '💼 Employee'),
                                  _demoPill(context, state, AppRole.oemPartner, '🚜 OEM'),
                                  _demoPill(context, state, AppRole.admin, '⚙️ Admin'),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 20),

                  // Content Menu
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _sectionTitle(state.tr('sec_system_settings')),
                        _menuCard(
                          context,
                          items: [
                            _MenuItem(
                              label: state.tr('prof_language'),
                              value: currentLang['name'] ?? 'English',
                              screen: 'language',
                            ),
                            _MenuItem(
                              label: state.tr('prof_bookmarks'),
                              value: '${state.visibleBookmarkCount}',
                              screen: 'bookmarks',
                            ),
                            _MenuItem(
                              label: state.tr('prof_product_updates'),
                              value: state.tr('prof_active'),
                              screen: 'product-updates',
                            ),
                            _MenuItem(
                              label: state.tr('prof_notifications'),
                              value: state.trFormat(
                                'prof_unread_count',
                                {'count': '${state.unreadCount}'},
                              ),
                              screen: 'notifications',
                            ),
                          ],
                        ),

                        const SizedBox(height: 20),

                        _sectionTitle(state.tr('sec_account_portal')),
                        _menuCard(
                          context,
                          items: [
                            _MenuItem(
                              label: state.tr('prof_about'),
                              screen: 'about',
                            ),
                            _MenuItem(
                              label: state.tr('prof_contact'),
                              screen: 'contact',
                            ),
                            _MenuItem(
                              label: state.tr('prof_legal'),
                              screen: 'legal',
                            ),
                            _MenuItem(
                              label: state.tr('prof_app_settings'),
                              screen: 'settings',
                            ),
                          ],
                        ),

                        const SizedBox(height: 22),

                        // Logout Button
                        SizedBox(
                          width: double.infinity,
                          height: 48,
                          child: OutlinedButton(
                            onPressed: _signingOut
                                ? null
                                : () => _confirmSignOut(context, state),
                            style: OutlinedButton.styleFrom(
                              backgroundColor: const Color(0xFFFEE2E2),
                              foregroundColor: const Color(0xFFEF4444),
                              side: const BorderSide(color: Color(0xFFFECACA)),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                            ),
                            child: _signingOut
                                ? const SizedBox(
                                    width: 20,
                                    height: 20,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: Color(0xFFEF4444),
                                    ),
                                  )
                                : Text(
                                    state.tr('prof_sign_out').toUpperCase(),
                                    style: AppTypography.body(
                                      12,
                                      color: const Color(0xFFEF4444),
                                      weight: FontWeight.w700,
                                    ),
                                  ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  // Header Bar
  Widget _buildHeader(BuildContext context, AppState state) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(16, 8, 20, 14),
      color: AppColors.blue,
      child: Row(
        children: [
          IconButton(
            tooltip: state.tr('nav_home'),
            onPressed: () {
              if (Navigator.of(context).canPop()) {
                Navigator.of(context).pop();
              } else {
                state.setTab(0);
                Navigator.of(context).pushAndRemoveUntil(
                  MaterialPageRoute(builder: (_) => const MainNavigation()),
                  (route) => false,
                );
              }
            },
            icon: const Icon(Icons.arrow_back, color: Colors.white),
          ),
          const SizedBox(width: 4),
          Text(
            state.tr('header_profile'),
            style: AppTypography.heading(
              24,
              color: Colors.white,
              weight: FontWeight.w800,
            ).copyWith(letterSpacing: 1.5),
          ),
        ],
      ),
    );
  }

  Future<void> _openEditProfileDialog(
    BuildContext context,
    AppState state,
  ) async {
    final saved = await showDialog<bool>(
      context: context,
      builder: (_) => _EditProfileDialog(state: state),
    );
    if (saved == true && context.mounted) {
      ScaffoldMessenger.of(context).hideCurrentSnackBar();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(state.tr('prof_edit_success')),
          backgroundColor: AppColors.blue,
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  // Primary Role Action Card
  Widget _buildRolePortalActionCard(BuildContext context, AppState state) {
    final role = state.role;
    if (role == AppRole.admin) {
      return _portalCard(
        context,
        title: 'Admin Dashboard',
        subtitle: 'Catalogue management, notifications, documents & analytics',
        icon: Icons.admin_panel_settings,
        color: AppColors.blue,
        onTap: () {
          Navigator.push(
            context,
            MaterialPageRoute(builder: (_) => const AdminDashboardScreen()),
          );
        },
      );
    }
    if (role == AppRole.employee) {
      return _portalCard(
        context,
        title: 'CEAT Employee Portal',
        subtitle: 'Internal engineering specs, training & escalation directory',
        icon: Icons.badge_outlined,
        color: AppColors.blue,
        onTap: () {
          Navigator.push(
            context,
            MaterialPageRoute(builder: (_) => const EmployeePortalScreen()),
          );
        },
      );
    }
    if (role == AppRole.oemPartner) {
      return _portalCard(
        context,
        title: 'OEM Partner Portal',
        subtitle: 'Chassis fitment specs, 3D CAD boundaries & Tier-1 data',
        icon: Icons.precision_manufacturing_outlined,
        color: AppColors.orange,
        onTap: () {
          Navigator.push(
            context,
            MaterialPageRoute(builder: (_) => const OemPortalScreen()),
          );
        },
      );
    }
    if (role == AppRole.dealer) {
      return _portalCard(
        context,
        title: 'Authorized Dealer Portal',
        subtitle: 'Commercial margin schedules & dealer operations',
        icon: Icons.storefront_outlined,
        color: const Color(0xFF2D52C4),
        onTap: () {
          Navigator.push(
            context,
            MaterialPageRoute(builder: (_) => const DealerPortalScreen()),
          );
        },
      );
    }
    if (role == AppRole.distributor) {
      return _portalCard(
        context,
        title: 'Regional Distributor Portal',
        subtitle: 'Regional inventory allocation & supply chain support',
        icon: Icons.factory_outlined,
        color: const Color(0xFF162B6E),
        onTap: () {
          Navigator.push(
            context,
            MaterialPageRoute(builder: (_) => const DistributorPortalScreen()),
          );
        },
      );
    }
    return const SizedBox.shrink();
  }

  Widget _portalCard(
    BuildContext context, {
    required String title,
    required String subtitle,
    required IconData icon,
    required Color color,
    required VoidCallback onTap,
  }) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(16),
          ),
          child: Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(icon, color: Colors.white, size: 24),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: AppTypography.heading(15, color: Colors.white),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      subtitle,
                      style: AppTypography.body(
                        11,
                        color: Colors.white.withValues(alpha: 0.8),
                      ),
                    ),
                  ],
                ),
              ),
              const Icon(Icons.chevron_right, color: Colors.white),
            ],
          ),
        ),
      ),
    );
  }

  Widget _activityCard(BuildContext context, AppState state) {
    return Material(
      color: Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: const BorderSide(color: AppColors.border),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: () {
          Navigator.push(
            context,
            MaterialPageRoute(builder: (_) => const ActivityScreen()),
          );
        },
        child: Container(
          padding: const EdgeInsets.all(15),
          child: Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: AppColors.lightBlue,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(
                  Icons.show_chart_outlined,
                  color: AppColors.blue,
                  size: 20,
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      state.tr('prof_activity_title'),
                      style: AppTypography.body(13, weight: FontWeight.w600),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      state.tr('prof_activity_subtitle'),
                      style: AppTypography.body(10, color: AppColors.muted),
                    ),
                  ],
                ),
              ),
              const Icon(Icons.chevron_right, color: AppColors.muted),
            ],
          ),
        ),
      ),
    );
  }

  Widget _demoPill(
    BuildContext context,
    AppState state,
    AppRole role,
    String label,
  ) {
    final isCurrent = !state.isEndUserSession && state.role == role;
    return GestureDetector(
      onTap: () {
        if (role == AppRole.guest) {
          state.continueAsGuest();
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                state.trFormat('prof_switched_role', {'role': role.label}),
              ),
              duration: const Duration(seconds: 1),
            ),
          );
          return;
        }
        Navigator.of(context).push(
          MaterialPageRoute(
            builder: (_) => LoginScreen(initialRole: role),
          ),
        );
      },
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: isCurrent ? AppColors.blue : const Color(0xFFF2F4F8),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: isCurrent ? AppColors.blue : const Color(0xFFE4E7EF),
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 11,
            fontWeight: isCurrent ? FontWeight.w700 : FontWeight.w500,
            color: isCurrent ? Colors.white : const Color(0xFF333333),
          ),
        ),
      ),
    );
  }

  Widget _statCard(
    BuildContext context, {
    required String value,
    required String label,
    required VoidCallback onTap,
  }) {
    return Material(
      color: Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: const BorderSide(color: AppColors.border),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 14),
          alignment: Alignment.center,
          child: Column(
            children: [
              Text(
                value,
                style: AppTypography.heading(
                  22,
                  color: AppColors.blue,
                  weight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                label,
                style: AppTypography.body(10, color: AppColors.muted),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _sectionTitle(String title) {
    return Padding(
      padding: const EdgeInsets.only(left: 4, bottom: 8),
      child: Text(
        title,
        style: AppTypography.body(
          11,
          color: AppColors.muted,
          weight: FontWeight.w700,
        ).copyWith(letterSpacing: 1.1),
      ),
    );
  }

  Widget _menuCard(
    BuildContext context, {
    required List<_MenuItem> items,
  }) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: List.generate(
          items.length,
          (index) {
            final item = items[index];
            return Material(
              color: Colors.transparent,
              child: InkWell(
                onTap: () => _openMenuItem(context, item.screen),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 18,
                    vertical: 15,
                  ),
                  decoration: BoxDecoration(
                    border: index < items.length - 1
                        ? const Border(
                            bottom: BorderSide(color: Color(0xFFF2F4F8)),
                          )
                        : null,
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          item.label,
                          style: AppTypography.body(
                            13,
                            color: const Color(0xFF333333),
                          ),
                        ),
                      ),
                      if (item.value != null && item.value!.isNotEmpty)
                        Padding(
                          padding: const EdgeInsets.only(right: 8),
                          child: Text(
                            item.value!,
                            style: AppTypography.body(
                              11,
                              color: AppColors.muted,
                            ),
                          ),
                        ),
                      const Icon(
                        Icons.chevron_right,
                        size: 18,
                        color: Color(0xFFC8CEDF),
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  void _openMenuItem(BuildContext context, String screen) {
    Widget? page;
    switch (screen) {
      case 'language':
        page = const LanguageScreen();
        break;
      case 'bookmarks':
        page = const BookmarksScreen();
        break;
      case 'settings':
        page = const SettingsScreen();
        break;
      case 'about':
        page = const AboutScreen();
        break;
      case 'contact':
        page = const ContactPageScreen();
        break;
      case 'legal':
        page = const LegalScreen();
        break;
      case 'product-updates':
        page = const ProductUpdatesScreen();
        break;
      case 'notifications':
        page = const NotificationsScreen();
        break;
    }
    if (page != null) {
      Navigator.push(context, MaterialPageRoute(builder: (_) => page!));
    }
  }

  Future<void> _confirmSignOut(BuildContext context, AppState state) async {
    final confirmed = await CamsoConfirmationDialog.show(
      context,
      title: state.tr('prof_logout_title'),
      message: state.tr('prof_logout_message'),
      confirmLabel: state.tr('prof_logout_confirm'),
      cancelLabel: state.tr('btn_cancel'),
      isDestructive: true,
    );
    if (confirmed && mounted) {
      await _performSignOut(state);
    }
  }

  Future<void> _performSignOut(AppState state) async {
    setState(() => _signingOut = true);
    try {
      await state.signOut();
      if (!mounted) return;
      setState(() => _signingOut = false);
      CamsoFeedback.showSuccess(context, state.tr('prof_logout_success'));
    } catch (_) {
      if (!mounted) return;
      setState(() => _signingOut = false);
      CamsoFeedback.showError(context, state.tr('prof_logout_failed'));
    }
  }

  String _getInitials(String name) {
    final parts = name.trim().split(' ').where((p) => p.isNotEmpty).toList();
    if (parts.length >= 2) {
      return '${parts[0][0]}${parts[1][0]}'.toUpperCase();
    }
    if (parts.isNotEmpty) {
      return parts[0][0].toUpperCase();
    }
    return 'U';
  }

  Color _getRoleBadgeColor(AppRole role, {bool isEndUser = false}) {
    if (isEndUser) return AppColors.blue;
    switch (role) {
      case AppRole.admin:
        return AppColors.blue;
      case AppRole.employee:
        return const Color(0xFF16A34A);
      case AppRole.dealer:
        return AppColors.orange;
      case AppRole.distributor:
        return const Color(0xFF2563EB);
      case AppRole.oemPartner:
        return const Color(0xFFD97706);
      case AppRole.guest:
        return const Color(0xFF6B7280);
    }
  }
}

class _MenuItem {
  final String label;
  final String? value;
  final String screen;

  const _MenuItem({
    required this.label,
    this.value,
    required this.screen,
  });
}

class _EditProfileDialog extends StatefulWidget {
  final AppState state;

  const _EditProfileDialog({required this.state});

  @override
  State<_EditProfileDialog> createState() => _EditProfileDialogState();
}

class _EditProfileDialogState extends State<_EditProfileDialog> {
  late final TextEditingController _controller;
  String? _validationError;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.state.userDisplayName);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final text = _controller.text.trim();
    if (text.isEmpty) {
      setState(() {
        _validationError = widget.state.tr('prof_edit_name_required');
      });
      return;
    }
    if (text.length > 100) {
      setState(() {
        _validationError = widget.state.tr('auth_display_name_max');
      });
      return;
    }

    setState(() {
      _saving = true;
      _validationError = null;
    });

    try {
      await widget.state.updateProfileDisplayName(text);
      if (!mounted) return;
      Navigator.pop(context, true);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _validationError = e is AuthException
            ? e.message
            : widget.state.tr('prof_edit_failed');
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.state.tr('prof_edit_profile')),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            widget.state.tr('prof_display_name'),
            style: AppTypography.body(11, color: AppColors.muted),
          ),
          const SizedBox(height: 6),
          TextField(
            controller: _controller,
            enabled: !_saving,
            decoration: InputDecoration(
              hintText: widget.state.tr('auth_display_name_hint'),
              errorText: _validationError,
              border: const OutlineInputBorder(),
            ),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: _saving ? null : () => Navigator.pop(context, false),
          child: Text(widget.state.tr('btn_cancel')),
        ),
        ElevatedButton(
          onPressed: _saving ? null : _save,
          style: ElevatedButton.styleFrom(
            backgroundColor: AppColors.blue,
            foregroundColor: Colors.white,
          ),
          child: _saving
              ? const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: Colors.white,
                  ),
                )
              : Text(widget.state.tr('btn_save')),
        ),
      ],
    );
  }
}
