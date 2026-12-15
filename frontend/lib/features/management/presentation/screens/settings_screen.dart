import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../../core/data/avr_repositories.dart';
import '../../../../core/localization/app_strings.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/enterprise_components.dart';
import '../../../../core/widgets/language_selector_dialog.dart';
import '../../../auth/data/providers/auth_provider.dart';

class SettingsScreen extends ConsumerStatefulWidget {
  const SettingsScreen({super.key});

  @override
  ConsumerState<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends ConsumerState<SettingsScreen> {
  final _formKey = GlobalKey<FormState>();
  final _companyCtrl = TextEditingController();
  final _nurseryCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController();
  final _emailCtrl = TextEditingController();
  final _addressCtrl = TextEditingController();
  final _descCtrl = TextEditingController();
  final _gstinCtrl = TextEditingController();
  final _gstRateCtrl = TextEditingController(text: '18');
  final _invoicePrefixCtrl = TextEditingController(text: 'INV');
  final _openCtrl = TextEditingController(text: '09:00');
  final _closeCtrl = TextEditingController(text: '18:00');

  bool _gstEnabled = true;
  bool _deliveryAvailable = true;
  bool _pickupAvailable = true;
  bool _isLoading = true;
  bool _isSaving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    Future.microtask(_loadSettings);
  }

