import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../../core/data/avr_repositories.dart';
import '../../../../core/localization/app_strings.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/enterprise_components.dart';

class OwnerBusinessProfileScreen extends ConsumerStatefulWidget {
  const OwnerBusinessProfileScreen({super.key});

  @override
  ConsumerState<OwnerBusinessProfileScreen> createState() =>
      _OwnerBusinessProfileScreenState();
}

class _OwnerBusinessProfileScreenState
    extends ConsumerState<OwnerBusinessProfileScreen> {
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
      final cfg = data['settings'] is Map
          ? Map<String, dynamic>.from(data['settings'])
          : <String, dynamic>{};
      final opening = (data['opening_time'] ?? '09:00').toString();
      final closing = (data['closing_time'] ?? '18:00').toString();
      if (!mounted) return;
      setState(() {
        _nameController.text =
            (data['nursery_name'] ?? data['company_name'] ?? '').toString();
        _descController.text = (data['description'] ?? '').toString();
        _contactController.text =
            (cfg['phone'] ?? data['primary_phone'] ?? '').toString();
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
        SnackBar(
          content: Text(ref.tr('profile_saved_success')),
          backgroundColor: AVRColors.primaryGreen,
        ),
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Failed to save profile: $e'),
            backgroundColor: AVRColors.danger,
          ),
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
    final theme = Theme.of(context);

    if (_isLoading) {
      return const LoadingStateWidget(
        message: 'Loading business profile...',
      );
    }

    return Container(
      color: theme.scaffoldBackgroundColor,
      child: SingleChildScrollView(
        child: EnterprisePageContainer(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SectionHeader(
                title: ref.tr('business_profile_title'),
                subtitle:
                    'Public nursery identity, storefront description, and contact channels',
                trailing: Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    OutlinedButton.icon(
                      onPressed: () => context.go('/settings'),
                      icon: const Icon(Icons.tune_outlined, size: 18),
                      label: const Text('GST & Tax Settings'),
                    ),
                    PrimaryButton(
                      label: _isEditing ? 'Save Changes' : 'Edit Profile',
                      icon: _isEditing ? Icons.check : Icons.edit_outlined,
                      isLoading: _isSaving,
                      onPressed: () {
                        if (_isEditing) {
                          _saveProfile();
                        } else {
                          setState(() => _isEditing = true);
                        }
                      },
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              LayoutBuilder(
                builder: (context, constraints) {
                  final wide = constraints.maxWidth >= 900;
                  final profileCard = Card(
                    child: Padding(
                      padding: const EdgeInsets.all(20),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            ref.tr('business_information'),
                            style: theme.textTheme.titleMedium,
                          ),
                          const SizedBox(height: 16),
                          CustomTextField(
                            controller: _nameController,
                            enabled: _isEditing,
                            label: ref.tr('nursery_name_label'),
                            onChanged: (_) => setState(() {}),
                          ),
                          const SizedBox(height: 12),
                          CustomTextField(
                            controller: _descController,
                            enabled: _isEditing,
                            maxLines: 3,
                            label: ref.tr('nursery_desc_label'),
                            onChanged: (_) => setState(() {}),
                          ),
                          const SizedBox(height: 12),
                          Row(
                            children: [
                              Expanded(
                                child: CustomTextField(
                                  controller: _contactController,
                                  enabled: _isEditing,
                                  label: ref.tr('contact_phone_label'),
                                  onChanged: (_) => setState(() {}),
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: CustomTextField(
                                  controller: _emailController,
                                  enabled: _isEditing,
                                  label: 'Business Email',
                                  onChanged: (_) => setState(() {}),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          CustomTextField(
                            controller: _addressController,
                            enabled: _isEditing,
                            maxLines: 2,
                            label: 'Nursery Address',
                            onChanged: (_) => setState(() {}),
                          ),
                          const SizedBox(height: 12),
                          CustomTextField(
                            controller: _hoursController,
                            enabled: _isEditing,
                            label: ref.tr('operating_hours_label'),
                            onChanged: (_) => setState(() {}),
                          ),
                        ],
                      ),
                    ),
                  );

                  final sideColumn = Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Card(
                        child: Padding(
                          padding: const EdgeInsets.all(20),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  Text(
                                    ref.tr('profile_completeness'),
                                    style: theme.textTheme.titleSmall,
                                  ),
                                  StatusBadge(
                                    label: '$completeness%',
                                    color: completeness >= 80
                                        ? AVRColors.success
                                        : AVRColors.warning,
                                  ),
                                ],
                              ),
                              const SizedBox(height: 12),
                              ClipRRect(
                                borderRadius: BorderRadius.circular(8),
                                child: LinearProgressIndicator(
                                  minHeight: 8,
                                  value: completeness / 100,
                                  backgroundColor:
                                      AVRColors.enterpriseBorder,
                                  color: AVRColors.primaryGreen,
                                ),
                              ),
                              const SizedBox(height: 10),
                              Text(
                                'Complete all fields so farmer buyers can verify nursery details.',
                                style: theme.textTheme.bodySmall,
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 16),
                      Card(
                        child: Padding(
                          padding: const EdgeInsets.all(20),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Text(
                                'Quick Actions',
                                style: theme.textTheme.titleSmall,
                              ),
                              const SizedBox(height: 12),
                              PrimaryButton(
                                label: ref.tr('manage_location_action'),
                                icon: Icons.location_on_outlined,
                                onPressed: () =>
                                    context.go('/owner/location'),
                              ),
                              const SizedBox(height: 10),
                              OutlinedButton.icon(
                                onPressed: () => context.go('/settings'),
                                icon: const Icon(Icons.receipt_long_outlined),
                                label: const Text(
                                  'GST, Invoice & Enterprise Settings',
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  );

                  if (!wide) {
                    return Column(
                      children: [
                        sideColumn,
                        const SizedBox(height: 16),
                        profileCard,
                      ],
                    );
                  }

                  return Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(flex: 6, child: profileCard),
                      const SizedBox(width: 16),
                      Expanded(flex: 4, child: sideColumn),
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
}
