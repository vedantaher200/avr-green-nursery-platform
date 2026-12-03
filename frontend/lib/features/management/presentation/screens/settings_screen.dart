import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../../core/data/avr_repositories.dart';
import '../../../../core/localization/app_strings.dart';
import '../../../../core/theme/app_theme.dart';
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
    setState(() {
      _isLoading = true;
      _error = null;
    });
    try {
      final data = await ref.read(managementRepositoryProvider).settings();
      final cfg = data['settings'] is Map ? Map<String, dynamic>.from(data['settings']) : <String, dynamic>{};
      if (!mounted) return;
      setState(() {
        _companyCtrl.text = (data['company_name'] ?? '').toString();
        _nurseryCtrl.text = (data['nursery_name'] ?? '').toString();
        _descCtrl.text = (data['description'] ?? '').toString();
        _phoneCtrl.text = (cfg['phone'] ?? data['primary_phone'] ?? '').toString();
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
        if (_nurseryCtrl.text.trim().isNotEmpty) 'nurseryName': _nurseryCtrl.text.trim(),
        'description': _descCtrl.text.trim(),
        'phone': _phoneCtrl.text.trim(),
        if (_emailCtrl.text.trim().isNotEmpty) 'email': _emailCtrl.text.trim(),
        'address': _addressCtrl.text.trim(),
        'gstin': _gstinCtrl.text.trim(),
        'gstRate': double.tryParse(_gstRateCtrl.text.trim()) ?? 18,
        'gstEnabled': _gstEnabled,
        'invoicePrefix': _invoicePrefixCtrl.text.trim().isEmpty ? 'INV' : _invoicePrefixCtrl.text.trim(),
        'openingTime': _openCtrl.text.trim(),
        'closingTime': _closeCtrl.text.trim(),
        'deliveryAvailable': _deliveryAvailable,
        'pickupAvailable': _pickupAvailable,
      });
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Enterprise settings saved'), backgroundColor: AVRColors.forestGreen),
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
              TextFormField(
                controller: curCtrl,
                obscureText: true,
                decoration: const InputDecoration(labelText: 'Current Password *'),
                validator: (v) => (v?.isEmpty ?? true) ? 'Required' : null,
              ),
              const SizedBox(height: 10),
              TextFormField(
                controller: newCtrl,
                obscureText: true,
                decoration: const InputDecoration(labelText: 'New Password (min 6) *'),
                validator: (v) => (v?.trim().length ?? 0) < 6 ? 'Minimum 6 chars' : null,
              ),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          ElevatedButton(
            onPressed: () {
              if (formKey.currentState!.validate()) Navigator.pop(ctx, true);
            },
            child: const Text('Update Password'),
          ),
        ],
      ),
    );
    if (ok == true) {
      try {
        await ref.read(authStateProvider.notifier).changePassword(curCtrl.text.trim(), newCtrl.text.trim());
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Password updated'), backgroundColor: AVRColors.forestGreen),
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

  @override
  Widget build(BuildContext context) {
    ref.watch(appLanguageProvider);
    final auth = ref.watch(authStateProvider);
    final canEdit = auth.isOwner || auth.isManager;

    return Scaffold(
      backgroundColor: AVRColors.backgroundLight,
      appBar: AppBar(
        title: const Text('Company, Tax & App Settings', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18)),
        backgroundColor: Colors.white,
        elevation: 0,
        actions: const [LanguageSelectorButton()],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator(color: AVRColors.forestGreen))
          : _error != null
              ? Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(_error!),
                      const SizedBox(height: 8),
                      ElevatedButton(onPressed: _loadSettings, child: const Text('Retry')),
                    ],
                  ),
                )
              : Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 720),
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.all(16),
                      child: Form(
                        key: _formKey,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Card(
                              child: Padding(
                                padding: const EdgeInsets.all(16),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    const Text('Company & Nursery Profile', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                                    const SizedBox(height: 12),
                                    TextFormField(
                                      controller: _companyCtrl,
                                      enabled: canEdit,
                                      decoration: const InputDecoration(labelText: 'Company / Tenant Name *'),
                                      validator: (v) => (v?.trim().length ?? 0) < 2 ? 'Required' : null,
                                    ),
                                    const SizedBox(height: 10),
                                    TextFormField(
                                      controller: _nurseryCtrl,
                                      enabled: canEdit,
                                      decoration: const InputDecoration(labelText: 'Display Nursery Name'),
                                    ),
                                    const SizedBox(height: 10),
                                    TextFormField(
                                      controller: _phoneCtrl,
                                      enabled: canEdit,
                                      decoration: const InputDecoration(labelText: 'Contact Phone'),
                                    ),
                                    const SizedBox(height: 10),
                                    TextFormField(
                                      controller: _emailCtrl,
                                      enabled: canEdit,
                                      decoration: const InputDecoration(labelText: 'Contact Email'),
                                    ),
                                    const SizedBox(height: 10),
                                    TextFormField(
                                      controller: _addressCtrl,
                                      enabled: canEdit,
                                      maxLines: 2,
                                      decoration: const InputDecoration(labelText: 'Registered Address'),
                                    ),
                                    const SizedBox(height: 10),
                                    TextFormField(
                                      controller: _descCtrl,
                                      enabled: canEdit,
                                      maxLines: 2,
                                      decoration: const InputDecoration(labelText: 'Nursery Description'),
                                    ),
                                    const SizedBox(height: 10),
                                    Row(
                                      children: [
                                        Expanded(
                                          child: TextFormField(
                                            controller: _openCtrl,
                                            enabled: canEdit,
                                            decoration: const InputDecoration(labelText: 'Opening Time'),
                                          ),
                                        ),
                                        const SizedBox(width: 10),
                                        Expanded(
                                          child: TextFormField(
                                            controller: _closeCtrl,
                                            enabled: canEdit,
                                            decoration: const InputDecoration(labelText: 'Closing Time'),
                                          ),
                                        ),
                                      ],
                                    ),
                                    SwitchListTile(
                                      contentPadding: EdgeInsets.zero,
                                      title: const Text('Home / Farm Delivery Available'),
                                      value: _deliveryAvailable,
                                      onChanged: canEdit ? (v) => setState(() => _deliveryAvailable = v) : null,
                                    ),
                                    SwitchListTile(
                                      contentPadding: EdgeInsets.zero,
                                      title: const Text('Nursery Pickup Available'),
                                      value: _pickupAvailable,
                                      onChanged: canEdit ? (v) => setState(() => _pickupAvailable = v) : null,
                                    ),
                                  ],
                                ),
                              ),
                            ),
                            const SizedBox(height: 14),
                            Card(
                              child: Padding(
                                padding: const EdgeInsets.all(16),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    const Text('Tax (GST) & Invoice Configuration', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                                    const SizedBox(height: 8),
                                    SwitchListTile(
                                      contentPadding: EdgeInsets.zero,
                                      title: const Text('Enable GST Calculation on Orders & Invoices'),
                                      value: _gstEnabled,
                                      onChanged: canEdit ? (v) => setState(() => _gstEnabled = v) : null,
                                    ),
                                    TextFormField(
                                      controller: _gstinCtrl,
                                      enabled: canEdit,
                                      decoration: const InputDecoration(labelText: 'GSTIN Number', hintText: 'e.g. 27AAACR5055K1Z5'),
                                    ),
                                    const SizedBox(height: 10),
                                    Row(
                                      children: [
                                        Expanded(
                                          child: TextFormField(
                                            controller: _gstRateCtrl,
                                            enabled: canEdit,
                                            keyboardType: TextInputType.number,
                                            decoration: const InputDecoration(labelText: 'Default GST %'),
                                            validator: (v) {
                                              final n = double.tryParse(v ?? '');
                                              return (n == null || n < 0 || n > 28) ? '0 - 28%' : null;
                                            },
                                          ),
                                        ),
                                        const SizedBox(width: 10),
                                        Expanded(
                                          child: TextFormField(
                                            controller: _invoicePrefixCtrl,
                                            enabled: canEdit,
                                            decoration: const InputDecoration(labelText: 'Invoice Prefix'),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                            ),
                            const SizedBox(height: 14),
                            if (canEdit)
                              ElevatedButton.icon(
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: AVRColors.forestGreen,
                                  foregroundColor: Colors.white,
                                  minimumSize: const Size(double.infinity, 48),
                                ),
                                onPressed: _isSaving ? null : _saveSettings,
                                icon: _isSaving
                                    ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                                    : const Icon(Icons.save_outlined),
                                label: const Text('Save Enterprise Settings'),
                              ),
                            const SizedBox(height: 14),
                            Card(
                              child: Column(
                                children: [
                                  ListTile(
                                    leading: const Icon(Icons.badge_outlined, color: AVRColors.forestGreen),
                                    title: const Text('User & Role Management'),
                                    subtitle: const Text('Employees, roles, permissions, attendance'),
                                    trailing: const Icon(Icons.chevron_right),
                                    onTap: () => context.push('/employees'),
                                  ),
                                  const Divider(height: 1),
                                  ListTile(
                                    leading: const Icon(Icons.location_on_outlined, color: AVRColors.forestGreen),
                                    title: const Text('Branch & Nursery Locations'),
                                    subtitle: const Text('Manage addresses and publishing'),
                                    trailing: const Icon(Icons.chevron_right),
                                    onTap: () => context.push('/owner/location'),
                                  ),
                                  const Divider(height: 1),
                                  ListTile(
                                    leading: const Icon(Icons.lock_reset_outlined, color: AVRColors.forestGreen),
                                    title: const Text('Change Account Password'),
                                    trailing: const Icon(Icons.chevron_right),
                                    onTap: _showChangePasswordDialog,
                                  ),
                                  const Divider(height: 1),
                                  ListTile(
                                    leading: const Icon(Icons.logout, color: AVRColors.danger),
                                    title: Text(ref.tr('sign_out'), style: const TextStyle(color: AVRColors.danger, fontWeight: FontWeight.bold)),
                                    onTap: () async {
                                      await ref.read(authStateProvider.notifier).logout();
                                      if (context.mounted) context.go('/login');
                                    },
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 32),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
    );
  }
}
