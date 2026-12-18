import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/auth/auth_service.dart';
import '../core/auth/auth_session.dart';
import '../state/app_state.dart';
import '../theme/colors.dart';
import '../theme/typography.dart';

class RegisterScreen extends StatefulWidget {
  final Future<AuthSession> Function({
    required String email,
    required String password,
    String? displayName,
    required String preferredLanguage,
  })? onRegister;

  const RegisterScreen({super.key, this.onRegister});

  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  final _nameController = TextEditingController();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();

  bool _showPassword = false;
  bool _showConfirmPassword = false;
  bool _loading = false;

  String? _nameError;
  String? _emailError;
  String? _passwordError;
  String? _confirmPasswordError;
  String _submitError = '';

  static final RegExp _emailRegex = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    _confirmPasswordController.dispose();
    super.dispose();
  }

  bool _validate(AppState state) {
    final name = _nameController.text.trim();
    final email = _emailController.text.trim();
    final password = _passwordController.text;
    final confirm = _confirmPasswordController.text;

    String? nextNameErr;
    String? nextEmailErr;
    String? nextPassErr;
    String? nextConfirmErr;

    if (name.length > 100) {
      nextNameErr = state.tr('auth_display_name_max');
    }
    if (email.isEmpty) {
      nextEmailErr = state.tr('auth_email_required');
    } else if (!_emailRegex.hasMatch(email)) {
      nextEmailErr = state.tr('auth_email_invalid');
    }

    if (password.isEmpty) {
      nextPassErr = state.tr('auth_password_required');
    } else if (password.length < 8) {
      nextPassErr = state.tr('auth_password_min');
    }

    if (confirm.isEmpty) {
      nextConfirmErr = state.tr('auth_confirm_password_required');
    } else if (confirm != password) {
      nextConfirmErr = state.tr('auth_password_mismatch');
    }

    setState(() {
      _nameError = nextNameErr;
      _emailError = nextEmailErr;
      _passwordError = nextPassErr;
      _confirmPasswordError = nextConfirmErr;
      _submitError = '';
    });

    return nextNameErr == null &&
        nextEmailErr == null &&
        nextPassErr == null &&
        nextConfirmErr == null;
  }

  Future<void> _handleRegister() async {
    final state = context.read<AppState>();
    if (!_validate(state)) return;

    setState(() {
      _loading = true;
      _submitError = '';
    });

    try {
      await state.registerEndUser(
        email: _emailController.text.trim(),
        password: _passwordController.text,
        displayName: _nameController.text.trim(),
        onRegister: widget.onRegister,
      );

      if (!mounted) return;
      setState(() => _loading = false);

      final msg = state.lastBookmarkSyncSuccess == false
          ? state.tr('bm_sync_failed')
          : state.lastBookmarkSyncSuccess == true
              ? state.trFormat(
                  'bm_sync_success',
                  {'count': '${state.lastSyncedBookmarkCount}'},
                )
              : state.tr('auth_register_success');

      ScaffoldMessenger.of(context).hideCurrentSnackBar();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(msg),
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
        _loading = false;
        _submitError = e is AuthException
            ? e.message
            : state.tr('auth_register_failed');
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();

    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        child: Column(
          children: [
            Container(
              width: double.infinity,
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
              color: AppColors.blue,
              child: Column(
                children: [
                  Row(
                    children: [
                      GestureDetector(
                        onTap: _loading
                            ? null
                            : () {
                                if (Navigator.canPop(context)) {
                                  Navigator.pop(context);
                                } else {
                                  Navigator.pushReplacementNamed(
                                    context,
                                    '/login',
                                  );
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
                          horizontal: 10,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.15),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Text(
                          state.tr('header_register'),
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
                  const SizedBox(height: 4),
                  Text(
                    state.tr('auth_create_account_subtitle'),
                    textAlign: TextAlign.center,
                    style: AppTypography.body(
                      11,
                      color: Colors.white.withValues(alpha: 0.78),
                    ),
                  ),
                ],
              ),
            ),
            Container(height: 2, color: AppColors.orange),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(20, 18, 20, 24),
                children: [
                  _label(state.tr('auth_display_name_label')),
                  _buildTextField(
                    controller: _nameController,
                    hint: state.tr('auth_display_name_hint'),
                    icon: Icons.person_outline,
                    errorText: _nameError,
                    onChanged: (_) {
                      if (_nameError != null) {
                        setState(() => _nameError = null);
                      }
                    },
                  ),
                  const SizedBox(height: 14),
                  _label('${state.tr('auth_email_label')} *'),
                  _buildTextField(
                    controller: _emailController,
                    hint: state.tr('auth_email_hint'),
                    icon: Icons.alternate_email,
                    keyboardType: TextInputType.emailAddress,
                    errorText: _emailError,
                    onChanged: (_) {
                      if (_emailError != null) {
                        setState(() => _emailError = null);
                      }
                    },
                  ),
                  const SizedBox(height: 14),
                  _label('${state.tr('auth_password_label')} *'),
                  _buildPasswordField(
                    controller: _passwordController,
                    visible: _showPassword,
                    onToggleVisibility: () {
                      setState(() => _showPassword = !_showPassword);
                    },
                    errorText: _passwordError,
                    onChanged: (_) {
                      if (_passwordError != null) {
                        setState(() => _passwordError = null);
                      }
                    },
                  ),
                  const SizedBox(height: 14),
                  _label('${state.tr('auth_confirm_password_label')} *'),
                  _buildPasswordField(
                    controller: _confirmPasswordController,
                    visible: _showConfirmPassword,
                    onToggleVisibility: () {
                      setState(
                        () => _showConfirmPassword = !_showConfirmPassword,
                      );
                    },
                    errorText: _confirmPasswordError,
                    onChanged: (_) {
                      if (_confirmPasswordError != null) {
                        setState(() => _confirmPasswordError = null);
                      }
                    },
                  ),
                  const SizedBox(height: 16),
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
                  if (_submitError.isNotEmpty) ...[
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: const Color(0xFFFEE2E2),
                        border: Border.all(color: const Color(0xFFEF4444)),
                        borderRadius: BorderRadius.circular(8),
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
                              _submitError,
                              style: AppTypography.body(
                                11,
                                color: const Color(0xFFEF4444),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),
                  ],
                  SizedBox(
                    height: 48,
                    width: double.infinity,
                    child: ElevatedButton(
                      onPressed: _loading ? null : _handleRegister,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.blue,
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                        elevation: 0,
                      ),
                      child: _loading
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
                              state.tr('auth_register_btn'),
                              style: AppTypography.body(
                                13,
                                color: Colors.white,
                                weight: FontWeight.w700,
                              ),
                            ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        state.tr('auth_have_account'),
                        style: AppTypography.body(11, color: AppColors.muted),
                      ),
                      TextButton(
                        onPressed: _loading
                            ? null
                            : () {
                                if (Navigator.canPop(context)) {
                                  Navigator.pop(context);
                                } else {
                                  Navigator.pushReplacementNamed(
                                    context,
                                    '/login',
                                  );
                                }
                              },
                        child: Text(
                          state.tr('prof_sign_in'),
                          style: AppTypography.body(
                            11,
                            color: AppColors.blue,
                            weight: FontWeight.w700,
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

  Widget _buildTextField({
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
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 16,
                vertical: 14,
              ),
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

  Widget _buildPasswordField({
    required TextEditingController controller,
    required bool visible,
    required VoidCallback onToggleVisibility,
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
            obscureText: !visible,
            onChanged: onChanged,
            decoration: InputDecoration(
              hintText: '••••••••',
              hintStyle: AppTypography.body(13, color: AppColors.muted),
              prefixIcon: const Icon(
                Icons.lock_outline,
                size: 18,
                color: AppColors.muted,
              ),
              suffixIcon: IconButton(
                onPressed: onToggleVisibility,
                icon: Icon(
                  visible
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
}
