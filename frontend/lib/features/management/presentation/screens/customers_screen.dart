import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/data/avr_repositories.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/enterprise_components.dart';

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
        title: Text(isEdit ? 'Edit Customer Profile' : 'Register Customer'),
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
                  CustomTextField(
                    controller: phoneCtrl,
                    label: 'Phone Number *',
                    keyboardType: TextInputType.phone,
                    validator: (v) => (v?.trim().length ?? 0) < 10 ? 'Min 10 digits' : null,
                  ),
                  const SizedBox(height: 10),
                  CustomTextField(
                    controller: emailCtrl,
                    label: 'Email (optional)',
                    keyboardType: TextInputType.emailAddress,
                  ),
                  const SizedBox(height: 10),
                  CustomTextField(controller: notesCtrl, label: 'Farm / Address Notes', maxLines: 2),
                ],
              ),
            ),
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          PrimaryButton(
            label: isEdit ? 'Save Profile' : 'Register Customer',
            onPressed: () {
              if (formKey.currentState!.validate()) Navigator.pop(ctx, true);
            },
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
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(isEdit ? 'Customer updated' : 'Customer registered'),
              backgroundColor: AVRColors.primaryGreen,
            ),
          );
        }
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
    notesCtrl.dispose();
  }

  Future<void> _showCustomerDetail(String id) async {
    try {
      final detail = await ref.read(managementRepositoryProvider).customerDetail(id);
      if (!mounted) return;
      final orders = (detail['orders'] as List<dynamic>? ?? []);
      final name = '${detail['first_name'] ?? ''} ${detail['last_name'] ?? ''}'.trim();
      showDialog(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Row(
            children: [
              CircleAvatar(
                backgroundColor: AVRColors.enterpriseGreenSurface,
                child: Text(
                  name.isNotEmpty ? name[0].toUpperCase() : 'C',
                  style: const TextStyle(color: AVRColors.deepEmerald, fontWeight: FontWeight.w700),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(name.isEmpty ? 'Customer Profile' : name, style: AVRTextStyles.titleMedium),
                    Text(
                      '${detail['phone'] ?? ''} • ${detail['email'] ?? ''}',
                      style: AVRTextStyles.bodySmall.copyWith(color: AVRColors.enterpriseTextSecondary),
                    ),
                  ],
                ),
              ),
            ],
          ),
          content: SizedBox(
            width: 500,
            height: 360,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    Chip(label: Text('Total Spent: ₹${detail['total_spent'] ?? 0}')),
                    Chip(label: Text('Loyalty: ${detail['loyalty_points'] ?? 0} pts')),
                    Chip(label: Text('${orders.length} Orders')),
                  ],
                ),
                if ((detail['notes'] ?? '').toString().isNotEmpty) ...[
                  const SizedBox(height: 10),
                  Text('Notes: ${detail['notes']}', style: AVRTextStyles.bodySmall),
                ],
                const Divider(height: 22),
                Text('Order & Purchase History', style: AVRTextStyles.titleSmall),
                const SizedBox(height: 8),
                Expanded(
                  child: orders.isEmpty
                      ? const EmptyStateWidget(
                          icon: Icons.receipt_long_outlined,
                          title: 'No Orders Yet',
                          subtitle: 'Orders placed by this customer will appear here.',
                        )
                      : ListView.separated(
                          itemCount: orders.length,
                          separatorBuilder: (_, __) => const Divider(height: 1),
                          itemBuilder: (ctx, idx) {
                            final o = Map<String, dynamic>.from(orders[idx] as Map);
                            return ListTile(
                              dense: true,
                              contentPadding: EdgeInsets.zero,
                              title: Text(o['order_number']?.toString() ?? 'Order', style: AVRTextStyles.titleSmall),
                              subtitle: Text('Payment: ${o['payment_status'] ?? 'pending'}'),
                              trailing: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  StatusBadge(status: (o['status'] ?? 'confirmed').toString()),
                                  const SizedBox(width: 8),
                                  Text('₹${o['total_amount'] ?? 0}', style: AVRTextStyles.titleSmall),
                                ],
                              ),
                            );
                          },
                        ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Close')),
          ],
        ),
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not load customer history: $e'), backgroundColor: AVRColors.error),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final totalRevenue = _customers.fold<double>(
      0.0,
      (s, c) => s + (double.tryParse((c['total_spent'] ?? 0).toString()) ?? 0.0),
    );
    final totalOrders = _customers.fold<int>(
      0,
      (s, c) => s + (int.tryParse((c['order_count'] ?? 0).toString()) ?? 0),
    );

    return RefreshIndicator(
      color: AVRColors.primaryGreen,
      onRefresh: _loadCustomers,
      child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        child: EnterprisePageContainer(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SectionHeader(
                title: 'Customer Directory & CRM',
                subtitle: 'Contact details, purchase history & loyalty balances',
                trailing: Wrap(
                  spacing: 8,
                  children: [
                    OutlinedButton.icon(
                      onPressed: _loadCustomers,
                      icon: const Icon(Icons.refresh_rounded, size: 17),
                      label: const Text('Refresh'),
                    ),
                    PrimaryButton(
                      label: 'Add Customer',
                      icon: Icons.person_add_alt_1_outlined,
                      onPressed: () => _showCustomerDialog(),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),

              LayoutBuilder(
                builder: (context, constraints) {
                  final cols = constraints.maxWidth >= 720 ? 3 : 1;
                  return GridView.count(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    crossAxisCount: cols,
                    crossAxisSpacing: 12,
                    mainAxisSpacing: 12,
                    childAspectRatio: cols == 3 ? 2.2 : 2.7,
                    children: [
                      DashboardStatCard(
                        title: 'Registered Customers',
                        value: '${_customers.length}',
                        icon: Icons.people_outline_rounded,
                      ),
                      DashboardStatCard(
                        title: 'Cumulative Orders',
                        value: '$totalOrders',
                        icon: Icons.shopping_bag_outlined,
                        accentColor: AVRColors.terracotta,
                      ),
                      DashboardStatCard(
                        title: 'Customer Spend',
                        value: '₹${totalRevenue.toStringAsFixed(0)}',
                        icon: Icons.payments_outlined,
                        accentColor: AVRColors.success,
                      ),
                    ],
                  );
                },
              ),
              const SizedBox(height: 16),

              Card(
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Row(
                    children: [
                      Expanded(
                        child: SearchField(
                          controller: _searchCtrl,
                          hint: 'Search customer by name, phone, or email...',
                          onSubmitted: (_) => _loadCustomers(),
                          onClear: _loadCustomers,
                        ),
                      ),
                      const SizedBox(width: 10),
                      OutlinedButton(onPressed: _loadCustomers, child: const Text('Search')),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),

              if (_isLoading)
                const Padding(
                  padding: EdgeInsets.all(40),
                  child: LoadingStateWidget(message: 'Loading customers...'),
                )
              else if (_error != null)
                ErrorStateWidget(message: _error!, onRetry: _loadCustomers)
              else
                DataTableWidget<Map<String, dynamic>>(
                  items: _customers,
                  emptyIcon: Icons.people_outline_rounded,
                  emptyTitle: 'No customers found',
                  emptySubtitle: 'Register a farmer or customer to track their purchases.',
                  onRowTap: (c) => _showCustomerDetail(c['id'].toString()),
                  columns: [
                    EnterpriseColumn<Map<String, dynamic>>(
                      label: 'CUSTOMER',
                      cellBuilder: (c) {
                        final name = '${c['first_name'] ?? ''} ${c['last_name'] ?? ''}'.trim();
                        return Text(name.isEmpty ? 'Unnamed Customer' : name, style: AVRTextStyles.titleSmall);
                      },
                    ),
                    EnterpriseColumn<Map<String, dynamic>>(
                      label: 'CONTACT',
                      cellBuilder: (c) => Text('${c['phone'] ?? '-'}\n${c['email'] ?? ''}'),
                    ),
                    EnterpriseColumn<Map<String, dynamic>>(
                      label: 'ORDERS',
                      numeric: true,
                      cellBuilder: (c) => Text('${c['order_count'] ?? 0}'),
                    ),
                    EnterpriseColumn<Map<String, dynamic>>(
                      label: 'TOTAL SPENT',
                      numeric: true,
                      cellBuilder: (c) => Text(
                        '₹${c['total_spent'] ?? 0}',
                        style: AVRTextStyles.titleSmall.copyWith(color: AVRColors.primaryGreen),
                      ),
                    ),
                    EnterpriseColumn<Map<String, dynamic>>(
                      label: 'ACTIONS',
                      cellBuilder: (c) => Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          IconButton(
                            icon: const Icon(Icons.history_rounded, size: 18),
                            tooltip: 'Order History',
                            onPressed: () => _showCustomerDetail(c['id'].toString()),
                          ),
                          IconButton(
                            icon: const Icon(Icons.edit_outlined, size: 18),
                            tooltip: 'Edit Profile',
                            onPressed: () => _showCustomerDialog(existing: c),
                          ),
                        ],
                      ),
                    ),
                  ],
                  mobileCardBuilder: (ctx, c) {
                    final fullName = '${c['first_name'] ?? ''} ${c['last_name'] ?? ''}'.trim();
                    return Card(
                      child: ListTile(
                        onTap: () => _showCustomerDetail(c['id'].toString()),
                        leading: CircleAvatar(
                          backgroundColor: AVRColors.enterpriseGreenSurface,
                          child: Text(
                            fullName.isNotEmpty ? fullName[0].toUpperCase() : 'C',
                            style: const TextStyle(color: AVRColors.deepEmerald, fontWeight: FontWeight.w700),
                          ),
                        ),
                        title: Text(fullName.isEmpty ? 'Unnamed Customer' : fullName, style: AVRTextStyles.titleSmall),
                        subtitle: Text('${c['phone'] ?? ''} • ${c['order_count'] ?? 0} orders • ₹${c['total_spent'] ?? 0}'),
                        trailing: IconButton(
                          icon: const Icon(Icons.edit_outlined, size: 19),
                          onPressed: () => _showCustomerDialog(existing: c),
                        ),
                      ),
                    );
                  },
                ),
              const SizedBox(height: 32),
            ],
          ),
        ),
      ),
    );
  }
}
