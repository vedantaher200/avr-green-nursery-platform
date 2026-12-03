import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/data/avr_repositories.dart';
import '../../../../core/theme/app_theme.dart';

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
          content: Form(
            key: formKey,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextFormField(
                    controller: firstCtrl,
                    decoration: const InputDecoration(labelText: 'First Name *'),
                    validator: (v) => (v?.trim().isEmpty ?? true) ? 'Required' : null,
                  ),
                  const SizedBox(height: 8),
                  TextFormField(controller: lastCtrl, decoration: const InputDecoration(labelText: 'Last Name')),
                  const SizedBox(height: 8),
                  if (!isEdit) ...[
                    TextFormField(
                      controller: emailCtrl,
                      decoration: const InputDecoration(labelText: 'Work Email *'),
                      validator: (v) => !(v?.contains('@') ?? false) ? 'Valid email required' : null,
                    ),
                    const SizedBox(height: 8),
                  ],
                  TextFormField(
                    controller: phoneCtrl,
                    keyboardType: TextInputType.phone,
                    decoration: const InputDecoration(labelText: 'Phone *'),
                    validator: (v) => (v?.trim().length ?? 0) < 10 ? 'Min 10 digits' : null,
                  ),
                  const SizedBox(height: 8),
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
                    const SizedBox(height: 8),
                    TextFormField(
                      controller: passCtrl,
                      obscureText: true,
                      decoration: const InputDecoration(labelText: 'Initial Password (min 6) *'),
                      validator: (v) => (v?.trim().length ?? 0) < 6 ? 'Min 6 chars' : null,
                    ),
                  ],
                ],
              ),
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
            ElevatedButton(
              onPressed: () {
                if (formKey.currentState!.validate()) Navigator.pop(ctx, true);
              },
              child: Text(isEdit ? 'Save' : 'Create Employee'),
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
            SnackBar(content: Text('Failed: $e'), backgroundColor: AVRColors.danger),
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
          SnackBar(content: Text('Attendance failed: $e'), backgroundColor: AVRColors.danger),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 4,
      child: Scaffold(
        backgroundColor: AVRColors.backgroundLight,
        appBar: AppBar(
          title: const Text('Employees, Roles & Attendance', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18)),
          backgroundColor: Colors.white,
          elevation: 0,
          actions: [
            IconButton(icon: const Icon(Icons.refresh, color: AVRColors.forestGreen), onPressed: _loadAll),
          ],
          bottom: const TabBar(
            isScrollable: true,
            labelColor: AVRColors.forestGreen,
            indicatorColor: AVRColors.forestGreen,
            tabs: [
              Tab(text: 'Employees'),
              Tab(text: 'Attendance'),
              Tab(text: 'Roles & Permissions'),
              Tab(text: 'Activity Logs'),
            ],
          ),
        ),
        floatingActionButton: FloatingActionButton.extended(
          backgroundColor: AVRColors.forestGreen,
          foregroundColor: Colors.white,
          onPressed: () => _showStaffDialog(),
          icon: const Icon(Icons.person_add),
          label: const Text('Add Staff'),
        ),
        body: _isLoading
            ? const Center(child: CircularProgressIndicator(color: AVRColors.forestGreen))
            : _error != null
                ? Center(child: Text(_error!))
                : TabBarView(
                    children: [
                      // 1. Staff Tab
                      ListView.builder(
                        padding: const EdgeInsets.fromLTRB(16, 12, 16, 80),
                        itemCount: _staff.length,
                        itemBuilder: (ctx, i) {
                          final s = _staff[i];
                          final name = '${s['first_name'] ?? ''} ${s['last_name'] ?? ''}'.trim();
                          final role = (s['role'] ?? s['role_name'] ?? 'staff').toString();
                          final isOwner = role == 'owner';
                          return Card(
                            margin: const EdgeInsets.only(bottom: 10),
                            child: ListTile(
                              leading: CircleAvatar(
                                backgroundColor: AVRColors.forestGreenSurface,
                                child: const Icon(Icons.badge_outlined, color: AVRColors.forestGreen),
                              ),
                              title: Text(name, style: const TextStyle(fontWeight: FontWeight.bold)),
                              subtitle: Text('${role.toUpperCase()} • ${s['email'] ?? ''}\n${s['phone'] ?? ''} • Status: ${s['status'] ?? 'active'}'),
                              isThreeLine: true,
                              trailing: isOwner
                                  ? null
                                  : PopupMenuButton<String>(
                                      onSelected: (v) async {
                                        if (v == 'edit') _showStaffDialog(existing: s);
                                        if (v == 'deactivate') {
                                          await ref.read(managementRepositoryProvider).deleteStaff(s['id'].toString());
                                          await _loadAll();
                                        }
                                      },
                                      itemBuilder: (ctx) => const [
                                        PopupMenuItem(value: 'edit', child: Text('Edit')),
                                        PopupMenuItem(value: 'deactivate', child: Text('Deactivate')),
                                      ],
                                    ),
                            ),
                          );
                        },
                      ),

                      // 2. Attendance Tab
                      Column(
                        children: [
                          Container(
                            color: Colors.white,
                            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text('Date: $_attendanceDate', style: const TextStyle(fontWeight: FontWeight.bold)),
                                TextButton.icon(
                                  icon: const Icon(Icons.calendar_today, size: 16),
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
                              ],
                            ),
                          ),
                          Expanded(
                            child: ListView.builder(
                              padding: const EdgeInsets.all(16),
                              itemCount: _staff.length,
                              itemBuilder: (ctx, i) {
                                final s = _staff[i];
                                final uid = s['id'].toString();
                                final rec = _attendance.cast<Map<String, dynamic>?>().firstWhere(
                                      (a) => a?['user_id']?.toString() == uid,
                                      orElse: () => null,
                                    );
                                final status = rec?['status']?.toString() ?? 'unmarked';
                                return Card(
                                  margin: const EdgeInsets.only(bottom: 10),
                                  child: Padding(
                                    padding: const EdgeInsets.all(12),
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Row(
                                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                          children: [
                                            Text('${s['first_name']} ${s['last_name']}', style: const TextStyle(fontWeight: FontWeight.bold)),
                                            Text(status.toUpperCase(), style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: AVRColors.forestGreen)),
                                          ],
                                        ),
                                        if (rec != null)
                                          Text(
                                            'In: ${rec['check_in']?.toString().split('T').last.split('.').first ?? '-'} • Out: ${rec['check_out']?.toString().split('T').last.split('.').first ?? '-'}',
                                            style: const TextStyle(fontSize: 11.5, color: Colors.grey),
                                          ),
                                        const SizedBox(height: 8),
                                        Wrap(
                                          spacing: 6,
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
                              },
                            ),
                          ),
                        ],
                      ),

                      // 3. Roles & Permissions Tab
                      ListView.builder(
                        padding: const EdgeInsets.all(16),
                        itemCount: _roles.length,
                        itemBuilder: (ctx, i) {
                          final r = _roles[i];
                          final perms = (r['permissions'] as List<dynamic>? ?? []);
                          return Card(
                            margin: const EdgeInsets.only(bottom: 10),
                            child: Padding(
                              padding: const EdgeInsets.all(14),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text((r['name'] ?? '').toString().toUpperCase(), style: const TextStyle(fontWeight: FontWeight.bold, color: AVRColors.forestGreen)),
                                  const SizedBox(height: 4),
                                  Text(r['description']?.toString() ?? '', style: const TextStyle(fontSize: 12, color: Colors.grey)),
                                  const SizedBox(height: 8),
                                  Wrap(
                                    spacing: 6,
                                    runSpacing: 6,
                                    children: perms.map((p) => Chip(label: Text(p.toString(), style: const TextStyle(fontSize: 11)), visualDensity: VisualDensity.compact)).toList(),
                                  ),
                                ],
                              ),
                            ),
                          );
                        },
                      ),

                      // 4. Activity Audit Logs Tab
                      _auditLogs.isEmpty
                          ? const Center(child: Text('No activity logs recorded yet.'))
                          : ListView.builder(
                              padding: const EdgeInsets.all(16),
                              itemCount: _auditLogs.length,
                              itemBuilder: (ctx, i) {
                                final a = _auditLogs[i];
                                return Card(
                                  margin: const EdgeInsets.only(bottom: 8),
                                  child: ListTile(
                                    leading: const Icon(Icons.history_edu_outlined, color: AVRColors.forestGreen),
                                    title: Text(a['action']?.toString() ?? '', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                                    subtitle: Text(
                                      '${a['first_name'] ?? ''} (${a['email'] ?? 'user'}) • ${a['resource'] ?? a['entity_type'] ?? ''} • ${(a['created_at'] ?? '').toString().split('.').first}',
                                      style: const TextStyle(fontSize: 11.5),
                                    ),
                                  ),
                                );
                              },
                            ),
                    ],
                  ),
      ),
    );
  }
}
