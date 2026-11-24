import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:dio/dio.dart';

import '../../app_colors.dart';
import '../../core/network/api_client.dart';
import '../../Services/Providers/auth.provider.dart';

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
    navigator.pushNamedAndRemoveUntil('/home', (_) => false);
    final slotId = widget.returnSlotId;
    if (slotId != null && slotId.isNotEmpty) {
      navigator.pushNamed('/slots/detail', arguments: slotId);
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

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xffF6F7F5),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(22),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 440),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 56,
                    height: 56,
                    decoration: BoxDecoration(
                        color: AppColors.primaryGreenColor,
                        borderRadius: BorderRadius.circular(18)),
                    child: const Icon(Icons.handshake_outlined,
                        color: Colors.white, size: 30),
                  ),
                  const SizedBox(height: 25),
                  Text(
                      _resetting
                          ? 'Reset your password'
                          : _registering
                              ? 'Join the community'
                              : 'Welcome to BuyTogether',
                      style: const TextStyle(
                          fontSize: 27,
                          fontWeight: FontWeight.w800,
                          height: 1.1)),
                  const SizedBox(height: 8),
                  const Text('Buy Together. Save Together.',
                      style: TextStyle(fontSize: 15, color: Color(0xff667068))),
                  const SizedBox(height: 28),
                  Form(
                    key: _formKey,
                    child: Column(children: [
                      if (_registering) ...[
                        _field(_name, 'Full name',
                            icon: Icons.person_outline,
                            validator: (value) =>
                                value == null || value.trim().length < 2
                                    ? 'Enter your name'
                                    : null),
                        const SizedBox(height: 12),
                      ],
                      if (!_resetting)
                        _field(_email, 'Email address',
                            icon: Icons.mail_outline,
                            keyboardType: TextInputType.emailAddress,
                            validator: (value) =>
                                value == null || !value.contains('@')
                                    ? 'Enter a valid email'
                                    : null),
                      if (_resetting)
                        _field(_resetToken, 'One-time token from your email',
                            icon: Icons.key_outlined,
                            validator: (value) =>
                                value == null || value.length < 32
                                    ? 'Enter the reset token'
                                    : null),
                      const SizedBox(height: 12),
                      _field(
                          _password, _resetting ? 'New password' : 'Password',
                          icon: Icons.lock_outline,
                          obscure: _obscure,
                          suffix: IconButton(
                              onPressed: () =>
                                  setState(() => _obscure = !_obscure),
                              icon: Icon(_obscure
                                  ? Icons.visibility_outlined
                                  : Icons.visibility_off_outlined)),
                          validator: (value) =>
                              value == null || value.length < 8
                                  ? 'Use at least 8 characters'
                                  : null),
                      const SizedBox(height: 20),
                      SizedBox(
                          width: double.infinity,
                          height: 52,
                          child: FilledButton(
                              onPressed: _busy ? null : _submit,
                              style: FilledButton.styleFrom(
                                  backgroundColor: AppColors.primaryGreenColor,
                                  shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(14))),
                              child: _busy
                                  ? const SizedBox(
                                      width: 22,
                                      height: 22,
                                      child: CircularProgressIndicator(
                                          strokeWidth: 2, color: Colors.white))
                                  : Text(
                                      _resetting
                                          ? 'Save new password'
                                          : _registering
                                              ? 'Create account'
                                              : 'Log in',
                                      style: const TextStyle(
                                          fontSize: 15,
                                          fontWeight: FontWeight.bold)))),
                    ]),
                  ),
                  const SizedBox(height: 15),
                  if (!_registering && !_resetting)
                    Center(
                        child: TextButton(
                            onPressed: _busy ? null : _forgotPassword,
                            child: const Text('Forgot password?',
                                style: TextStyle(
                                    color: AppColors.primaryGreenColor)))),
                  Center(
                      child: TextButton(
                          onPressed: _busy
                              ? null
                              : () => setState(() {
                                    if (_resetting) {
                                      _resetting = false;
                                      _resetToken.clear();
                                    } else {
                                      _registering = !_registering;
                                    }
                                  }),
                          child: Text(
                              _resetting
                                  ? 'Back to log in'
                                  : _registering
                                      ? 'Already have an account? Log in'
                                      : 'New to BuyTogether? Create an account',
                              style: const TextStyle(
                                  color: AppColors.primaryGreenColor,
                                  fontWeight: FontWeight.bold)))),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _field(TextEditingController controller, String label,
          {required IconData icon,
          TextInputType? keyboardType,
          bool obscure = false,
          Widget? suffix,
          String? Function(String?)? validator}) =>
      TextFormField(
        controller: controller,
        keyboardType: keyboardType,
        obscureText: obscure,
        validator: validator,
        decoration: InputDecoration(
          labelText: label,
          prefixIcon: Icon(icon, color: AppColors.primaryGreenColor),
          suffixIcon: suffix,
          filled: true,
          fillColor: Colors.white,
          border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: BorderSide.none),
          enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: BorderSide.none),
          focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: const BorderSide(color: AppColors.primaryGreenColor)),
        ),
      );
}
