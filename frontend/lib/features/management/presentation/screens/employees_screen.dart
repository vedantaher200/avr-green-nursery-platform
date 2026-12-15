import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/data/avr_repositories.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/enterprise_components.dart';

class EmployeesScreen extends ConsumerStatefulWidget {
  const EmployeesScreen({super.key});

  @override
  ConsumerState<EmployeesScreen> createState() => _EmployeesScreenState();
}

class _EmployeesScreenState extends ConsumerState<EmployeesScreen> {
  bool _isLoading = true;
  String? _error;
  String _attendanceDate = DateTime.now().toIso8601String().split('T').first;
  List<Map<String, dynamic>> _staff = [];
  List<Map<String, dynamic>> _roles = [];
  List<Map<String, dynamic>> _attendance = [];
  List<Map<String, dynamic>> _auditLogs = [];

  @override
  void initState() {
    super.initState();
    Future.microtask(_loadAll);
  }

  Future<void> _loadAll() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });
    try {
      final repo = ref.read(managementRepositoryProvider);
      final results = await Future.wait([
        repo.staff(),
        repo.roles(),
        repo.attendance(date: _attendanceDate),
        repo.auditLogs(),
      ]);
      if (!mounted) return;
      setState(() {
        _staff = results[0];
        _roles = results[1];
        _attendance = results[2];
        _auditLogs = results[3];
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

  void _showEmployeeProfile(Map<String, dynamic> emp) {
    final name = '${emp['first_name'] ?? ''} ${emp['last_name'] ?? ''}'.trim();
    final role = (emp['role'] ?? emp['role_name'] ?? 'staff').toString();
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Row(
          children: [
            CircleAvatar(
              backgroundColor: AVRColors.enterpriseGreenSurface,
              child: Text(name.isNotEmpty ? name[0].toUpperCase() : 'E',
                  style: const TextStyle(color: AVRColors.deepEmerald, fontWeight: FontWeight.w700)),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(name, style: AVRTextStyles.titleMedium),
                  Text(role.toUpperCase(), style: AVRTextStyles.labelSmall.copyWith(color: AVRColors.primaryGreen)),
                ],
              ),
            ),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Email: ${emp['email'] ?? '-'}', style: AVRTextStyles.bodyMedium),
            const SizedBox(height: 6),
            Text('Phone: ${emp['phone'] ?? '-'}', style: AVRTextStyles.bodyMedium),
            const SizedBox(height: 6),
            Row(
              children: [
                const Text('Status: '),
                StatusBadge(status: (emp['status'] ?? 'active').toString()),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              'Joined: ${(emp['created_at'] ?? '').toString().split('T').first}',
              style: AVRTextStyles.bodySmall.copyWith(color: AVRColors.enterpriseTextSecondary),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Close')),
        ],
      ),
    );
  }

  Future<void> _showStaffDialog({Map<String, dynamic>? existing}) async {
    final isEdit = existing != null;
    final formKey = GlobalKey<FormState>();
    final firstCtrl = TextEditingController(text: existing?['first_name']?.toString() ?? '');
    final lastCtrl = TextEditingController(text: existing?['last_name']?.toString() ?? '');
    final phoneCtrl = TextEditingController(text: existing?['phone']?.toString() ?? '');
    final emailCtrl = TextEditingController(text: existing?['email']?.toString() ?? '');
    final passCtrl = TextEditingController();
    String selectedRole = (existing?['role'] ?? existing?['role_name'] ?? 'staff').toString();
    if (!['manager', 'staff', 'delivery_agent'].contains(selectedRole)) selectedRole = 'staff';

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: Text(isEdit ? 'Edit Employee' : 'Add Employee'),
          content: SizedBox(
            width: 420,
            child: Form(
              key: formKey,
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    CustomTextField(
                      controller: firstCtrl,
                      label: 'First Name *',
                      validator: (v) => (v?.trim().isEmpty ?? true) ? 'Required' : null,
                    ),
                    const SizedBox(height: 10),
                    CustomTextField(controller: lastCtrl, label: 'Last Name'),
                    const SizedBox(height: 10),
                    if (!isEdit) ...[
                      CustomTextField(
                        controller: emailCtrl,
                        label: 'Work Email *',
                        validator: (v) => !(v?.contains('@') ?? false) ? 'Valid email required' : null,
                      ),
                      const SizedBox(height: 10),
                    ],
                    CustomTextField(
                      controller: phoneCtrl,
                      label: 'Phone *',
                      keyboardType: TextInputType.phone,
                      validator: (v) => (v?.trim().length ?? 0) < 10 ? 'Min 10 digits' : null,
                    ),
                    const SizedBox(height: 10),
                    DropdownButtonFormField<String>(
                      value: selectedRole,
                      decoration: const InputDecoration(labelText: 'Role'),
                      items: const [
                        DropdownMenuItem(value: 'manager', child: Text('Branch Manager')),
                        DropdownMenuItem(value: 'staff', child: Text('Nursery Staff')),
                        DropdownMenuItem(value: 'delivery_agent', child: Text('Delivery Agent')),
                      ],
                      onChanged: (v) => setDialogState(() => selectedRole = v ?? 'staff'),
                    ),
                    if (!isEdit) ...[
                      const SizedBox(height: 10),
                      CustomTextField(
                        controller: passCtrl,
                        label: 'Initial Password (min 6) *',
                        obscureText: true,
                        validator: (v) => (v?.trim().length ?? 0) < 6 ? 'Min 6 chars' : null,
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
            PrimaryButton(
              label: isEdit ? 'Save Changes' : 'Create Employee',
              onPressed: () {
                if (formKey.currentState!.validate()) Navigator.pop(ctx, true);
              },
            ),
          ],
        ),
      ),
    );

    if (ok == true) {
      try {
        final repo = ref.read(managementRepositoryProvider);
        if (isEdit) {
          await repo.updateStaff(existing['id'].toString(), {
            'firstName': firstCtrl.text.trim(),
            'lastName': lastCtrl.text.trim(),
            'phone': phoneCtrl.text.trim(),
            'role': selectedRole,
          });
        } else {
          await repo.createStaff({
            'firstName': firstCtrl.text.trim(),
            'lastName': lastCtrl.text.trim(),
            'email': emailCtrl.text.trim(),
            'phone': phoneCtrl.text.trim(),
            'password': passCtrl.text.trim(),
            'role': selectedRole,
          });
        }
        await _loadAll();
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Failed: $e'), backgroundColor: AVRColors.error),
          );
        }
      }
    }
    firstCtrl.dispose();
    lastCtrl.dispose();
    phoneCtrl.dispose();
    emailCtrl.dispose();
    passCtrl.dispose();
  }

  Future<void> _deactivateStaff(Map<String, dynamic> emp) async {
    final confirmed = await ConfirmationDialog.show(
      context,
      title: 'Deactivate Employee?',
      message: 'Disable access for ${emp['first_name']} ${emp['last_name']}?',
      confirmLabel: 'Deactivate',
      destructive: true,
    );
    if (!confirmed) return;
    await ref.read(managementRepositoryProvider).deleteStaff(emp['id'].toString());
    await _loadAll();
  }

  Future<void> _markAttendance(String userId, String action, String status) async {
    try {
      await ref.read(managementRepositoryProvider).markAttendance({
        'userId': userId,
        'attendanceDate': _attendanceDate,
        'action': action,
        'status': status,
      });
      await _loadAll();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Attendance failed: $e'), backgroundColor: AVRColors.error),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 4,
      child: Column(
        children: [
          Container(
            color: Theme.of(context).colorScheme.surface,
            padding: const EdgeInsets.fromLTRB(20, 14, 20, 0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SectionHeader(
                  title: 'Employees, Roles & Attendance',
                  subtitle: 'Team profiles, permission matrix, daily check-in/out & audit activity',
                  trailing: Wrap(
                    spacing: 8,
                    children: [
                      OutlinedButton.icon(
                        onPressed: _loadAll,
                        icon: const Icon(Icons.refresh_rounded, size: 17),
                        label: const Text('Refresh'),
                      ),
                      PrimaryButton(
                        label: 'Add Staff',
                        icon: Icons.person_add_outlined,
                        onPressed: () => _showStaffDialog(),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 8),
                const TabBar(
                  isScrollable: true,
                  tabs: [
                    Tab(text: 'Directory'),
                    Tab(text: 'Attendance'),
                    Tab(text: 'Roles & Permissions'),
                    Tab(text: 'Activity Logs'),
                  ],
                ),
              ],
            ),
          ),
          Expanded(
            child: _isLoading
                ? const LoadingStateWidget(message: 'Loading employee directory...')
                : _error != null
                    ? ErrorStateWidget(message: _error!, onRetry: _loadAll)
                    : TabBarView(
                        children: [
                          // 1. Directory
                          SingleChildScrollView(
                            child: EnterprisePageContainer(
                              child: DataTableWidget<Map<String, dynamic>>(
                                items: _staff,
                                emptyIcon: Icons.badge_outlined,
                                emptyTitle: 'No staff found',
                                emptySubtitle: 'Add nursery managers, floor staff, or delivery riders.',
                                onRowTap: _showEmployeeProfile,
                                columns: [
                                  EnterpriseColumn<Map<String, dynamic>>(
                                    label: 'EMPLOYEE',
                                    cellBuilder: (s) => Text('${s['first_name'] ?? ''} ${s['last_name'] ?? ''}'.trim(),
                                        style: AVRTextStyles.titleSmall),
                                  ),
                                  EnterpriseColumn<Map<String, dynamic>>(
                                    label: 'ROLE',
                                    cellBuilder: (s) => Text((s['role'] ?? s['role_name'] ?? 'staff').toString().toUpperCase()),
                                  ),
                                  EnterpriseColumn<Map<String, dynamic>>(
                                    label: 'CONTACT',
                                    cellBuilder: (s) => Text('${s['email'] ?? ''}\n${s['phone'] ?? ''}'),
                                  ),
                                  EnterpriseColumn<Map<String, dynamic>>(
                                    label: 'STATUS',
                                    cellBuilder: (s) => StatusBadge(status: (s['status'] ?? 'active').toString()),
                                  ),
                                  EnterpriseColumn<Map<String, dynamic>>(
                                    label: 'ACTIONS',
                                    cellBuilder: (s) {
                                      final isOwner = (s['role'] ?? s['role_name']) == 'owner';
                                      return Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          IconButton(
                                            icon: const Icon(Icons.visibility_outlined, size: 18),
                                            onPressed: () => _showEmployeeProfile(s),
                                          ),
                                          if (!isOwner)
                                            IconButton(
                                              icon: const Icon(Icons.edit_outlined, size: 18),
                                              onPressed: () => _showStaffDialog(existing: s),
                                            ),
                                          if (!isOwner)
                                            IconButton(
                                              icon: const Icon(Icons.block_outlined, size: 18, color: AVRColors.error),
                                              onPressed: () => _deactivateStaff(s),
                                            ),
                                        ],
                                      );
                                    },
                                  ),
                                ],
                                mobileCardBuilder: (_, s) {
                                  final name = '${s['first_name'] ?? ''} ${s['last_name'] ?? ''}'.trim();
                                  final role = (s['role'] ?? s['role_name'] ?? 'staff').toString();
                                  final isOwner = role == 'owner';
                                  return Card(
                                    child: ListTile(
                                      onTap: () => _showEmployeeProfile(s),
                                      leading: const CircleAvatar(
                                        backgroundColor: AVRColors.enterpriseGreenSurface,
                                        child: Icon(Icons.badge_outlined, color: AVRColors.primaryGreen),
                                      ),
                                      title: Text(name, style: AVRTextStyles.titleSmall),
                                      subtitle: Text('${role.toUpperCase()} • ${s['phone'] ?? ''}'),
                                      trailing: isOwner
                                          ? StatusBadge(status: (s['status'] ?? 'active').toString())
                                          : PopupMenuButton<String>(
                                              onSelected: (v) {
                                                if (v == 'view') _showEmployeeProfile(s);
                                                if (v == 'edit') _showStaffDialog(existing: s);
                                                if (v == 'deactivate') _deactivateStaff(s);
                                              },
                                              itemBuilder: (_) => const [
                                                PopupMenuItem(value: 'view', child: Text('Profile')),
                                                PopupMenuItem(value: 'edit', child: Text('Edit')),
                                                PopupMenuItem(value: 'deactivate', child: Text('Deactivate')),
                                              ],
                                            ),
                                    ),
                                  );
                                },
                              ),
                            ),
                          ),

                          // 2. Attendance
                          SingleChildScrollView(
                            child: EnterprisePageContainer(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  SectionHeader(
                                    title: 'Daily Attendance • $_attendanceDate',
                                    trailing: OutlinedButton.icon(
                                      icon: const Icon(Icons.calendar_today_outlined, size: 16),
                                      label: const Text('Change Date'),
                                      onPressed: () async {
                                        final picked = await showDatePicker(
                                          context: context,
                                          initialDate: DateTime.tryParse(_attendanceDate) ?? DateTime.now(),
                                          firstDate: DateTime(2024),
                                          lastDate: DateTime(2030),
                                        );
                                        if (picked != null) {
                                          setState(() => _attendanceDate = picked.toIso8601String().split('T').first);
                                          await _loadAll();
                                        }
                                      },
                                    ),
                                  ),
                                  const SizedBox(height: 16),
                                  ..._staff.map((s) {
                                    final uid = s['id'].toString();
                                    final rec = _attendance.cast<Map<String, dynamic>?>().firstWhere(
                                          (a) => a?['user_id']?.toString() == uid,
                                          orElse: () => null,
                                        );
                                    final status = rec?['status']?.toString() ?? 'unmarked';
                                    return Card(
                                      margin: const EdgeInsets.only(bottom: 10),
                                      child: Padding(
                                        padding: const EdgeInsets.all(14),
                                        child: Column(
                                          crossAxisAlignment: CrossAxisAlignment.start,
                                          children: [
                                            Row(
                                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                              children: [
                                                Text('${s['first_name']} ${s['last_name']}', style: AVRTextStyles.titleSmall),
                                                StatusBadge(status: status),
                                              ],
                                            ),
                                            if (rec != null)
                                              Padding(
                                                padding: const EdgeInsets.only(top: 4),
                                                child: Text(
                                                  'Check In: ${rec['check_in']?.toString().split('T').last.split('.').first ?? '-'} • '
                                                  'Check Out: ${rec['check_out']?.toString().split('T').last.split('.').first ?? '-'}',
                                                  style: AVRTextStyles.bodySmall.copyWith(color: AVRColors.enterpriseTextSecondary),
                                                ),
                                              ),
                                            const SizedBox(height: 10),
                                            Wrap(
                                              spacing: 8,
                                              runSpacing: 6,
                                              children: [
                                                OutlinedButton(
                                                  onPressed: () => _markAttendance(uid, 'check_in', 'present'),
                                                  child: const Text('Check In'),
                                                ),
                                                OutlinedButton(
                                                  onPressed: () => _markAttendance(uid, 'check_out', 'present'),
                                                  child: const Text('Check Out'),
                                                ),
                                                TextButton(
                                                  onPressed: () => _markAttendance(uid, 'mark', 'absent'),
                                                  child: const Text('Absent'),
                                                ),
                                                TextButton(
                                                  onPressed: () => _markAttendance(uid, 'mark', 'leave'),
                                                  child: const Text('Leave'),
                                                ),
                                              ],
                                            ),
                                          ],
                                        ),
                                      ),
                                    );
                                  }),
                                ],
                              ),
                            ),
                          ),

                          // 3. Roles & Permissions
                          SingleChildScrollView(
                            child: EnterprisePageContainer(
                              child: Column(
                                children: _roles.map((r) {
                                  final perms = (r['permissions'] as List<dynamic>? ?? []);
                                  return Card(
                                    margin: const EdgeInsets.only(bottom: 12),
                                    child: Padding(
                                      padding: const EdgeInsets.all(16),
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            (r['name'] ?? '').toString().toUpperCase(),
                                            style: AVRTextStyles.titleMedium.copyWith(color: AVRColors.primaryGreen),
                                          ),
                                          const SizedBox(height: 4),
                                          Text(
                                            r['description']?.toString() ?? '',
                                            style: AVRTextStyles.bodySmall.copyWith(color: AVRColors.enterpriseTextSecondary),
                                          ),
                                          const SizedBox(height: 10),
                                          Wrap(
                                            spacing: 6,
                                            runSpacing: 6,
                                            children: perms
                                                .map((p) => Chip(label: Text(p.toString(), style: const TextStyle(fontSize: 11))))
                                                .toList(),
                                          ),
                                        ],
                                      ),
                                    ),
                                  );
                                }).toList(),
                              ),
                            ),
                          ),

                          // 4. Activity Audit Logs
                          SingleChildScrollView(
                            child: EnterprisePageContainer(
                              child: DataTableWidget<Map<String, dynamic>>(
                                items: _auditLogs,
                                emptyIcon: Icons.history_edu_outlined,
                                emptyTitle: 'No activity logs yet',
                                emptySubtitle: 'Authorized employee actions are automatically recorded here.',
                                columns: [
                                  EnterpriseColumn<Map<String, dynamic>>(
                                    label: 'ACTION',
                                    cellBuilder: (a) => Text(a['action']?.toString() ?? '', style: AVRTextStyles.titleSmall),
                                  ),
                                  EnterpriseColumn<Map<String, dynamic>>(
                                    label: 'USER',
                                    cellBuilder: (a) => Text('${a['first_name'] ?? ''} (${a['email'] ?? 'user'})'),
                                  ),
                                  EnterpriseColumn<Map<String, dynamic>>(
                                    label: 'RESOURCE',
                                    cellBuilder: (a) => Text((a['resource'] ?? a['entity_type'] ?? '').toString()),
                                  ),
                                  EnterpriseColumn<Map<String, dynamic>>(
                                    label: 'TIMESTAMP',
                                    cellBuilder: (a) => Text((a['created_at'] ?? '').toString().split('.').first),
                                  ),
                                ],
                                mobileCardBuilder: (_, a) => Card(
                                  child: ListTile(
                                    leading: const Icon(Icons.history_edu_outlined, color: AVRColors.primaryGreen),
                                    title: Text(a['action']?.toString() ?? '', style: AVRTextStyles.titleSmall),
                                    subtitle: Text(
                                      '${a['first_name'] ?? ''} (${a['email'] ?? 'user'}) • ${(a['created_at'] ?? '').toString().split('.').first}',
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
          ),
        ],
      ),
    );
  }
}
