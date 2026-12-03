import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/data/avr_repositories.dart';
import '../../../../core/theme/app_theme.dart';

class CustomersScreen extends ConsumerStatefulWidget {
  const CustomersScreen({super.key});

  @override
  ConsumerState<CustomersScreen> createState() => _CustomersScreenState();
}

class _CustomersScreenState extends ConsumerState<CustomersScreen> {
  final _searchCtrl = TextEditingController();
  bool _isLoading = true;
  String? _error;
  List<Map<String, dynamic>> _customers = [];

  @override
  void initState() {
    super.initState();
    Future.microtask(_loadCustomers);
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadCustomers() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });
    try {
      final data = await ref.read(managementRepositoryProvider).customers(
            search: _searchCtrl.text.trim().isEmpty ? null : _searchCtrl.text.trim(),
            limit: 100,
          );
      if (!mounted) return;
      setState(() {
        _customers = data;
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

  Future<void> _showCustomerDialog({Map<String, dynamic>? existing}) async {
    final isEdit = existing != null;
    final formKey = GlobalKey<FormState>();
    final firstCtrl = TextEditingController(text: existing?['first_name']?.toString() ?? '');
    final lastCtrl = TextEditingController(text: existing?['last_name']?.toString() ?? '');
    final phoneCtrl = TextEditingController(text: existing?['phone']?.toString() ?? '');
    final emailCtrl = TextEditingController(text: existing?['email']?.toString() ?? '');
    final notesCtrl = TextEditingController(text: existing?['notes']?.toString() ?? '');

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(isEdit ? 'Edit Customer' : 'Register Customer'),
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
                TextFormField(
                  controller: phoneCtrl,
                  keyboardType: TextInputType.phone,
                  decoration: const InputDecoration(labelText: 'Phone Number *'),
                  validator: (v) => (v?.trim().length ?? 0) < 10 ? 'Min 10 digits' : null,
                ),
                const SizedBox(height: 8),
                TextFormField(
                  controller: emailCtrl,
                  keyboardType: TextInputType.emailAddress,
                  decoration: const InputDecoration(labelText: 'Email (optional)'),
                ),
                const SizedBox(height: 8),
                TextFormField(controller: notesCtrl, maxLines: 2, decoration: const InputDecoration(labelText: 'Farm / Address Notes')),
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
            child: Text(isEdit ? 'Save' : 'Register'),
          ),
        ],
      ),
    );

    if (ok == true) {
      try {
        final payload = <String, dynamic>{
          'firstName': firstCtrl.text.trim(),
          'lastName': lastCtrl.text.trim(),
          'phone': phoneCtrl.text.trim(),
          if (emailCtrl.text.trim().isNotEmpty) 'email': emailCtrl.text.trim(),
          if (notesCtrl.text.trim().isNotEmpty) 'notes': notesCtrl.text.trim(),
        };
        final repo = ref.read(managementRepositoryProvider);
        if (isEdit) {
          await repo.updateCustomer(existing['id'].toString(), payload);
        } else {
          await repo.createCustomer(payload);
        }
        await _loadCustomers();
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
    notesCtrl.dispose();
  }

  Future<void> _showCustomerDetail(String id) async {
    try {
      final detail = await ref.read(managementRepositoryProvider).customerDetail(id);
      if (!mounted) return;
      final orders = (detail['orders'] as List<dynamic>? ?? []);
      showModalBottomSheet(
        context: context,
        isScrollControlled: true,
        shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(18))),
        builder: (ctx) => Padding(
          padding: const EdgeInsets.all(20),
          child: SizedBox(
            height: 420,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${detail['first_name'] ?? ''} ${detail['last_name'] ?? ''}'.trim(),
                  style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 4),
                Text('${detail['phone'] ?? ''} • ${detail['email'] ?? ''}', style: const TextStyle(color: Colors.grey)),
                const SizedBox(height: 6),
                Text(
                  'Total Spent: ₹${detail['total_spent'] ?? 0} • Loyalty Points: ${detail['loyalty_points'] ?? 0}',
                  style: const TextStyle(fontWeight: FontWeight.bold, color: AVRColors.forestGreen),
                ),
                if ((detail['notes'] ?? '').toString().isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text('Notes: ${detail['notes']}', style: const TextStyle(fontSize: 12.5)),
                ],
                const Divider(height: 22),
                const Text('Purchase & Order History', style: TextStyle(fontWeight: FontWeight.bold)),
                const SizedBox(height: 8),
                Expanded(
                  child: orders.isEmpty
                      ? const Center(child: Text('No orders recorded for this customer yet.'))
                      : ListView.builder(
                          itemCount: orders.length,
                          itemBuilder: (ctx, idx) {
                            final o = Map<String, dynamic>.from(orders[idx] as Map);
                            return ListTile(
                              dense: true,
                              contentPadding: EdgeInsets.zero,
                              title: Text(o['order_number']?.toString() ?? 'Order', style: const TextStyle(fontWeight: FontWeight.bold)),
                              subtitle: Text('${o['status']} • Payment: ${o['payment_status'] ?? 'pending'}'),
                              trailing: Text('₹${o['total_amount']}', style: const TextStyle(fontWeight: FontWeight.bold, color: AVRColors.forestGreen)),
                            );
                          },
                        ),
                ),
              ],
            ),
          ),
        ),
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not load customer history: $e'), backgroundColor: AVRColors.danger),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AVRColors.backgroundLight,
      appBar: AppBar(
        title: const Text('Customer Directory', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18)),
        backgroundColor: Colors.white,
        elevation: 0,
        actions: [
          IconButton(icon: const Icon(Icons.refresh, color: AVRColors.forestGreen), onPressed: _loadCustomers),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: AVRColors.forestGreen,
        foregroundColor: Colors.white,
        onPressed: () => _showCustomerDialog(),
        icon: const Icon(Icons.person_add_alt_1),
        label: const Text('Add Customer'),
      ),
      body: Column(
        children: [
          Container(
            color: Colors.white,
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
            child: TextField(
              controller: _searchCtrl,
              onSubmitted: (_) => _loadCustomers(),
              decoration: InputDecoration(
                hintText: 'Search customer by name, phone, or email...',
                prefixIcon: const Icon(Icons.search),
                suffixIcon: IconButton(icon: const Icon(Icons.arrow_forward), onPressed: _loadCustomers),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                contentPadding: const EdgeInsets.symmetric(horizontal: 12),
              ),
            ),
          ),
          Expanded(
            child: _isLoading
                ? const Center(child: CircularProgressIndicator(color: AVRColors.forestGreen))
                : _error != null
                    ? Center(child: Text(_error!))
                    : _customers.isEmpty
                        ? const Center(child: Text('No customers found.'))
                        : RefreshIndicator(
                            onRefresh: _loadCustomers,
                            child: ListView.builder(
                              padding: const EdgeInsets.fromLTRB(16, 12, 16, 80),
                              itemCount: _customers.length,
                              itemBuilder: (ctx, i) {
                                final c = _customers[i];
                                final fullName = '${c['first_name'] ?? ''} ${c['last_name'] ?? ''}'.trim();
                                return Card(
                                  margin: const EdgeInsets.only(bottom: 10),
                                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                                  child: ListTile(
                                    onTap: () => _showCustomerDetail(c['id'].toString()),
                                    leading: CircleAvatar(
                                      backgroundColor: AVRColors.forestGreenSurface,
                                      child: Text(fullName.isNotEmpty ? fullName[0].toUpperCase() : 'C',
                                          style: const TextStyle(color: AVRColors.forestGreen, fontWeight: FontWeight.bold)),
                                    ),
                                    title: Text(fullName.isEmpty ? 'Unnamed Customer' : fullName, style: const TextStyle(fontWeight: FontWeight.bold)),
                                    subtitle: Text(
                                      '${c['phone'] ?? ''} • ${c['order_count'] ?? 0} orders • ₹${c['total_spent'] ?? 0} spent',
                                      style: const TextStyle(fontSize: 12),
                                    ),
                                    trailing: IconButton(
                                      icon: const Icon(Icons.edit_outlined, size: 20),
                                      onPressed: () => _showCustomerDialog(existing: c),
                                    ),
                                  ),
                                );
                              },
                            ),
                          ),
          ),
        ],
      ),
    );
  }
}
