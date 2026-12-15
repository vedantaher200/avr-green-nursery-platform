import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../../core/localization/app_strings.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/enterprise_components.dart';
import '../../../../core/widgets/language_selector_dialog.dart';
import '../../data/providers/auth_provider.dart';

class OtpVerificationScreen extends ConsumerStatefulWidget {
  final String phone;
  const OtpVerificationScreen({super.key, required this.phone});

  @override
  ConsumerState<OtpVerificationScreen> createState() => _OtpVerificationScreenState();
}

class _OtpVerificationScreenState extends ConsumerState<OtpVerificationScreen> {
  final _otpCtrl = TextEditingController();
  bool _sending = false;
  bool _verifying = false;
  String? _devOtp;

  @override
  void dispose() {
    _otpCtrl.dispose();
    super.dispose();
  }

  Future<void> _sendOtp() async {
    setState(() => _sending = true);
    try {
      final client = ref.read(apiClientProvider);
      final res = await client.dio.post('/auth/otp/send', data: {'phone': widget.phone});
      final data = res.data['data'] as Map<String, dynamic>? ?? {};
      if (mounted) {
        setState(() => _devOtp = data['otp']?.toString());
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('OTP sent successfully'), backgroundColor: AVRColors.primaryGreen),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to send OTP: $e'), backgroundColor: AVRColors.error),
        );
      }
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  Future<void> _verifyOtp() async {
    if (_otpCtrl.text.trim().length != 6) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Enter 6-digit OTP'), backgroundColor: AVRColors.error),
      );
      return;
    }
    setState(() => _verifying = true);
    try {
      final client = ref.read(apiClientProvider);
      await client.dio.post('/auth/otp/verify', data: {
        'phone': widget.phone,
        'otp': _otpCtrl.text.trim(),
      });
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Phone verified successfully'), backgroundColor: AVRColors.success),
        );
        context.go('/login');
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Invalid or expired OTP'), backgroundColor: AVRColors.error),
        );
      }
    } finally {
      if (mounted) setState(() => _verifying = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    ref.watch(appLanguageProvider);
    final theme = Theme.of(context);
    final border = theme.dividerTheme.color ?? AVRColors.enterpriseBorder;

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      appBar: AppBar(
        title: Text(ref.tr('verify_otp')),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_rounded),
          onPressed: () => context.go('/login'),
        ),
        actions: const [LanguageSelectorButton()],
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 440),
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Container(
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                color: theme.cardTheme.color ?? AVRColors.whiteSurface,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: border),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Container(
                    width: 48,
                    height: 48,
                    decoration: BoxDecoration(
                      color: AVRColors.enterpriseGreenSurface,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Icon(Icons.sms_outlined, color: AVRColors.primaryGreen),
                  ),
                  const SizedBox(height: 14),
                  Text(
                    '${ref.tr('verify_otp')} • ${widget.phone.isEmpty ? 'Phone' : widget.phone}',
                    style: AVRTextStyles.titleMedium,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Enter the 6-digit verification code sent to your mobile.',
                    style: AVRTextStyles.bodySmall.copyWith(color: AVRColors.enterpriseTextSecondary),
                  ),
                  const SizedBox(height: 16),
                  if (_devOtp != null)
                    Container(
                      padding: const EdgeInsets.all(10),
                      margin: const EdgeInsets.only(bottom: 12),
                      decoration: BoxDecoration(
                        color: AVRColors.enterpriseGreenSurface,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(
                        'Dev OTP: $_devOtp',
                        textAlign: TextAlign.center,
                        style: AVRTextStyles.labelLarge.copyWith(color: AVRColors.deepEmerald),
                      ),
                    ),
                  CustomTextField(
                    controller: _otpCtrl,
                    label: '6-digit OTP',
                    hint: '000000',
                    prefixIcon: Icons.password_rounded,
                    keyboardType: TextInputType.number,
                    maxLength: 6,
                  ),
                  const SizedBox(height: 16),
                  PrimaryButton(
                    label: ref.tr('verify_otp'),
                    icon: Icons.verified_outlined,
                    isLoading: _verifying,
                    fullWidth: true,
                    onPressed: _verifyOtp,
                  ),
                  const SizedBox(height: 8),
                  TextButton(
                    onPressed: _sending ? null : _sendOtp,
                    child: Text(_sending ? 'Sending...' : 'Send / Resend OTP'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
