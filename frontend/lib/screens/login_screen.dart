import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/auth/auth_service.dart';
import '../models/app_role.dart';
import '../state/app_state.dart';
import '../theme/colors.dart';
import '../theme/typography.dart';
import 'register_screen.dart';

class LoginScreen extends StatefulWidget {
  final AppRole? initialRole;
  final bool initialEndUser;

  const LoginScreen({
    super.key,
    this.initialRole,
    this.initialEndUser = false,
  });

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final emailController = TextEditingController();
  final passwordController = TextEditingController();

  AppRole selectedRole = AppRole.dealer;
  bool isEndUserMode = false;
  bool showPassword = false;
  bool loading = false;
  String error = '';
  String? emailError;
  String? passwordError;

  static final RegExp _emailRegex = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');

  @override
  void initState() {
    super.initState();
    _applyDemoAccount(
      widget.initialRole ?? AppRole.dealer,
      endUser: widget.initialEndUser,
    );
  }

  void _applyDemoAccount(AppRole role, {bool endUser = false}) {
    setState(() {
      selectedRole = role;
      isEndUserMode = endUser;
      error = '';
      emailError = null;
      passwordError = null;
      if (endUser || role == AppRole.guest) {
        emailController.clear();
        passwordController.clear();
      } else {
        final demo = AuthService.demoAccounts.firstWhere(
          (d) => d.role == role,
          orElse: () => AuthService.demoAccounts.first,
        );
        emailController.text = demo.email;
        // Do not pre-populate dummy or fake passwords that fail real backend authentication.
        passwordController.clear();
      }
    });
  }

  @override
  void dispose() {
    emailController.dispose();
    passwordController.dispose();
    super.dispose();
  }

  Future<void> _handleLogin() async {
    final state = context.read<AppState>();
    final email = emailController.text.trim();
    final password = passwordController.text;

    String? nextEmailErr;
    String? nextPassErr;
    if (email.isEmpty) {
      nextEmailErr = state.tr('auth_email_required');
    } else if (!_emailRegex.hasMatch(email)) {
      nextEmailErr = state.tr('auth_email_invalid');
    }
    if (password.trim().isEmpty) {
      nextPassErr = state.tr('auth_password_required');
    }

    if (nextEmailErr != null || nextPassErr != null) {
      setState(() {
        emailError = nextEmailErr;
        passwordError = nextPassErr;
        error = '';
      });
      return;
    }

    setState(() {
      loading = true;
      error = '';
      emailError = null;
      passwordError = null;
    });

    try {
      await state.signIn(
        email: email,
        password: password,
        role: isEndUserMode ? AppRole.guest : selectedRole,
      );

      if (!mounted) return;
      setState(() => loading = false);

      final feedback = state.lastBookmarkSyncSuccess == false
          ? state.tr('bm_sync_failed')
          : state.lastBookmarkSyncSuccess == true
              ? state.trFormat(
                  'bm_sync_success',
                  {'count': '${state.lastSyncedBookmarkCount}'},
                )
              : state.tr('auth_sign_in_success');

      ScaffoldMessenger.of(context).hideCurrentSnackBar();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(feedback),
          backgroundColor: state.lastBookmarkSyncSuccess == false
              ? const Color(0xFFB45309)
              : AppColors.blue,
          behavior: SnackBarBehavior.floating,
        ),
      );