  @override
  void dispose() {
    _companyCtrl.dispose();
    _nurseryCtrl.dispose();
    _phoneCtrl.dispose();
    _emailCtrl.dispose();
    _addressCtrl.dispose();
    _descCtrl.dispose();
    _gstinCtrl.dispose();
    _gstRateCtrl.dispose();
    _invoicePrefixCtrl.dispose();
    _openCtrl.dispose();
    _closeCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadSettings() async {
    final auth = ref.read(authStateProvider);
    if (auth.isCustomer) {
      if (mounted) setState(() => _isLoading = false);
      return;
    }

    setState(() {
      _isLoading = true;
      _error = null;
    });
    try {
      final data = await ref.read(managementRepositoryProvider).settings();
      final cfg = data['settings'] is Map
          ? Map<String, dynamic>.from(data['settings'])
          : <String, dynamic>{};
      if (!mounted) return;
      setState(() {
        _companyCtrl.text = (data['company_name'] ?? '').toString();
        _nurseryCtrl.text = (data['nursery_name'] ?? '').toString();
        _descCtrl.text = (data['description'] ?? '').toString();
        _phoneCtrl.text =
            (cfg['phone'] ?? data['primary_phone'] ?? '').toString();
        _emailCtrl.text = (cfg['email'] ?? '').toString();
        _addressCtrl.text = (cfg['address'] ?? '').toString();
        _gstinCtrl.text = (cfg['gstin'] ?? '').toString();
        _gstRateCtrl.text = (cfg['gstRate'] ?? 18).toString();
        _invoicePrefixCtrl.text = (cfg['invoicePrefix'] ?? 'INV').toString();
        _gstEnabled = cfg['gstEnabled'] != false;
        _openCtrl.text = (data['opening_time'] ?? '09:00').toString();
        _closeCtrl.text = (data['closing_time'] ?? '18:00').toString();
        _deliveryAvailable = data['delivery_available'] != false;
        _pickupAvailable = data['pickup_available'] != false;
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString().replaceFirst('Exception: ', '');
        _isLoading = false;
      });
    }
  }

  Future<void> _saveSettings() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _isSaving = true);
    try {
      await ref.read(managementRepositoryProvider).updateSettings({
        'companyName': _companyCtrl.text.trim(),
        if (_nurseryCtrl.text.trim().isNotEmpty)
          'nurseryName': _nurseryCtrl.text.trim(),
        'description': _descCtrl.text.trim(),
        'phone': _phoneCtrl.text.trim(),
        if (_emailCtrl.text.trim().isNotEmpty)
          'email': _emailCtrl.text.trim(),
        'address': _addressCtrl.text.trim(),
        'gstin': _gstinCtrl.text.trim(),
        'gstRate': double.tryParse(_gstRateCtrl.text.trim()) ?? 18,
        'gstEnabled': _gstEnabled,
        'invoicePrefix': _invoicePrefixCtrl.text.trim().isEmpty
            ? 'INV'
            : _invoicePrefixCtrl.text.trim(),
        'openingTime': _openCtrl.text.trim(),
        'closingTime': _closeCtrl.text.trim(),
        'deliveryAvailable': _deliveryAvailable,
        'pickupAvailable': _pickupAvailable,
      });
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Enterprise settings saved'),
            backgroundColor: AVRColors.primaryGreen,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Save failed: $e'), backgroundColor: AVRColors.danger),
        );
      }
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  Future<void> _showChangePasswordDialog() async {
    final formKey = GlobalKey<FormState>();
    final curCtrl = TextEditingController();
    final newCtrl = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Change Account Password'),
        content: Form(
          key: formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              CustomTextField(
                controller: curCtrl,
                label: 'Current Password *',
                obscureText: true,
                validator: (v) => (v?.isEmpty ?? true) ? 'Required' : null,
              ),
              const SizedBox(height: 12),
              CustomTextField(
                controller: newCtrl,
                label: 'New Password (min 6) *',
                obscureText: true,
                validator: (v) =>
                    (v?.trim().length ?? 0) < 6 ? 'Minimum 6 chars' : null,
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          PrimaryButton(
            label: 'Update Password',
            onPressed: () {
              if (formKey.currentState!.validate()) Navigator.pop(ctx, true);
            },
          ),
        ],
      ),
    );
    if (ok == true) {
      try {
        await ref
            .read(authStateProvider.notifier)
            .changePassword(curCtrl.text.trim(), newCtrl.text.trim());
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Password updated'),
              backgroundColor: AVRColors.primaryGreen,
            ),
          );
        }
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Failed: $e'), backgroundColor: AVRColors.danger),
          );
        }
      }
    }
    curCtrl.dispose();
    newCtrl.dispose();
  }

  Widget _buildCompanyCard(bool canEdit) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SectionHeader(
              title: 'Company & Nursery Profile',
              subtitle: 'Business details, timings, and fulfillment capabilities',
            ),
            const SizedBox(height: 16),
            CustomTextField(
              controller: _companyCtrl,
              enabled: canEdit,
              label: 'Company / Tenant Name *',
              validator: (v) => (v?.trim().length ?? 0) < 2 ? 'Required' : null,
            ),
            const SizedBox(height: 12),
            CustomTextField(
              controller: _nurseryCtrl,
              enabled: canEdit,
              label: 'Display Nursery Name',
            ),
            const SizedBox(height: 12),
            LayoutBuilder(
              builder: (context, c) {
                final wide = c.maxWidth > 500;
                if (!wide) {
                  return Column(
                    children: [
                      CustomTextField(
                        controller: _phoneCtrl,
                        enabled: canEdit,
                        label: 'Contact Phone',
                      ),
                      const SizedBox(height: 12),
                      CustomTextField(
                        controller: _emailCtrl,
                        enabled: canEdit,
                        label: 'Contact Email',
                      ),
                    ],
                  );
                }
                return Row(
                  children: [
                    Expanded(
                      child: CustomTextField(
                        controller: _phoneCtrl,
                        enabled: canEdit,
                        label: 'Contact Phone',
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: CustomTextField(
                        controller: _emailCtrl,
                        enabled: canEdit,
                        label: 'Contact Email',
                      ),
                    ),
                  ],
                );
              },
            ),
            const SizedBox(height: 12),
            CustomTextField(
              controller: _addressCtrl,
              enabled: canEdit,
              maxLines: 2,
              label: 'Registered Address',
            ),
            const SizedBox(height: 12),
            CustomTextField(
              controller: _descCtrl,
              enabled: canEdit,
              maxLines: 2,
              label: 'Nursery Description',
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: CustomTextField(
                    controller: _openCtrl,
                    enabled: canEdit,
                    label: 'Opening Time',
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: CustomTextField(
                    controller: _closeCtrl,
                    enabled: canEdit,
                    label: 'Closing Time',
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Home / Farm Delivery Available'),
              activeThumbColor: AVRColors.primaryGreen,
              value: _deliveryAvailable,
              onChanged: canEdit
                  ? (v) => setState(() => _deliveryAvailable = v)
                  : null,
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Nursery Pickup Available'),
              activeThumbColor: AVRColors.primaryGreen,
              value: _pickupAvailable,
              onChanged: canEdit
                  ? (v) => setState(() => _pickupAvailable = v)
                  : null,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTaxAndInvoiceCard(bool canEdit) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SectionHeader(
              title: 'Tax (GST) & Invoice Configuration',
              subtitle: 'Statutory GST settings applied to orders & PDFs',
            ),
            const SizedBox(height: 12),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Enable GST Calculation on Orders & Invoices'),
              activeThumbColor: AVRColors.primaryGreen,
              value: _gstEnabled,
              onChanged:
                  canEdit ? (v) => setState(() => _gstEnabled = v) : null,
            ),
            const SizedBox(height: 8),
            CustomTextField(
              controller: _gstinCtrl,
              enabled: canEdit,
              label: 'GSTIN Number',
              hint: 'e.g. 27AAACR5055K1Z5',
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: CustomTextField(
                    controller: _gstRateCtrl,
                    enabled: canEdit,
                    keyboardType: TextInputType.number,
                    label: 'Default GST %',
                    validator: (v) {
                      final n = double.tryParse(v ?? '');
                      return (n == null || n < 0 || n > 28) ? '0 - 28%' : null;
                    },
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: CustomTextField(
                    controller: _invoicePrefixCtrl,
                    enabled: canEdit,
                    label: 'Invoice Prefix',
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPreferencesCard(AppLanguage currentLang, ThemeMode themeMode) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SectionHeader(
              title: 'Appearance & Localization',
              subtitle: 'Theme display preference and regional language',
            ),
            const SizedBox(height: 14),
            Text(
              'Theme Mode',
              style: Theme.of(context).textTheme.titleSmall,
            ),
            const SizedBox(height: 8),
            SegmentedButton<ThemeMode>(
              segments: const [
                ButtonSegment(
                  value: ThemeMode.light,
                  label: Text('Light'),
                  icon: Icon(Icons.light_mode_outlined, size: 16),
                ),
                ButtonSegment(
                  value: ThemeMode.dark,
                  label: Text('Dark'),
                  icon: Icon(Icons.dark_mode_outlined, size: 16),
                ),
                ButtonSegment(
                  value: ThemeMode.system,
                  label: Text('System'),
                  icon: Icon(Icons.brightness_auto_outlined, size: 16),
                ),
              ],
              selected: {themeMode},
              onSelectionChanged: (sel) {
                ref.read(themeModeProvider.notifier).setThemeMode(sel.first);
              },
            ),
            const Divider(height: 28),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const CircleAvatar(
                backgroundColor: AVRColors.enterpriseGreenSurface,
                child: Icon(Icons.translate, color: AVRColors.primaryGreen),
              ),
              title: Text(ref.tr('language')),
              subtitle: Text('Active: ${currentLang.label}'),
              trailing: TextButton(
                onPressed: () => showAppLanguageSelector(context),
                child: const Text('Change'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildAccountLinksCard(AuthState auth) {
    final canManageBranch = auth.isOwner || auth.isManager;
    return Card(
      child: Column(
        children: [
          if (canManageBranch) ...[
            ListTile(
              leading: const Icon(
                Icons.badge_outlined,
                color: AVRColors.primaryGreen,
              ),
              title: const Text('User & Role Management'),
              subtitle: const Text('Employees, roles, permissions, attendance'),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => context.go('/employees'),
            ),
            const Divider(height: 1),
            ListTile(
              leading: const Icon(
                Icons.location_on_outlined,
                color: AVRColors.primaryGreen,
              ),
              title: const Text('Branch & Nursery Locations'),
              subtitle: const Text('Manage addresses and storefront visibility'),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => context.go('/owner/location'),
            ),
            const Divider(height: 1),
          ],
          ListTile(
            leading: const Icon(
              Icons.lock_reset_outlined,
              color: AVRColors.primaryGreen,
            ),
            title: const Text('Change Account Password'),
            subtitle: const Text('Update credentials securely'),
            trailing: const Icon(Icons.chevron_right),
            onTap: _showChangePasswordDialog,
          ),
          const Divider(height: 1),
          ListTile(
            leading: const Icon(Icons.logout, color: AVRColors.danger),
            title: Text(
              ref.tr('sign_out'),
              style: const TextStyle(
                color: AVRColors.danger,
                fontWeight: FontWeight.w700,
              ),
            ),
            onTap: () async {
              await ref.read(authStateProvider.notifier).logout();
              if (mounted) context.go('/login');
            },
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final currentLang = ref.watch(appLanguageProvider);
    final themeMode = ref.watch(themeModeProvider);
    final auth = ref.watch(authStateProvider);
    final canEdit = auth.isOwner || auth.isManager;
    final theme = Theme.of(context);

    Widget content;
    if (_isLoading) {
      content = const LoadingStateWidget(
        message: 'Loading enterprise configuration...',
      );
    } else if (_error != null) {
      content = ErrorStateWidget(
        message: _error!,
        onRetry: _loadSettings,
      );
    } else {
      content = SingleChildScrollView(
        child: EnterprisePageContainer(
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SectionHeader(
                  title: 'Company, Tax & App Settings',
                  subtitle: auth.isCustomer
                      ? 'Customize display theme, language, and account security'
                      : 'Configure organization identity, GST billing rules, and system preferences',
                  trailing: canEdit && !auth.isCustomer
                      ? PrimaryButton(
                          label: 'Save Settings',
                          icon: Icons.save_outlined,
                          isLoading: _isSaving,
                          onPressed: _saveSettings,
                        )
                      : null,
                ),
                const SizedBox(height: 16),
                LayoutBuilder(
                  builder: (context, constraints) {
                    final isDesktop = constraints.maxWidth >= 960;
                    if (auth.isCustomer) {
                      return Column(
                        children: [
                          _buildPreferencesCard(currentLang, themeMode),
                          const SizedBox(height: 14),
                          _buildAccountLinksCard(auth),
                        ],
                      );
                    }
                    if (!isDesktop) {
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          _buildCompanyCard(canEdit),
                          const SizedBox(height: 14),
                          _buildTaxAndInvoiceCard(canEdit),
                          const SizedBox(height: 14),
                          _buildPreferencesCard(currentLang, themeMode),
                          const SizedBox(height: 14),
                          _buildAccountLinksCard(auth),
                        ],
                      );
                    }
                    return Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          flex: 6,
                          child: Column(
                            children: [
                              _buildCompanyCard(canEdit),
                              const SizedBox(height: 16),
                              _buildTaxAndInvoiceCard(canEdit),
                            ],
                          ),
                        ),
                        const SizedBox(width: 16),
                        Expanded(
                          flex: 5,
                          child: Column(
                            children: [
                              _buildPreferencesCard(currentLang, themeMode),
                              const SizedBox(height: 16),
                              _buildAccountLinksCard(auth),
                            ],
                          ),
                        ),
                      ],
                    );
                  },
                ),
              ],
            ),
          ),
        ),
      );
    }

    if (auth.isCustomer) {
      return Scaffold(
        backgroundColor: theme.scaffoldBackgroundColor,
        appBar: AppBar(
          title: const Text('Settings & Preferences'),
          actions: const [LanguageSelectorButton()],
        ),
        body: content,
      );
    }

    return Container(
      color: theme.scaffoldBackgroundColor,
      child: content,
    );
  }
}
