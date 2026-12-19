import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../../core/network/api_client.dart';
import '../../Services/Providers/auth.provider.dart';
import '../../ui/design_system.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key, this.returnSlotId});

  final String? returnSlotId;

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _resetToken = TextEditingController();
  static const _storage = FlutterSecureStorage();
  bool _registering = false;
  bool _resetting = false;
  bool _busy = false;
  bool _obscure = true;

  @override
  void initState() {
    super.initState();
    _continueSession();
  }

  Future<void> _continueSession() async {
    final token = await _storage.read(key: 'accessToken');
    if (token != null && mounted) {
      _navigateAfterLogin();
    }
  }

  void _navigateAfterLogin() {
    final navigator = Navigator.of(context);
    final isAdmin = AuthProvider.of(context).isAdmin;
    navigator.pushNamedAndRemoveUntil(
      isAdmin ? '/admin' : '/home',
      (_) => false,
    );
    final slotId = widget.returnSlotId;
    if (!isAdmin && slotId != null && slotId.isNotEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (navigator.mounted) {
          navigator.pushNamed('/slots/detail', arguments: slotId);
        }
      });
    }
  }

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    _password.dispose();
    _resetToken.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _busy = true);
    try {
      final response = await ApiClient.instance.post<Map<String, dynamic>>(
        _registering
            ? '/auth/register'
            : _resetting
                ? '/auth/reset-password'
                : '/auth/login',
        data: {
          if (_registering) 'fullName': _name.text.trim(),
          if (_resetting) 'token': _resetToken.text.trim(),
          if (!_resetting) 'email': _email.text.trim(),
          'password': _password.text,
        },
      );
      final data = response.data!;
      if (_resetting) {
        if (!mounted) return;
        setState(() {
          _resetting = false;
          _password.clear();
          _resetToken.clear();
        });
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
            content: Text('Password reset. Log in with your new password.')));
        return;
      }
      if (!mounted) return;
      await AuthProvider.of(context).setTokens(
        data['accessToken'] as String,
        data['refreshToken'] as String,
        userProfile: data['user'] is Map
            ? Map<String, dynamic>.from(data['user'] as Map)
            : null,
      );
      if (mounted) {
        _navigateAfterLogin();
      }
    } catch (error) {
      if (!mounted) return;
      final responseData = error is DioException ? error.response?.data : null;
      final message = responseData is Map
          ? (responseData['message'] is List
              ? (responseData['message'] as List).join('\n')
              : responseData['message']?.toString())
          : null;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(
            message ?? 'Could not connect. Check your details and try again.'),
      ));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _forgotPassword() async {
    if (!_email.text.contains('@')) {
      ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Enter your email address first.')));
      return;
    }
    try {
      final response = await ApiClient.instance.post<Map<String, dynamic>>(
          '/auth/forgot-password',
          data: {'email': _email.text.trim()});
      if (!mounted) return;
      final token = response.data?['developmentToken']?.toString();
      setState(() {
        _resetting = true;
        _registering = false;
        if (token != null) _resetToken.text = token;
      });
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(token == null
              ? 'Check your email for the one-time reset token.'
              : 'Development reset token loaded.')));
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
            content: Text('Could not request a reset token. Try again.')));
      }
    }
  }

  void _switchMode({required bool registering}) {
    setState(() {
      _registering = registering;
      _resetting = false;
      _resetToken.clear();
    });
  }

  String get _title => _resetting
      ? 'Reset your password'
      : _registering
          ? 'Join the community'
          : 'Welcome to BuyTogether';

  String get _subtitle => _resetting
      ? 'Choose a new password for your account.'
      : _registering
          ? 'Create an account and start saving together.'
          : 'Sign in to keep your group buying journey going.';

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final isWide = size.width >= 900;
    final compact = !isWide && size.height <= 850;

    return Scaffold(
      backgroundColor: AppColors.ivory,
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1120),
            child: isWide ? _wideLayout() : _compactLayout(dense: compact),
          ),
        ),
      ),
    );
  }

  Widget _wideLayout() => Row(
        children: [
          Expanded(child: _brandPanel(compact: false)),
          const SizedBox(width: AppSpacing.xxxl),
          SizedBox(width: 420, child: _formPanel()),
        ],
      );

  Widget _compactLayout({required bool dense}) => SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.lg,
          AppSpacing.md,
          AppSpacing.lg,
          AppSpacing.lg,
        ),
        child: Column(
          children: [
            _brandPanel(compact: true, dense: dense),
            SizedBox(height: dense ? AppSpacing.md : AppSpacing.xl),
            _formPanel(dense: dense),
          ],
        ),
      );

  Widget _brandPanel({required bool compact, bool dense = false}) => Container(
        padding: EdgeInsets.all(
            dense ? AppSpacing.md : compact ? AppSpacing.xl : AppSpacing.xxl),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(AppRadius.xl),
          gradient: const LinearGradient(
            colors: [AppColors.dark, AppColors.emeraldDark],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          border:
              Border.all(color: AppColors.goldHairline.withValues(alpha: 0.5)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: compact ? MainAxisSize.min : MainAxisSize.max,
          children: [
            Row(
              children: [
                BrandMark(size: dense ? 34 : 44, showShadow: false),
                SizedBox(width: dense ? AppSpacing.sm : AppSpacing.md),
                const Text(
                  'BuyTogether',
                  style: TextStyle(
                    color: AppColors.ivory,
                    fontFamily: AppFonts.display,
                    fontSize: 20,
                    fontWeight: FontWeight.w600,
                    fontVariations: <FontVariation>[
                      FontVariation('wght', 600),
                    ],
                  ),
                ),
              ],
            ),
            SizedBox(
                height: dense
                    ? AppSpacing.sm
                    : compact
                        ? AppSpacing.xl
                        : AppSpacing.xxxl),
            Text(
              'Buy together.\nSave together.',
              style: TextStyle(
                color: AppColors.ivory,
                fontFamily: AppFonts.display,
                fontSize: dense ? 23 : compact ? 30 : 46,
                height: dense ? 1.02 : 1.1,
                fontWeight: FontWeight.w600,
                fontVariations: const <FontVariation>[
                  FontVariation('wght', 600),
                ],
                letterSpacing: -1,
              ),
            ),
            SizedBox(height: dense ? AppSpacing.xs : AppSpacing.lg),
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Text(
                'Verified buying groups, transparent discounts and one simple checkout when the group closes.',
                style: TextStyle(
                  color: AppColors.goldPale,
                  fontSize: dense ? 12 : 15,
                  height: dense ? 1.25 : 1.55,
                ),
              ),
            ),
            if (!compact) const Spacer(),
            SizedBox(
                height: dense
                    ? AppSpacing.sm
                    : compact
                        ? AppSpacing.xl
                        : AppSpacing.xxl),
            Wrap(
              spacing: dense ? AppSpacing.xs : AppSpacing.sm,
              runSpacing: dense ? AppSpacing.xs : AppSpacing.sm,
              children: const [
                _TrustChip(
                    icon: AppIcons.shieldCheck, label: 'Verified groups'),
                _TrustChip(icon: AppIcons.percent, label: 'Live discounts'),
                _TrustChip(icon: AppIcons.inbox, label: 'Auto bookings'),
              ],
            ),
          ],
        ),
      );

  Widget _formPanel({bool dense = false}) => AppCard(
        padding: EdgeInsets.all(dense ? AppSpacing.md : AppSpacing.xxl),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            if (!_resetting)
              Container(
                padding: const EdgeInsets.all(AppSpacing.xs),
                decoration: BoxDecoration(
                  color: AppColors.ivory,
                  borderRadius: BorderRadius.circular(AppRadius.md),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: _ModeTab(
                        label: 'Log in',
                        selected: !_registering,
                        onTap: () => _switchMode(registering: false),
                      ),
                    ),
                    Expanded(
                      child: _ModeTab(
                        label: 'Sign up',
                        selected: _registering,
                        onTap: () => _switchMode(registering: true),
                      ),
                    ),
                  ],
                ),
              ),
            SizedBox(
                height: _resetting
                    ? 0
                    : dense
                        ? AppSpacing.md
                        : AppSpacing.xl),
            Text(
              _title,
              style: dense
                  ? Theme.of(context).textTheme.titleLarge
                  : Theme.of(context).textTheme.headlineMedium,
            ),
            SizedBox(height: dense ? AppSpacing.xs : AppSpacing.sm),
            Text(
              _subtitle,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: AppColors.bodyColor,
                  ),
            ),
            SizedBox(height: dense ? AppSpacing.md : AppSpacing.xl),
            Form(
              key: _formKey,
              child: Column(
                children: [
                  if (_registering) ...[
                    AppTextField(
                      label: 'Full name',
                      controller: _name,
                      icon: AppIcons.user,
                      validator: (value) =>
                          value == null || value.trim().length < 2
                              ? 'Enter your name'
                              : null,
                    ),
                    SizedBox(height: dense ? AppSpacing.sm : AppSpacing.md),
                  ],
                  if (!_resetting) ...[
                    AppTextField(
                      label: 'Email address',
                      controller: _email,
                      icon: AppIcons.mail,
                      keyboardType: TextInputType.emailAddress,
                      validator: (value) =>
                          value == null || !value.contains('@')
                              ? 'Enter a valid email'
                              : null,
                    ),
                    SizedBox(height: dense ? AppSpacing.sm : AppSpacing.lg),
                  ],
                  if (_resetting)
                    AppTextField(
                      label: 'One-time token from your email',
                      controller: _resetToken,
                      icon: AppIcons.key,
                      validator: (value) => value == null || value.length < 32
                          ? 'Enter the reset token'
                          : null,
                    ),
                  if (_resetting)
                    SizedBox(height: dense ? AppSpacing.sm : AppSpacing.md),
                  AppTextField(
                    label: _resetting ? 'New password' : 'Password',
                    controller: _password,
                    icon: AppIcons.lock,
                    obscureText: _obscure,
                    suffixIcon: IconButton(
                      onPressed: () => setState(() => _obscure = !_obscure),
                      tooltip: _obscure ? 'Show password' : 'Hide password',
                      icon: Icon(
                        _obscure ? AppIcons.eye : AppIcons.eyeOff,
                        size: 18,
                        color: AppColors.bodyColor,
                      ),
                    ),
                    validator: (value) => value == null || value.length < 8
                        ? 'Use at least 8 characters'
                        : null,
                  ),
                  SizedBox(height: dense ? AppSpacing.md : AppSpacing.xl),
                  AppButton(
                    label: _resetting
                        ? 'Save new password'
                        : _registering
                            ? 'Create account'
                            : 'Log in',
                    onPressed: _submit,
                    loading: _busy,
                    expanded: true,
                    height: dense ? 44 : 50,
                    icon: _resetting ? null : AppIcons.arrowRight,
                  ),
                ],
              ),
            ),
            if (!_registering && !_resetting) ...[
              SizedBox(height: dense ? AppSpacing.xs : AppSpacing.md),
              Align(
                alignment: Alignment.centerRight,
                child: TextButton(
                  onPressed: _busy ? null : _forgotPassword,
                  child: const Text('Forgot password?'),
                ),
              ),
            ],
            SizedBox(height: dense ? AppSpacing.xs : AppSpacing.md),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  _resetting
                      ? 'Remembered it?'
                      : _registering
                          ? 'Already have an account?'
                          : 'New to BuyTogether?',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
                TextButton(
                  onPressed: _busy
                      ? null
                      : () {
                          if (_resetting) {
                            setState(() {
                              _resetting = false;
                              _resetToken.clear();
                            });
                          } else {
                            _switchMode(registering: !_registering);
                          }
                        },
                  child: Text(
                    _resetting
                        ? 'Back to log in'
                        : _registering
                            ? 'Log in'
                            : 'Create an account',
                  ),
                ),
              ],
            ),
            Center(
              child: TextButton.icon(
                onPressed: () => Navigator.of(context).pushNamed('/onboarding'),
                style: dense
                    ? TextButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 4),
                        minimumSize: const Size(0, 32),
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      )
                    : null,
                icon: const Icon(AppIcons.sparkles, size: 15),
                label: const Text('See how it works'),
              ),
            ),
          ],
        ),
      );
}

class _ModeTab extends StatelessWidget {
  const _ModeTab({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return AnimatedContainer(
      duration: AppMotion.fast,
      decoration: BoxDecoration(
        color: selected ? AppColors.emerald : Colors.transparent,
        borderRadius: BorderRadius.circular(AppRadius.md),
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(AppRadius.md),
          child: Container(
            height: 42,
            alignment: Alignment.center,
            child: Text(
              label,
              style: TextStyle(
                color: selected ? AppColors.ivory : AppColors.bodyColor,
                fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
                fontSize: 13,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _TrustChip extends StatelessWidget {
  const _TrustChip({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.md,
        vertical: AppSpacing.sm,
      ),
      decoration: BoxDecoration(
        color: AppColors.gold.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(AppRadius.pill),
        border: Border.all(color: AppColors.gold.withValues(alpha: 0.35)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 15, color: AppColors.gold),
          const SizedBox(width: AppSpacing.sm),
          Text(
            label,
            style: const TextStyle(
              color: AppColors.ivory,
              fontSize: 11.5,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}