      Navigator.pushReplacementNamed(context, '/profile');
    } catch (e) {
      if (!mounted) return;
      setState(() {
        loading = false;
        error = e is AuthException
            ? e.message
            : state.tr('auth_sign_in_failed');
      });
    }
  }

  Future<void> _handleQuickDemoLogin(AppRole role) async {
    final state = context.read<AppState>();
    setState(() {
      loading = true;
      error = '';
      emailError = null;
      passwordError = null;
    });

    try {
      if (role == AppRole.guest && !isEndUserMode) {
        await state.continueAsGuest();
      } else {
        await state.signInAsDemo(role);
      }

      if (!mounted) return;
      setState(() => loading = false);

      if (role != AppRole.guest) {
        final feedback = state.lastBookmarkSyncSuccess == false
            ? state.tr('bm_sync_failed')
            : state.lastBookmarkSyncSuccess == true
                ? state.trFormat(
                    'bm_sync_success',
                    {'count': '${state.lastSyncedBookmarkCount}'},
                  )
                : state.tr('auth_sign_in_success');

        ScaffoldMessenger.of(context).hideCurrentSnackBar();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(feedback),
            backgroundColor: state.lastBookmarkSyncSuccess == false
                ? const Color(0xFFB45309)
                : AppColors.blue,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }

      Navigator.pushReplacementNamed(context, '/profile');
    } catch (_) {
      if (!mounted) return;
      setState(() {
        loading = false;
        error = state.tr('auth_quick_login_failed');
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final showCredentials = isEndUserMode || selectedRole != AppRole.guest;
    final activeRoleLabel = isEndUserMode
        ? state.tr('auth_end_user')
        : selectedRole.label;

    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        child: Column(
          children: [
            // Top Blue Header
            Container(
              width: double.infinity,
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
              color: AppColors.blue,
              child: Column(
                children: [
                  Row(
                    children: [
                      GestureDetector(
                        onTap: () {
                          if (Navigator.canPop(context)) {
                            Navigator.pop(context);
                          } else {
                            Navigator.pushReplacementNamed(context, '/profile');
                          }
                        },
                        child: Container(
                          width: 36,
                          height: 36,
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.12),
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(
                            Icons.arrow_back_ios_new,
                            color: Colors.white,
                            size: 17,
                          ),
                        ),
                      ),
                      const Spacer(),
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 10, vertical: 4),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.15),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Text(
                          state.tr('auth_badge'),
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 10,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 1,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Text(
                    state.tr('header_camso'),
                    style: AppTypography.heading(28).copyWith(
                      color: Colors.white,
                      letterSpacing: 3.3,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    state.tr('auth_sign_in_subtitle'),
                    style: AppTypography.body(
                      11,
                      color: Colors.white.withValues(alpha: 0.75),
                    ),
                  ),
                ],
              ),
            ),

            Container(height: 2, color: AppColors.orange),

            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
                children: [
                  // Demo Role Quick Switcher Bar
                  _label(state.tr('auth_select_user_type')),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      _roleChip(AppRole.guest, '👤 Guest', Icons.person_outline),
                      _roleChip(
                        AppRole.guest,
                        '🧑 ${state.tr('auth_end_user')}',
                        Icons.person_add_alt_1_outlined,
                        endUser: true,
                      ),
                      _roleChip(AppRole.dealer, '🏪 Dealer', Icons.storefront_outlined),
                      _roleChip(AppRole.distributor, '🏭 Distributor', Icons.factory_outlined),
                      _roleChip(AppRole.employee, '💼 Employee', Icons.badge_outlined),
                      _roleChip(AppRole.oemPartner, '🚜 OEM Partner', Icons.precision_manufacturing_outlined),
                      _roleChip(AppRole.admin, '⚙️ Admin', Icons.admin_panel_settings_outlined),
                    ],
                  ),

                  const SizedBox(height: 18),

                  // Role description banner
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: AppColors.lightBlue,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: const Color(0xFFC8CEDF)),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Icon(Icons.info_outline,
                            size: 16, color: AppColors.blue),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            _getRoleDescription(selectedRole, endUser: isEndUserMode),
                            style: AppTypography.body(11,
                                color: const Color(0xFF333333)),
                          ),
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 18),

                  if (showCredentials) ...[
                    _label(state.tr('auth_email_label')),
                    _inputField(
                      controller: emailController,
                      hint: state.tr('auth_email_hint'),
                      icon: Icons.alternate_email,
                      keyboardType: TextInputType.emailAddress,
                      errorText: emailError,
                      onChanged: (_) {
                        if (emailError != null) {
                          setState(() => emailError = null);
                        }
                      },
                    ),

                    const SizedBox(height: 14),

                    _label(state.tr('auth_password_label')),
                    Container(
                      decoration: BoxDecoration(
                        color: const Color(0xFFF9FAFB),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: passwordError != null
                              ? const Color(0xFFEF4444)
                              : const Color(0xFFE4E7EF),
                        ),
                      ),
                      child: TextField(
                        controller: passwordController,
                        obscureText: !showPassword,
                        onChanged: (_) {
                          if (passwordError != null) {
                            setState(() => passwordError = null);
                          }
                        },
                        decoration: InputDecoration(
                          hintText: '••••••••',
                          hintStyle: AppTypography.body(
                            13,
                            color: AppColors.muted,
                          ),
                          prefixIcon: const Icon(
                            Icons.lock_outline,
                            size: 18,
                            color: AppColors.muted,
                          ),
                          suffixIcon: IconButton(
                            onPressed: () {
                              setState(() => showPassword = !showPassword);
                            },
                            icon: Icon(
                              showPassword
                                  ? Icons.visibility_off_outlined
                                  : Icons.visibility_outlined,
                              size: 18,
                              color: AppColors.muted,
                            ),
                          ),
                          border: InputBorder.none,
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 14,
                          ),
                        ),
                        style: AppTypography.body(
                          13,
                          color: const Color(0xFF333333),
                        ),
                      ),
                    ),
                    if (passwordError != null)
                      Padding(
                        padding: const EdgeInsets.only(top: 4, left: 4),
                        child: Text(
                          passwordError!,
                          style: AppTypography.body(
                            11,
                            color: const Color(0xFFEF4444),
                          ),
                        ),
                      ),

                    Padding(
                      padding: const EdgeInsets.only(top: 6, bottom: 2),
                      child: Text(
                        state.trFormat('auth_password_helper', {'role': activeRoleLabel}),
                        style: AppTypography.body(11, color: AppColors.muted),
                      ),
                    ),

                    const SizedBox(height: 14),
                  ],

                  if (state.bookmarkSyncing)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: Row(
                        children: [
                          const SizedBox(
                            width: 14,
                            height: 14,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: AppColors.blue,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              state.tr('bm_syncing'),
                              style: AppTypography.body(11, color: AppColors.blue),
                            ),
                          ),
                        ],
                      ),
                    ),

                  if (error.isNotEmpty) ...[
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: const Color(0xFFFEE2E2),
                        border: Border.all(color: const Color(0xFFEF4444)),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Row(
                        children: [
                          const Icon(Icons.error_outline,
                              size: 16, color: Color(0xFFEF4444)),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              error,
                              style: AppTypography.body(11,
                                  color: const Color(0xFFEF4444)),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),
                  ],

                  // Login Button
                  SizedBox(
                    height: 48,
                    width: double.infinity,
                    child: ElevatedButton(
                      onPressed: loading
                          ? null
                          : (!showCredentials
                              ? () => _handleQuickDemoLogin(AppRole.guest)
                              : _handleLogin),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.blue,
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                        elevation: 0,
                      ),
                      child: loading
                          ? const SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                valueColor:
                                    AlwaysStoppedAnimation<Color>(Colors.white),
                              ),
                            )
                          : Text(
                              !showCredentials
                                  ? state.tr('auth_continue_guest')
                                  : state.trFormat(
                                      'auth_sign_in_as',
                                      {'role': activeRoleLabel.toUpperCase()},
                                    ),
                              style: AppTypography.body(
                                13,
                                color: Colors.white,
                                weight: FontWeight.w700,
                              ),
                            ),
                    ),
                  ),

                  const SizedBox(height: 16),

                  // Guest continuation remains available without credentials; partner/employee roles must authenticate via /auth/login
                  if (selectedRole == AppRole.guest && !isEndUserMode)
                    OutlinedButton.icon(
                      onPressed: loading
                          ? null
                          : () => _handleQuickDemoLogin(selectedRole),
                      icon: const Icon(Icons.bolt, size: 16, color: AppColors.orange),
                      label: Text(
                        state.trFormat('auth_fast_login', {'role': selectedRole.label}),
                        style: const TextStyle(
                          fontSize: 12,
                          color: Color(0xFF333333),
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        side: const BorderSide(color: Color(0xFFE4E7EF)),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                    ),

                  const SizedBox(height: 12),

                  // End-User Sign-Up Entry Point
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        state.tr('auth_no_account'),
                        style: AppTypography.body(11, color: AppColors.muted),
                      ),
                      TextButton(
                        onPressed: loading
                            ? null
                            : () {
                                Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                    builder: (_) => const RegisterScreen(),
                                  ),
                                );
                              },
                        child: Text(
                          state.tr('auth_create_account'),
                          style: AppTypography.body(
                            11,
                            color: AppColors.orange,
                            weight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ),

                  // Continue Without Sign-in
                  if (showCredentials)
                    Center(
                      child: TextButton(
                        onPressed: loading
                            ? null
                            : () => _handleQuickDemoLogin(AppRole.guest),
                        child: Text(
                          state.tr('auth_continue_guest_link'),
                          style: AppTypography.body(
                            11,
                            color: AppColors.muted,
                            weight: FontWeight.w600,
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
    );
  }

  Widget _roleChip(
    AppRole role,
    String label,
    IconData icon, {
    bool endUser = false,
  }) {
    final isSelected = endUser
        ? isEndUserMode
        : (!isEndUserMode && selectedRole == role);
    return GestureDetector(
      onTap: () => _applyDemoAccount(role, endUser: endUser),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
        decoration: BoxDecoration(
          color: isSelected ? AppColors.blue : const Color(0xFFF2F4F8),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: isSelected ? AppColors.blue : const Color(0xFFE4E7EF),
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 11,
            fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
            color: isSelected ? Colors.white : const Color(0xFF333333),
          ),
        ),
      ),
    );
  }

  Widget _label(String text) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Text(
        text,
        style: AppTypography.body(
          10,
          color: const Color(0xFF6B7280),
          weight: FontWeight.w700,
        ).copyWith(letterSpacing: 1),
      ),
    );
  }

  Widget _inputField({
    required TextEditingController controller,
    required String hint,
    required IconData icon,
    TextInputType? keyboardType,
    String? errorText,
    ValueChanged<String>? onChanged,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          decoration: BoxDecoration(
            color: const Color(0xFFF9FAFB),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: errorText != null
                  ? const Color(0xFFEF4444)
                  : const Color(0xFFE4E7EF),
            ),
          ),
          child: TextField(
            controller: controller,
            keyboardType: keyboardType,
            onChanged: onChanged,
            decoration: InputDecoration(
              hintText: hint,
              hintStyle: AppTypography.body(13, color: AppColors.muted),
              prefixIcon: Icon(icon, size: 18, color: AppColors.muted),
              border: InputBorder.none,
              contentPadding:
                  const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            ),
            style: AppTypography.body(13, color: const Color(0xFF333333)),
          ),
        ),
        if (errorText != null)
          Padding(
            padding: const EdgeInsets.only(top: 4, left: 4),
            child: Text(
              errorText,
              style: AppTypography.body(11, color: const Color(0xFFEF4444)),
            ),
          ),
      ],
    );
  }

  String _getRoleDescription(AppRole role, {bool endUser = false}) {
    if (endUser) {
      return 'End User: Sign in with your registered email and password to sync bookmarks and submit product feedback.';
    }
    switch (role) {
      case AppRole.guest:
        return 'Guest: Browse public catalogue, save local bookmarks, and use pressure & TKPH calculators. Restricted documents require signing in.';
      case AppRole.dealer:
        return 'Dealer (Alpine Equipment GmbH): Access dealer pricing schedules, commercial margins, warranty claim manuals, and save calculator outputs.';
      case AppRole.distributor:
        return 'Distributor (CEAT DACH): Access regional supply chain allocation, distributor logistics manuals, and dealer network support.';
      case AppRole.employee:
        return 'CEAT Employee (Jean Schmidt): Access internal employee handbook, technical specifications, and field engineering escalation directory.';
      case AppRole.oemPartner:
        return 'OEM Partner (Caterpillar OEM): Access 3D CAD models, chassis fitment tolerances, and Tier-1 quality compliance records.';
      case AppRole.admin:
        return 'Admin (Alex Morgan): Content management access for products, categories, documents, notifications, product updates, and catalogue analytics.';
    }
  }
}
