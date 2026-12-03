import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/localization/app_strings.dart';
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
            content: Text('${AppStrings.get('app_name', language)} 🌱 ${AppStrings.get('saved_successfully', language)}'),
            backgroundColor: AVRColors.forestGreen,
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

    return Scaffold(
      backgroundColor: AVRColors.backgroundLight,
      appBar: AppBar(
        title: Text(AppStrings.get('farmer_signup_title', language), style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 17)),
        backgroundColor: Colors.white,
        foregroundColor: AVRColors.textPrimary,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () => context.go('/login'),
        ),
        actions: const [
          Padding(
            padding: EdgeInsets.only(right: 8),
            child: LanguageSelectorButton(),
          ),
        ],
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 480),
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(22),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: AVRColors.forestGreenSurface,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: AVRColors.sage.withValues(alpha: 0.5)),
                      ),
                      child: Row(
                        children: [
                          Icon(Icons.eco_rounded, color: AVRColors.forestGreen, size: 28),
                          SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  AppStrings.get('fast_signup_banner', language),
                                  style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14, color: AVRColors.forestGreenDark),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  AppStrings.get('fast_signup_banner_sub', language),
                                  style: const TextStyle(fontSize: 12, color: AVRColors.forestGreenDark),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),

                    SegmentedButton<bool>(
                      segments: const [
                        ButtonSegment<bool>(
                          value: false,
                          icon: Icon(Icons.agriculture_outlined, size: 18),
                          label: Text('Farmer / Customer'),
                        ),
                        ButtonSegment<bool>(
                          value: true,
                          icon: Icon(Icons.storefront_outlined, size: 18),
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
                      TextFormField(
                        controller: _businessNameController,
                        decoration: InputDecoration(
                          labelText: 'Nursery Business Name *',
                          hintText: 'e.g. Sahyadri Polyhouse Nursery',
                          prefixIcon: const Icon(Icons.business_outlined, color: AVRColors.forestGreen),
                          filled: true,
                          fillColor: Colors.white,
                          border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: Colors.grey.shade300)),
                          enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: Colors.grey.shade200)),
                        ),
                        validator: (v) => _isOwnerSignup && (v?.trim().length ?? 0) < 2 ? 'Enter your nursery name' : null,
                      ),
                      const SizedBox(height: 14),
                      TextFormField(
                        controller: _emailController,
                        keyboardType: TextInputType.emailAddress,
                        decoration: InputDecoration(
                          labelText: 'Business Email *',
                          hintText: 'owner@yournursery.com',
                          prefixIcon: const Icon(Icons.email_outlined, color: AVRColors.forestGreen),
                          filled: true,
                          fillColor: Colors.white,
                          border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: Colors.grey.shade300)),
                          enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: Colors.grey.shade200)),
                        ),
                        validator: (v) => _isOwnerSignup && (!(v?.contains('@') ?? false)) ? 'Enter a valid email' : null,
                      ),
                      const SizedBox(height: 14),
                    ],

                    // Farmer Name
                    TextFormField(
                      controller: _nameController,
                      decoration: InputDecoration(
                        labelText: _isOwnerSignup ? 'Owner Full Name *' : AppStrings.get('full_name_label', language),
                        hintText: AppStrings.get('full_name_hint', language),
                        prefixIcon: const Icon(Icons.person_outline, color: AVRColors.forestGreen),
                        filled: true,
                        fillColor: Colors.white,
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: Colors.grey.shade300)),
                        enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: Colors.grey.shade200)),
                      ),
                      validator: (v) => _isOwnerSignup && (v?.trim().isEmpty ?? true) ? 'Full name is required' : null,
                    ),
                    const SizedBox(height: 14),

                    // Mobile Number
                    TextFormField(
                      controller: _phoneController,
                      keyboardType: TextInputType.phone,
                      decoration: InputDecoration(
                        labelText: '${AppStrings.get('mobile_number', language)} *',
                        hintText: '9876543210',
                        prefixText: '+91 ',
                        prefixIcon: const Icon(Icons.phone_android, color: AVRColors.forestGreen),
                        filled: true,
                        fillColor: Colors.white,
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: Colors.grey.shade300)),
                        enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: Colors.grey.shade200)),
                      ),
                      validator: (value) => (value?.trim().length ?? 0) < 10 ? AppStrings.get('val_phone_required', language) : null,
                    ),
                    const SizedBox(height: 14),

                    // 6-digit PIN or Owner Password
                    TextFormField(
                      controller: _pinController,
                      keyboardType: _isOwnerSignup ? TextInputType.text : TextInputType.number,
                      maxLength: _isOwnerSignup ? 64 : 6,
                      obscureText: _obscurePin,
                      decoration: InputDecoration(
                        labelText: _isOwnerSignup ? 'Password (min 8 chars) *' : AppStrings.get('create_pin_label', language),
                        hintText: _isOwnerSignup ? 'Strong password' : 'e.g. 556677',
                        counterText: '',
                        prefixIcon: Icon(_isOwnerSignup ? Icons.lock_outline : Icons.pin_rounded, color: AVRColors.forestGreen),
                        suffixIcon: IconButton(
                          icon: Icon(_obscurePin ? Icons.visibility_outlined : Icons.visibility_off_outlined),
                          onPressed: () => setState(() => _obscurePin = !_obscurePin),
                        ),
                        filled: true,
                        fillColor: Colors.white,
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: Colors.grey.shade300)),
                        enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: Colors.grey.shade200)),
                      ),
                      validator: (value) {
                        final txt = value?.trim() ?? '';
                        if (_isOwnerSignup) {
                          return txt.length < 8 ? 'Password must be at least 8 characters' : null;
                        }
                        return txt.length != 6 ? AppStrings.get('val_pin_exact_6', language) : null;
                      },
                    ),
                    const SizedBox(height: 14),

                    // Confirm PIN / Password
                    TextFormField(
                      controller: _confirmPinController,
                      keyboardType: _isOwnerSignup ? TextInputType.text : TextInputType.number,
                      maxLength: _isOwnerSignup ? 64 : 6,
                      obscureText: _obscurePin,
                      decoration: InputDecoration(
                        labelText: _isOwnerSignup ? 'Confirm Password *' : AppStrings.get('confirm_pin_label', language),
                        hintText: _isOwnerSignup ? 'Re-enter password' : AppStrings.get('confirm_pin_hint', language),
                        counterText: '',
                        prefixIcon: const Icon(Icons.lock_clock_outlined, color: AVRColors.forestGreen),
                        filled: true,
                        fillColor: Colors.white,
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: Colors.grey.shade300)),
                        enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: Colors.grey.shade200)),
                      ),
                      validator: (value) {
                        final txt = value?.trim() ?? '';
                        if (_isOwnerSignup) {
                          return txt.length < 8 ? 'Confirm your password' : null;
                        }
                        return txt.length != 6 ? AppStrings.get('val_pin_exact_6', language) : null;
                      },
                    ),
                    const SizedBox(height: 24),

                    // Submit Button
                    SizedBox(
                      height: 50,
                      child: ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AVRColors.forestGreen,
                          foregroundColor: Colors.white,
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                          elevation: 0,
                        ),
                        onPressed: _isLoading ? null : _handleRegister,
                        child: _isLoading
                            ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
                            : Text(AppStrings.get('btn_create_account', language), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                      ),
                    ),
                    const SizedBox(height: 14),

                    TextButton(
                      onPressed: () => context.go('/login'),
                      child: Text(AppStrings.get('already_have_account_btn', language), style: const TextStyle(color: AVRColors.forestGreen, fontWeight: FontWeight.bold)),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
