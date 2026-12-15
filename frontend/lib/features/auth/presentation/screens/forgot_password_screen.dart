import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/enterprise_components.dart';
import '../../data/providers/auth_provider.dart';

class ForgotPasswordScreen extends ConsumerStatefulWidget {
  const ForgotPasswordScreen({super.key});

  @override
  ConsumerState<ForgotPasswordScreen> createState() => _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends ConsumerState<ForgotPasswordScreen> {
  final _identifierCtrl = TextEditingController();
  final _tokenCtrl = TextEditingController();
  final _newPassCtrl = TextEditingController();
  bool _isLoading = false;
  bool _tokenRequested = false;
  bool _obscurePass = true;
  String? _devTokenHint;

  @override
  void dispose() {
    _identifierCtrl.dispose();
    _tokenCtrl.dispose();
    _newPassCtrl.dispose();
    super.dispose();
  }

  Future<void> _requestToken() async {
    final id = _identifierCtrl.text.trim();
    if (id.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Enter email or mobile number'), backgroundColor: AVRColors.error),
      );
      return;
    }
    setState(() => _isLoading = true);
    try {
      final res = await ref.read(authStateProvider.notifier).forgotPassword(id);
      if (mounted) {
        setState(() {
          _tokenRequested = true;
          _devTokenHint = res['resetToken'] as String?;
          if (_devTokenHint != null) {
            _tokenCtrl.text = _devTokenHint!;
          }
        });
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(res['message']?.toString() ?? 'Reset instructions generated'),
            backgroundColor: AVRColors.primaryGreen,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Request failed: $e'), backgroundColor: AVRColors.error),
        );
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _resetPassword() async {
    if (_tokenCtrl.text.trim().isEmpty || _newPassCtrl.text.length < 6) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Enter valid reset token and password (min 6 characters)'),
          backgroundColor: AVRColors.error,
        ),
      );
      return;
    }
    setState(() => _isLoading = true);
    try {
      await ref.read(authStateProvider.notifier).resetPassword(
            _tokenCtrl.text.trim(),
            _newPassCtrl.text,
          );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Password reset successfully. Please sign in.'),
            backgroundColor: AVRColors.success,
          ),
        );
        context.go('/login');
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Reset failed: $e'), backgroundColor: AVRColors.error),
        );
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final border = theme.dividerTheme.color ?? AVRColors.enterpriseBorder;

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      appBar: AppBar(
        title: const Text('Reset Password / PIN'),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_rounded),
          onPressed: () => context.go('/login'),
        ),
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 460),
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: Container(
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                color: theme.cardTheme.color ?? AVRColors.whiteSurface,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: border),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Container(
                    width: 52,
                    height: 52,
                    decoration: BoxDecoration(
                      color: AVRColors.enterpriseGreenSurface,
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: const Icon(Icons.lock_reset_rounded, size: 28, color: AVRColors.primaryGreen),
                  ),
                  const SizedBox(height: 16),
                  Text('Account Recovery', style: AVRTextStyles.titleLarge),
                  const SizedBox(height: 6),
                  Text(
                    'Enter your registered email or mobile number to request a password reset token.',
                    style: AVRTextStyles.bodySmall.copyWith(color: AVRColors.enterpriseTextSecondary),
                  ),
                  const SizedBox(height: 20),
                  CustomTextField(
                    controller: _identifierCtrl,
                    label: 'Registered Email or Phone',
                    hint: 'owner@avrnursery.com or 9900000005',
                    prefixIcon: Icons.person_search_outlined,
                    enabled: !_tokenRequested,
                  ),
                  const SizedBox(height: 14),
                  if (!_tokenRequested)
                    PrimaryButton(
                      label: 'Send Reset Token',
                      icon: Icons.send_rounded,
                      isLoading: _isLoading,
                      fullWidth: true,
                      onPressed: _requestToken,
                    )
                  else ...[
                    if (_devTokenHint != null)
                      Container(
                        padding: const EdgeInsets.all(10),
                        margin: const EdgeInsets.only(bottom: 12),
                        decoration: BoxDecoration(
                          color: AVRColors.enterpriseGreenSurface,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: SelectableText(
                          'Development Reset Token: $_devTokenHint',
                          style: AVRTextStyles.bodySmall.copyWith(
                            color: AVRColors.deepEmerald,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    CustomTextField(
                      controller: _tokenCtrl,
                      label: 'Reset Token',
                      prefixIcon: Icons.key_rounded,
                    ),
                    const SizedBox(height: 12),
                    CustomTextField(
                      controller: _newPassCtrl,
                      label: 'New Password / PIN (min 6 chars)',
                      prefixIcon: Icons.lock_outline_rounded,
                      obscureText: _obscurePass,
                      suffixIcon: IconButton(
                        icon: Icon(_obscurePass ? Icons.visibility_outlined : Icons.visibility_off_outlined, size: 18),
                        onPressed: () => setState(() => _obscurePass = !_obscurePass),
                      ),
                    ),
                    const SizedBox(height: 16),
                    PrimaryButton(
                      label: 'Confirm Password Reset',
                      icon: Icons.check_rounded,
                      isLoading: _isLoading,
                      fullWidth: true,
                      onPressed: _resetPassword,
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
