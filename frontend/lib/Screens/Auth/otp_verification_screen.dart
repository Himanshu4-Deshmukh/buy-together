import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../app_colors.dart';
import '../../ui/design_system.dart';

class OTPVerificationScreen extends StatefulWidget {
  const OTPVerificationScreen({super.key, this.data});

  final dynamic data;

  @override
  State<OTPVerificationScreen> createState() => _OTPVerificationScreenState();
}

class _OTPVerificationScreenState extends State<OTPVerificationScreen> {
  final TextEditingController _otpController = TextEditingController();
  Timer? _timer;
  int _secondsRemaining = 30;

  String get _phone {
    if (widget.data is Map) {
      return widget.data['phoneNumber']?.toString() ?? 'your number';
    }
    return 'your number';
  }

  @override
  void initState() {
    super.initState();
    _startTimer();
  }

  Future<void> _verifyOTP(BuildContext context, String value) async {
    await Navigator.of(context).pushNamedAndRemoveUntil(
      '/home',
      (route) => false,
    );
  }

  void _startTimer() {
    _timer?.cancel();
    setState(() => _secondsRemaining = 30);
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (_secondsRemaining <= 1) {
        timer.cancel();
        setState(() => _secondsRemaining = 0);
        return;
      }
      setState(() => _secondsRemaining--);
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    _otpController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    SystemChrome.setSystemUIOverlayStyle(
      const SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: Brightness.dark,
      ),
    );
    return Scaffold(
      backgroundColor: AppColors.canvasColor,
      appBar: AppBar(title: const Text('Verify your number')),
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 460),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const BrandMark(size: 52),
                const SizedBox(height: AppSpacing.xxl),
                Text(
                  'Enter the code sent to $_phone',
                  style: Theme.of(context).textTheme.headlineMedium,
                ),
                const SizedBox(height: AppSpacing.sm),
                const Text(
                  'Use the 6-digit code to verify your account and continue to your groups.',
                  style: TextStyle(
                    color: AppColors.mutedTextColor,
                    fontSize: 13,
                    height: 1.45,
                  ),
                ),
                const SizedBox(height: AppSpacing.xl),
                AppCard(
                  padding: const EdgeInsets.all(AppSpacing.xl),
                  child: Column(
                    children: [
                      AppTextField(
                        label: 'Verification code',
                        controller: _otpController,
                        icon: AppIcons.key,
                        hintText: '6-digit code',
                        keyboardType: TextInputType.number,
                        textCapitalization: TextCapitalization.none,
                        maxLength: 6,
                        autofocus: true,
                        onSubmitted: (value) => _verifyOTP(context, value),
                      ),
                      const SizedBox(height: AppSpacing.lg),
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              _secondsRemaining > 0
                                  ? 'Resend in ${_secondsRemaining}s'
                                  : 'Didn’t receive it?',
                              style: const TextStyle(
                                color: AppColors.mutedTextColor,
                                fontSize: 12.5,
                              ),
                            ),
                          ),
                          TextButton(
                            onPressed:
                                _secondsRemaining > 0 ? null : _startTimer,
                            child: const Text('Resend code'),
                          ),
                        ],
                      ),
                      const SizedBox(height: AppSpacing.md),
                      AppButton(
                        label: 'Verify and continue',
                        icon: AppIcons.shieldCheck,
                        onPressed: () =>
                            _verifyOTP(context, _otpController.text),
                        expanded: true,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
