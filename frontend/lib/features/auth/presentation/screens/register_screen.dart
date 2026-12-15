import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../../core/localization/app_strings.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/enterprise_components.dart';
import '../../../../core/widgets/language_selector_dialog.dart';
import '../../data/providers/auth_provider.dart';

class RegisterScreen extends ConsumerStatefulWidget {
  const RegisterScreen({super.key});

  @override
  ConsumerState<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends ConsumerState<RegisterScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _phoneController = TextEditingController();
  final _pinController = TextEditingController();
  final _confirmPinController = TextEditingController();
  final _emailController = TextEditingController();
  final _businessNameController = TextEditingController();

  bool _isOwnerSignup = false;
  bool _isLoading = false;
  bool _obscurePin = true;

  @override
  void dispose() {
    _nameController.dispose();
    _phoneController.dispose();
    _pinController.dispose();
    _confirmPinController.dispose();
    _emailController.dispose();
    _businessNameController.dispose();
    super.dispose();
  }

  Future<void> _handleRegister() async {
    final language = ref.read(appLanguageProvider);
    if (!_formKey.currentState!.validate()) return;

    if (_pinController.text.trim() != _confirmPinController.text.trim()) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(_isOwnerSignup ? 'Passwords do not match' : AppStrings.get('val_pins_mismatch', language)),
          backgroundColor: AVRColors.error,
        ),
      );
      return;
    }

    setState(() => _isLoading = true);

    try {
      if (_isOwnerSignup) {
        final nameParts = _nameController.text.trim().split(RegExp(r'\s+'));
        final first = nameParts.isNotEmpty && nameParts.first.isNotEmpty ? nameParts.first : 'Owner';
        final last = nameParts.length > 1 ? nameParts.sublist(1).join(' ') : 'Nursery';
        await ref.read(authStateProvider.notifier).registerOwner(
              email: _emailController.text.trim(),
              phone: _phoneController.text.trim(),
              password: _pinController.text.trim(),
              firstName: first,
              lastName: last,
              nurseryName: _businessNameController.text.trim(),
            );
      } else {
        await ref.read(authStateProvider.notifier).registerFarmer(
              phone: _phoneController.text.trim(),
              pin: _pinController.text.trim(),
              firstName: _nameController.text.trim().isNotEmpty ? _nameController.text.trim() : 'Farmer',
            );
      }

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('${AppStrings.get('app_name', language)} — ${AppStrings.get('saved_successfully', language)}'),
            backgroundColor: AVRColors.primaryGreen,
          ),
        );
        context.go(_isOwnerSignup ? '/dashboard' : '/storefront');
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(e.toString().replaceFirst('Exception: ', '')),
            backgroundColor: AVRColors.error,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final language = ref.watch(appLanguageProvider);
    final theme = Theme.of(context);
    final border = theme.dividerTheme.color ?? AVRColors.enterpriseBorder;

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      appBar: AppBar(
        title: Text(AppStrings.get('farmer_signup_title', language), style: AVRTextStyles.titleMedium),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_rounded),
          onPressed: () => context.go('/login'),
        ),
        actions: const [
          Padding(
            padding: EdgeInsets.only(right: 12),
            child: LanguageSelectorButton(),
          ),
        ],
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 500),
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: Container(
                padding: const EdgeInsets.all(24),
                decoration: BoxDecoration(
                  color: theme.cardTheme.color ?? AVRColors.whiteSurface,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: border),
                ),
                child: Form(
                  key: _formKey,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: AVRColors.enterpriseGreenSurface,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: AVRColors.accentSage.withValues(alpha: 0.45)),
                        ),
                        child: Row(
                          children: [
                            const Icon(Icons.eco_rounded, color: AVRColors.primaryGreen, size: 24),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    AppStrings.get('fast_signup_banner', language),
                                    style: AVRTextStyles.titleSmall.copyWith(color: AVRColors.deepEmerald),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    AppStrings.get('fast_signup_banner_sub', language),
                                    style: AVRTextStyles.bodySmall.copyWith(color: AVRColors.deepEmerald),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 18),

                      SegmentedButton<bool>(
                        segments: const [
                          ButtonSegment<bool>(
                            value: false,
                            icon: Icon(Icons.agriculture_outlined, size: 17),
                            label: Text('Farmer / Customer'),
                          ),
                          ButtonSegment<bool>(
                            value: true,
                            icon: Icon(Icons.storefront_outlined, size: 17),
                            label: Text('Nursery Owner'),
                          ),
                        ],
                        selected: {_isOwnerSignup},
                        onSelectionChanged: (s) {
                          setState(() {
                            _isOwnerSignup = s.first;
                            _pinController.clear();
                            _confirmPinController.clear();
                          });
                        },
                      ),
                      const SizedBox(height: 18),

                      if (_isOwnerSignup) ...[
                        CustomTextField(
                          controller: _businessNameController,
                          label: 'Nursery Business Name *',
                          hint: 'e.g. Sahyadri Polyhouse Nursery',
                          prefixIcon: Icons.business_outlined,
                          validator: (v) => _isOwnerSignup && (v?.trim().length ?? 0) < 2
                              ? 'Enter your nursery name'
                              : null,
                        ),
                        const SizedBox(height: 12),
                        CustomTextField(
                          controller: _emailController,
                          label: 'Business Email *',
                          hint: 'owner@yournursery.com',
                          prefixIcon: Icons.email_outlined,
                          keyboardType: TextInputType.emailAddress,
                          validator: (v) => _isOwnerSignup && (!(v?.contains('@') ?? false))
                              ? 'Enter a valid email'
                              : null,
                        ),
                        const SizedBox(height: 12),
                      ],

                      CustomTextField(
                        controller: _nameController,
                        label: _isOwnerSignup ? 'Owner Full Name *' : AppStrings.get('full_name_label', language),
                        hint: AppStrings.get('full_name_hint', language),
                        prefixIcon: Icons.person_outline,
                        validator: (v) => _isOwnerSignup && (v?.trim().isEmpty ?? true)
                            ? 'Full name is required'
                            : null,
                      ),
                      const SizedBox(height: 12),

                      CustomTextField(
                        controller: _phoneController,
                        label: '${AppStrings.get('mobile_number', language)} *',
                        hint: '9876543210',
                        prefixText: '+91 ',
                        prefixIcon: Icons.phone_android_rounded,
                        keyboardType: TextInputType.phone,
                        validator: (value) => (value?.trim().length ?? 0) < 10
                            ? AppStrings.get('val_phone_required', language)
                            : null,
                      ),
                      const SizedBox(height: 12),

                      CustomTextField(
                        controller: _pinController,
                        label: _isOwnerSignup ? 'Password (min 8 chars) *' : AppStrings.get('create_pin_label', language),
                        hint: _isOwnerSignup ? 'Strong password' : 'e.g. 556677',
                        prefixIcon: _isOwnerSignup ? Icons.lock_outline : Icons.pin_rounded,
                        keyboardType: _isOwnerSignup ? TextInputType.text : TextInputType.number,
                        maxLength: _isOwnerSignup ? 64 : 6,
                        obscureText: _obscurePin,
                        suffixIcon: IconButton(
                          icon: Icon(_obscurePin ? Icons.visibility_outlined : Icons.visibility_off_outlined, size: 18),
                          onPressed: () => setState(() => _obscurePin = !_obscurePin),
                        ),
                        validator: (value) {
                          final txt = value?.trim() ?? '';
                          if (_isOwnerSignup) {
                            return txt.length < 8 ? 'Password must be at least 8 characters' : null;
                          }
                          return txt.length != 6 ? AppStrings.get('val_pin_exact_6', language) : null;
                        },
                      ),
                      const SizedBox(height: 12),

                      CustomTextField(
                        controller: _confirmPinController,
                        label: _isOwnerSignup ? 'Confirm Password *' : AppStrings.get('confirm_pin_label', language),
                        hint: _isOwnerSignup ? 'Re-enter password' : AppStrings.get('confirm_pin_hint', language),
                        prefixIcon: Icons.lock_clock_outlined,
                        keyboardType: _isOwnerSignup ? TextInputType.text : TextInputType.number,
                        maxLength: _isOwnerSignup ? 64 : 6,
                        obscureText: _obscurePin,
                        validator: (value) {
                          final txt = value?.trim() ?? '';
                          if (_isOwnerSignup) {
                            return txt.length < 8 ? 'Confirm your password' : null;
                          }
                          return txt.length != 6 ? AppStrings.get('val_pin_exact_6', language) : null;
                        },
                      ),
                      const SizedBox(height: 20),

                      PrimaryButton(
                        label: AppStrings.get('btn_create_account', language),
                        icon: Icons.check_circle_outline_rounded,
                        isLoading: _isLoading,
                        fullWidth: true,
                        onPressed: _handleRegister,
                      ),
                      const SizedBox(height: 12),

                      TextButton(
                        onPressed: () => context.go('/login'),
                        child: Text(AppStrings.get('already_have_account_btn', language)),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
