import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../../core/localization/app_strings.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/enterprise_components.dart';
import '../../../../core/widgets/language_selector_dialog.dart';
import '../../data/providers/auth_provider.dart';

// ─────────────────────────────────────────────────────────────────────────────
// Login Screen — Enterprise Split Authentication & Role Entry
// ─────────────────────────────────────────────────────────────────────────────

class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  // 0 = Farmer / Customer, 1 = Nursery / Staff
  int _selectedRoleIndex = 0;

  final _formKeyFarmer = GlobalKey<FormState>();
  final _formKeyOwner = GlobalKey<FormState>();

  final _farmerPhoneCtrl = TextEditingController(text: '9900000005');
  final _farmerPinCtrl = TextEditingController(text: '123456');

  final _ownerEmailCtrl = TextEditingController(text: 'owner@avrnursery.com');
  final _ownerPasswordCtrl = TextEditingController(text: 'Admin@123456');

  bool _isLoading = false;
  bool _obscurePin = true;
  bool _obscurePassword = true;

  @override
  void dispose() {
    _farmerPhoneCtrl.dispose();
    _farmerPinCtrl.dispose();
    _ownerEmailCtrl.dispose();
    _ownerPasswordCtrl.dispose();
    super.dispose();
  }

  Future<void> _loginFarmer() async {
    final formState = _formKeyFarmer.currentState;
    if (formState != null && !formState.validate()) return;
    setState(() => _isLoading = true);
    try {
      await ref.read(authStateProvider.notifier).loginWithPhoneAndPin(
            _farmerPhoneCtrl.text.trim(),
            _farmerPinCtrl.text.trim(),
          );
      if (mounted) context.go('/storefront');
    } catch (error) {
      if (mounted) {
        final lang = ref.read(appLanguageProvider);
        String msg = AppStrings.get('network_issue_msg', lang);
        final errStr = error.toString();
        if (errStr.contains('401') || errStr.contains('404') || errStr.contains('Invalid')) {
          msg = AppStrings.get('val_phone_required', lang);
        }
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(msg), backgroundColor: AVRColors.error),
        );
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _loginOwner() async {
    final formState = _formKeyOwner.currentState;
    if (formState != null && !formState.validate()) return;
    setState(() => _isLoading = true);
    try {
      await ref.read(authStateProvider.notifier).loginWithPassword(
            _ownerEmailCtrl.text.trim(),
            _ownerPasswordCtrl.text,
          );
      if (mounted) {
        final authState = ref.read(authStateProvider);
        if (authState.isCustomer) {
          context.go('/storefront');
        } else if (authState.isDeliveryAgent) {
          context.go('/deliveries');
        } else if (authState.isSuperAdmin) {
          context.go('/superadmin');
        } else {
          context.go('/dashboard');
        }
      }
    } catch (error) {
      if (mounted) {
        final lang = ref.read(appLanguageProvider);
        String msg = AppStrings.get('network_issue_msg', lang);
        final errStr = error.toString();
        if (errStr.contains('401') || errStr.contains('404') || errStr.contains('Invalid')) {
          msg = AppStrings.get('val_password_required', lang);
        }
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(msg), backgroundColor: AVRColors.error),
        );
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  void _quickFillAndLogin(String type) {
    if (type == 'farmer') {
      setState(() => _selectedRoleIndex = 0);
      _farmerPhoneCtrl.text = '9900000005';
      _farmerPinCtrl.text = '123456';
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _loginFarmer();
      });
    } else if (type == 'owner') {
      setState(() => _selectedRoleIndex = 1);
      _ownerEmailCtrl.text = 'owner@avrnursery.com';
      _ownerPasswordCtrl.text = 'Admin@123456';
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _loginOwner();
      });
    } else if (type == 'driver') {
      setState(() => _selectedRoleIndex = 1);
      _ownerEmailCtrl.text = 'driver@avrlogistics.com';
      _ownerPasswordCtrl.text = '123456';
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _loginOwner();
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final language = ref.watch(appLanguageProvider);
    final isWide = MediaQuery.of(context).size.width >= 960;
    final theme = Theme.of(context);
    final border = theme.dividerTheme.color ?? AVRColors.enterpriseBorder;

    final formColumn = Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 460),
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  if (!isWide)
                    Flexible(
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            width: 36,
                            height: 36,
                            decoration: BoxDecoration(
                              color: AVRColors.deepEmerald,
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: const Icon(Icons.eco_rounded, color: Colors.white, size: 20),
                          ),
                          const SizedBox(width: 10),
                          Flexible(
                            child: Text(
                              'AVR GREEN',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AVRTextStyles.titleMedium.copyWith(
                                color: AVRColors.deepEmerald,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                        ],
                      ),
                    )
                  else
                    const SizedBox.shrink(),
                  const LanguageSelectorButton(),
                ],
              ),
              const SizedBox(height: 18),

              Text(
                AppStrings.get('role_who_logging', language),
                style: AVRTextStyles.headlineSmall.copyWith(fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 4),
              Text(
                AppStrings.get('role_select_account_desc', language),
                style: AVRTextStyles.bodySmall.copyWith(color: AVRColors.enterpriseTextSecondary),
              ),
              const SizedBox(height: 16),

              Row(
                children: [
                  Expanded(
                    child: _buildRoleCard(
                      index: 0,
                      icon: Icons.agriculture_rounded,
                      title: AppStrings.get('role_farmer_title', language),
                      subtitle: AppStrings.get('role_farmer_sub', language),
                      badge: AppStrings.get('role_badge_pin', language),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _buildRoleCard(
                      index: 1,
                      icon: Icons.business_center_rounded,
                      title: AppStrings.get('role_owner_title', language),
                      subtitle: AppStrings.get('role_owner_sub', language),
                      badge: AppStrings.get('role_badge_pwd', language),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),

              Container(
                padding: const EdgeInsets.all(22),
                decoration: BoxDecoration(
                  color: theme.cardTheme.color ?? AVRColors.whiteSurface,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: border),
                ),
                child: _selectedRoleIndex == 0 ? _buildFarmerForm(language) : _buildOwnerForm(language),
              ),

              const SizedBox(height: 16),

              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: theme.cardTheme.color ?? AVRColors.whiteSurface,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: border),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Icon(Icons.bolt_rounded, size: 16, color: AVRColors.primaryGreen),
                        const SizedBox(width: 6),
                        Text(
                          'Quick Demo Access',
                          style: AVRTextStyles.labelSmall.copyWith(color: AVRColors.deepEmerald),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        OutlinedButton(
                          onPressed: () => _quickFillAndLogin('farmer'),
                          child: const Text('Farmer Demo', style: TextStyle(fontSize: 12)),
                        ),
                        OutlinedButton(
                          onPressed: () => _quickFillAndLogin('owner'),
                          child: const Text('Nursery Owner', style: TextStyle(fontSize: 12)),
                        ),
                        OutlinedButton(
                          onPressed: () => _quickFillAndLogin('driver'),
                          child: const Text('Delivery Agent', style: TextStyle(fontSize: 12)),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      body: SafeArea(
        child: isWide
            ? Row(
                children: [
                  Expanded(
                    flex: 5,
                    child: Container(
                      color: AVRColors.deepEmerald,
                      padding: const EdgeInsets.all(48),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Row(
                            children: [
                              Container(
                                width: 44,
                                height: 44,
                                decoration: BoxDecoration(
                                  color: AVRColors.primaryGreen,
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: const Icon(Icons.eco_rounded, color: Colors.white, size: 24),
                              ),
                              const SizedBox(width: 12),
                              Text(
                                'AVR GREEN',
                                style: AVRTextStyles.titleLarge.copyWith(
                                  color: Colors.white,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: 0.8,
                                ),
                              ),
                            ],
                          ),
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Enterprise Nursery Operations & Agribusiness Suite',
                                style: AVRTextStyles.displayMedium.copyWith(
                                  color: Colors.white,
                                  height: 1.15,
                                ),
                              ),
                              const SizedBox(height: 16),
                              Text(
                                AppStrings.get('platform_subtitle', language),
                                style: AVRTextStyles.bodyLarge.copyWith(color: AVRColors.accentSage),
                              ),
                              const SizedBox(height: 28),
                              _buildFeatureBullet('Multi-branch inventory, propagation & batch pre-bookings'),
                              _buildFeatureBullet('Atomic stock reservation, GST billing & automated PDF invoices'),
                              _buildFeatureBullet('Role-based operations across Owners, Staff, Drivers & Farmers'),
                            ],
                          ),
                          Text(
                            'AVR GREEN Platform • Production SaaS Architecture',
                            style: AVRTextStyles.bodySmall.copyWith(color: AVRColors.accentSage.withValues(alpha: 0.75)),
                          ),
                        ],
                      ),
                    ),
                  ),
                  Expanded(flex: 6, child: formColumn),
                ],
              )
            : formColumn,
      ),
    );
  }

  Widget _buildFeatureBullet(String text) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        children: [
          Container(
            width: 22,
            height: 22,
            decoration: BoxDecoration(
              color: AVRColors.primaryGreen,
              borderRadius: BorderRadius.circular(6),
            ),
            child: const Icon(Icons.check_rounded, color: Colors.white, size: 14),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              text,
              style: AVRTextStyles.bodyMedium.copyWith(color: Colors.white.withValues(alpha: 0.9)),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildRoleCard({
    required int index,
    required IconData icon,
    required String title,
    required String subtitle,
    required String badge,
  }) {
    final isSelected = _selectedRoleIndex == index;
    final theme = Theme.of(context);
    final border = theme.dividerTheme.color ?? AVRColors.enterpriseBorder;

    return InkWell(
      onTap: () => setState(() => _selectedRoleIndex = index),
      borderRadius: BorderRadius.circular(14),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: isSelected
              ? AVRColors.enterpriseGreenSurface
              : (theme.cardTheme.color ?? AVRColors.whiteSurface),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: isSelected ? AVRColors.primaryGreen : border,
            width: isSelected ? 1.8 : 1,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Container(
                  padding: const EdgeInsets.all(7),
                  decoration: BoxDecoration(
                    color: isSelected ? AVRColors.primaryGreen : AVRColors.warmIvory,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Icon(
                    icon,
                    size: 18,
                    color: isSelected ? Colors.white : AVRColors.enterpriseTextSecondary,
                  ),
                ),
                if (isSelected)
                  const Icon(Icons.check_circle_rounded, color: AVRColors.primaryGreen, size: 18),
              ],
            ),
            const SizedBox(height: 10),
            Text(
              title,
              style: AVRTextStyles.titleSmall.copyWith(
                color: isSelected ? AVRColors.deepEmerald : theme.colorScheme.onSurface,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              subtitle,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: AVRTextStyles.bodySmall.copyWith(
                color: AVRColors.enterpriseTextSecondary,
                fontSize: 11,
              ),
            ),
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
              decoration: BoxDecoration(
                color: AVRColors.whiteSurface,
                borderRadius: BorderRadius.circular(6),
                border: Border.all(color: border),
              ),
              child: Text(
                badge,
                style: AVRTextStyles.labelSmall.copyWith(
                  color: AVRColors.primaryGreen,
                  fontSize: 10,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildFarmerForm(AppLanguage language) {
    return Form(
      key: _formKeyFarmer,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            AppStrings.get('farmer_sign_in_title', language),
            style: AVRTextStyles.titleMedium,
          ),
          const SizedBox(height: 2),
          Text(
            AppStrings.get('farmer_sign_in_sub', language),
            style: AVRTextStyles.bodySmall.copyWith(color: AVRColors.enterpriseTextSecondary),
          ),
          const SizedBox(height: 16),
          TextFormField(
            key: const Key('farmer_phone_field'),
            controller: _farmerPhoneCtrl,
            keyboardType: TextInputType.phone,
            decoration: InputDecoration(
              labelText: AppStrings.get('mobile_number', language),
              hintText: '9900000005',
              prefixText: '+91 ',
              prefixIcon: const Icon(Icons.phone_android_rounded, size: 19, color: AVRColors.primaryGreen),
            ),
            validator: (v) =>
                (v == null || v.trim().length < 10) ? AppStrings.get('val_phone_required', language) : null,
          ),
          const SizedBox(height: 12),
          TextFormField(
            key: const Key('farmer_pin_field'),
            controller: _farmerPinCtrl,
            keyboardType: TextInputType.number,
            maxLength: 6,
            obscureText: _obscurePin,
            decoration: InputDecoration(
              labelText: AppStrings.get('security_pin', language),
              hintText: '123456',
              counterText: '',
              prefixIcon: const Icon(Icons.pin_rounded, size: 19, color: AVRColors.primaryGreen),
              suffixIcon: IconButton(
                icon: Icon(_obscurePin ? Icons.visibility_outlined : Icons.visibility_off_outlined, size: 18),
                onPressed: () => setState(() => _obscurePin = !_obscurePin),
              ),
            ),
            validator: (v) =>
                (v == null || v.trim().length < 4) ? AppStrings.get('val_pin_exact_6', language) : null,
          ),
          const SizedBox(height: 8),
          SizedBox(
            width: double.infinity,
            child: Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 4,
              runSpacing: 2,
              children: [
                TextButton(
                  onPressed: () => context.go('/register'),
                  child: Text(AppStrings.get('create_farmer_account', language), style: const TextStyle(fontSize: 12.5)),
                ),
                TextButton(
                  onPressed: () => context.go('/forgot-password'),
                  child: Text(AppStrings.get('forgot_pin', language), style: const TextStyle(fontSize: 12.5)),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          PrimaryButton(
            label: AppStrings.get('sign_in_button', language),
            icon: Icons.login_rounded,
            isLoading: _isLoading,
            fullWidth: true,
            onPressed: _loginFarmer,
          ),
        ],
      ),
    );
  }

  Widget _buildOwnerForm(AppLanguage language) {
    return Form(
      key: _formKeyOwner,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            AppStrings.get('nursery_sign_in_title', language),
            style: AVRTextStyles.titleMedium,
          ),
          const SizedBox(height: 2),
          Text(
            AppStrings.get('nursery_sign_in_sub', language),
            style: AVRTextStyles.bodySmall.copyWith(color: AVRColors.enterpriseTextSecondary),
          ),
          const SizedBox(height: 16),
          TextFormField(
            key: const Key('owner_email_field'),
            controller: _ownerEmailCtrl,
            keyboardType: TextInputType.emailAddress,
            decoration: InputDecoration(
              labelText: AppStrings.get('email_address', language),
              hintText: 'owner@avrnursery.com',
              prefixIcon: const Icon(Icons.alternate_email_rounded, size: 19, color: AVRColors.primaryGreen),
            ),
            validator: (v) => (v == null || v.trim().isEmpty) ? AppStrings.get('val_email_required', language) : null,
          ),
          const SizedBox(height: 12),
          TextFormField(
            key: const Key('owner_password_field'),
            controller: _ownerPasswordCtrl,
            obscureText: _obscurePassword,
            decoration: InputDecoration(
              labelText: AppStrings.get('password', language),
              hintText: 'Admin@123456',
              prefixIcon: const Icon(Icons.lock_outline_rounded, size: 19, color: AVRColors.primaryGreen),
              suffixIcon: IconButton(
                icon: Icon(_obscurePassword ? Icons.visibility_outlined : Icons.visibility_off_outlined, size: 18),
                onPressed: () => setState(() => _obscurePassword = !_obscurePassword),
              ),
            ),
            validator: (v) => (v == null || v.trim().isEmpty) ? AppStrings.get('val_password_required', language) : null,
          ),
          const SizedBox(height: 8),
          SizedBox(
            width: double.infinity,
            child: Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 4,
              runSpacing: 2,
              children: [
                TextButton(
                  onPressed: () => context.go('/register'),
                  child: const Text('Register Nursery', style: TextStyle(fontSize: 12.5)),
                ),
                TextButton(
                  onPressed: () => context.go('/forgot-password'),
                  child: Text(AppStrings.get('forgot_password', language), style: const TextStyle(fontSize: 12.5)),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          PrimaryButton(
            label: AppStrings.get('sign_in_button', language),
            icon: Icons.verified_user_outlined,
            isLoading: _isLoading,
            fullWidth: true,
            onPressed: _loginOwner,
          ),
        ],
      ),
    );
  }
}
