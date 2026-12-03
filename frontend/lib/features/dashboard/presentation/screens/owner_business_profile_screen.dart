import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../../core/data/avr_repositories.dart';
import '../../../../core/localization/app_strings.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/language_selector_dialog.dart';

class OwnerBusinessProfileScreen extends ConsumerStatefulWidget {
  const OwnerBusinessProfileScreen({super.key});

  @override
  ConsumerState<OwnerBusinessProfileScreen> createState() => _OwnerBusinessProfileScreenState();
}

class _OwnerBusinessProfileScreenState extends ConsumerState<OwnerBusinessProfileScreen> {
  bool _isEditing = false;
  bool _isLoading = true;
  bool _isSaving = false;

  late TextEditingController _nameController;
  late TextEditingController _descController;
  late TextEditingController _contactController;
  late TextEditingController _hoursController;
  late TextEditingController _emailController;
  late TextEditingController _addressController;

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController();
    _descController = TextEditingController();
    _contactController = TextEditingController();
    _hoursController = TextEditingController();
    _emailController = TextEditingController();
    _addressController = TextEditingController();
    Future.microtask(_loadProfile);
  }

  @override
  void dispose() {
    _nameController.dispose();
    _descController.dispose();
    _contactController.dispose();
    _hoursController.dispose();
    _emailController.dispose();
    _addressController.dispose();
    super.dispose();
  }

  Future<void> _loadProfile() async {
    try {
      final data = await ref.read(managementRepositoryProvider).settings();
      final cfg = data['settings'] is Map ? Map<String, dynamic>.from(data['settings']) : <String, dynamic>{};
      final opening = (data['opening_time'] ?? '09:00').toString();
      final closing = (data['closing_time'] ?? '18:00').toString();
      if (!mounted) return;
      setState(() {
        _nameController.text = (data['nursery_name'] ?? data['company_name'] ?? '').toString();
        _descController.text = (data['description'] ?? '').toString();
        _contactController.text = (cfg['phone'] ?? data['primary_phone'] ?? '').toString();
        _hoursController.text = '$opening - $closing';
        _emailController.text = (cfg['email'] ?? '').toString();
        _addressController.text = (cfg['address'] ?? '').toString();
        _isLoading = false;
      });
    } catch (_) {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _saveProfile() async {
    setState(() => _isSaving = true);
    try {
      await ref.read(managementRepositoryProvider).updateSettings({
        'companyName': _nameController.text.trim(),
        'nurseryName': _nameController.text.trim(),
        'description': _descController.text.trim(),
        'phone': _contactController.text.trim(),
        'email': _emailController.text.trim(),
        'address': _addressController.text.trim(),
      });
      if (!mounted) return;
      setState(() => _isEditing = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(ref.tr('profile_saved_success')), backgroundColor: AVRColors.forestGreen),
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to save profile: $e'), backgroundColor: AVRColors.danger),
        );
      }
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  int _calculateCompleteness() {
    int score = 0;
    if (_nameController.text.trim().isNotEmpty) score += 20;
    if (_descController.text.trim().isNotEmpty) score += 20;
    if (_contactController.text.trim().isNotEmpty) score += 20;
    if (_hoursController.text.trim().isNotEmpty) score += 20;
    if (_addressController.text.trim().isNotEmpty) score += 20;
    return score;
  }

  @override
  Widget build(BuildContext context) {
    ref.watch(appLanguageProvider);
    final completeness = _calculateCompleteness();

    return Scaffold(
      backgroundColor: AVRColors.backgroundLight,
      appBar: AppBar(
        title: Text(ref.tr('business_profile_title'), style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 18)),
        backgroundColor: Colors.white,
        elevation: 0,
        actions: [
          const LanguageSelectorButton(),
          if (_isSaving)
            const Padding(
              padding: EdgeInsets.all(14),
              child: SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)),
            )
          else
            IconButton(
              icon: Icon(_isEditing ? Icons.check_circle : Icons.edit),
              color: AVRColors.forestGreen,
              tooltip: _isEditing ? 'Save Changes' : 'Edit Profile',
              onPressed: () {
                if (_isEditing) {
                  _saveProfile();
                } else {
                  setState(() => _isEditing = true);
                }
              },
            ),
          IconButton(
            icon: const Icon(Icons.settings_outlined),
            color: AVRColors.forestGreen,
            tooltip: 'Tax, Invoice & Nursery Settings',
            onPressed: () => context.push('/settings'),
          ),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator(color: AVRColors.forestGreen))
          : SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 680),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: Colors.grey.shade200),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text(ref.tr('profile_completeness'), style: const TextStyle(fontWeight: FontWeight.bold)),
                                Text('$completeness%', style: const TextStyle(color: AVRColors.forestGreen, fontWeight: FontWeight.bold)),
                              ],
                            ),
                            const SizedBox(height: 8),
                            LinearProgressIndicator(
                              value: completeness / 100,
                              backgroundColor: Colors.grey.shade200,
                              color: AVRColors.forestGreen,
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),
                      Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: Colors.grey.shade200),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(ref.tr('business_information'), style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                            const SizedBox(height: 16),
                            _buildTextField(ref.tr('nursery_name_label'), _nameController),
                            _buildTextField(ref.tr('nursery_desc_label'), _descController, maxLines: 3),
                            _buildTextField(ref.tr('contact_phone_label'), _contactController),
                            _buildTextField('Business Email', _emailController),
                            _buildTextField('Nursery Address', _addressController, maxLines: 2),
                            _buildTextField(ref.tr('operating_hours_label'), _hoursController),
                            const SizedBox(height: 12),
                            ElevatedButton.icon(
                              style: ElevatedButton.styleFrom(
                                backgroundColor: AVRColors.forestGreen,
                                foregroundColor: Colors.white,
                                minimumSize: const Size(double.infinity, 46),
                              ),
                              icon: const Icon(Icons.location_on),
                              label: Text(ref.tr('manage_location_action')),
                              onPressed: () => context.push('/owner/location'),
                            ),
                            const SizedBox(height: 10),
                            OutlinedButton.icon(
                              style: OutlinedButton.styleFrom(
                                minimumSize: const Size(double.infinity, 46),
                              ),
                              icon: const Icon(Icons.tune_outlined),
                              label: const Text('GST, Invoice & Enterprise Settings'),
                              onPressed: () => context.push('/settings'),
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

  Widget _buildTextField(String label, TextEditingController controller, {int maxLines = 1}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: TextField(
        controller: controller,
        enabled: _isEditing,
        maxLines: maxLines,
        onChanged: (_) => setState(() {}),
        decoration: InputDecoration(
          labelText: label,
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
          contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
        ),
      ),
    );
  }
}
