import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../../../core/data/avr_repositories.dart';
import '../../../../core/localization/app_strings.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/enterprise_components.dart';
import '../../../auth/data/providers/auth_provider.dart';

class DeliveryDashboardScreen extends ConsumerStatefulWidget {
  const DeliveryDashboardScreen({super.key});

  @override
  ConsumerState<DeliveryDashboardScreen> createState() => _DeliveryDashboardScreenState();
}

class _DeliveryDashboardScreenState extends ConsumerState<DeliveryDashboardScreen> {
  bool _isLoading = true;
  String? _error;
  String _statusFilter = 'all';
  List<Map<String, dynamic>> _deliveries = [];

  @override
  void initState() {
    super.initState();
    Future.microtask(_loadDeliveries);
  }

  Future<void> _loadDeliveries() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });
    try {
      final auth = ref.read(authStateProvider);
      final repo = ref.read(deliveryRepositoryProvider);
      final data = auth.isDeliveryAgent ? await repo.mine() : await repo.all();
      if (!mounted) return;
      setState(() {
        _deliveries = data;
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

  Future<void> _updateStatus(String deliveryId, String nextStatus) async {
    try {
      await ref.read(deliveryRepositoryProvider).updateStatus(deliveryId, nextStatus);
      await _loadDeliveries();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Delivery marked ${nextStatus.replaceAll('_', ' ')}'),
            backgroundColor: AVRColors.primaryGreen,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Update failed: $e'), backgroundColor: AVRColors.error),
        );
      }
    }
  }

  Future<void> _markDelivered(String deliveryId) async {
    final notesCtrl = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Confirm Delivery (POD)'),
        content: CustomTextField(
          controller: notesCtrl,
          label: 'Proof of Delivery Notes',
          hint: 'Handed over healthy seedlings at farm gate',
          maxLines: 2,
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          PrimaryButton(
            label: 'Complete Delivery',
            onPressed: () => Navigator.pop(ctx, true),
          ),
        ],
      ),
    );
    if (ok == true) {
      try {
        await ref.read(deliveryRepositoryProvider).delivered(
              deliveryId,
              notes: notesCtrl.text.trim().isNotEmpty ? notesCtrl.text.trim() : null,
            );
        ref.invalidate(deliveriesProvider);
        await _loadDeliveries();
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Delivery marked as completed'), backgroundColor: AVRColors.success),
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
    notesCtrl.dispose();
  }

  Future<void> _markFailed(String deliveryId) async {
    final reasonCtrl = TextEditingController();
    final formKey = GlobalKey<FormState>();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Report Failed Delivery'),
        content: Form(
          key: formKey,
          child: CustomTextField(
            controller: reasonCtrl,
            label: 'Failure Reason *',
            hint: 'Customer unreachable / gate closed',
            validator: (v) => (v?.trim().length ?? 0) < 3 ? 'Enter reason' : null,
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          PrimaryButton(
            label: 'Mark Failed',
            backgroundColor: AVRColors.error,
            onPressed: () {
              if (formKey.currentState!.validate()) Navigator.pop(ctx, true);
            },
          ),
        ],
      ),
    );
    if (ok == true) {
      try {
        await ref.read(deliveryRepositoryProvider).failed(deliveryId, reasonCtrl.text.trim());
        await _loadDeliveries();
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Failed: $e'), backgroundColor: AVRColors.error),
          );
        }
      }
    }
    reasonCtrl.dispose();
  }

  Future<void> _showAssignDeliveryDialog() async {
    try {
      final orders = await ref.read(orderRepositoryProvider).orders(limit: 50);
      final staff = await ref.read(managementRepositoryProvider).staff();
      final riders = staff.where((s) => (s['role'] ?? s['role_name']) == 'delivery_agent').toList();
      final eligibleOrders = orders.where((o) => ['confirmed', 'packed'].contains(o['status'])).toList();
      if (!mounted) return;
      if (eligibleOrders.isEmpty || riders.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              riders.isEmpty
                  ? 'No delivery_agent staff found. Add a delivery rider in Employees first.'
                  : 'No confirmed or packed orders awaiting dispatch.',
            ),
          ),
        );
        return;
      }

      String selectedOrderId = eligibleOrders.first['id'].toString();
      String selectedRiderId = riders.first['id'].toString();

      final confirmed = await showDialog<bool>(
        context: context,
        builder: (ctx) => StatefulBuilder(
          builder: (ctx, setDialogState) => AlertDialog(
            title: const Text('Assign Order to Rider'),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                DropdownButtonFormField<String>(
                  value: selectedOrderId,
                  isExpanded: true,
                  decoration: const InputDecoration(labelText: 'Order'),
                  items: eligibleOrders
                      .map((o) => DropdownMenuItem(
                            value: o['id'].toString(),
                            child: Text('${o['order_number']} (₹${o['total_amount']})', overflow: TextOverflow.ellipsis),
                          ))
                      .toList(),
                  onChanged: (v) => setDialogState(() => selectedOrderId = v ?? selectedOrderId),
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  value: selectedRiderId,
                  isExpanded: true,
                  decoration: const InputDecoration(labelText: 'Delivery Rider'),
                  items: riders
                      .map((r) => DropdownMenuItem(
                            value: r['id'].toString(),
                            child: Text('${r['first_name'] ?? ''} ${r['last_name'] ?? ''}'.trim()),
                          ))
                      .toList(),
                  onChanged: (v) => setDialogState(() => selectedRiderId = v ?? selectedRiderId),
                ),
              ],
            ),
            actions: [
              TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
              PrimaryButton(
                label: 'Assign & Dispatch',
                onPressed: () => Navigator.pop(ctx, true),
              ),
            ],
          ),
        ),
      );

      if (confirmed == true) {
        await ref.read(deliveryRepositoryProvider).assign(selectedOrderId, selectedRiderId);
        await _loadDeliveries();
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Assignment error: $e'), backgroundColor: AVRColors.error),
        );
      }
    }
  }

  String _formatAddress(dynamic raw) {
    if (raw is Map) {
      return [raw['street'], raw['city'], raw['state'], raw['pincode']]
          .where((e) => e != null && e.toString().trim().isNotEmpty)
          .join(', ');
    }
    return raw?.toString() ?? 'Address not specified';
  }

  @override
  Widget build(BuildContext context) {
    ref.watch(appLanguageProvider);
    final auth = ref.watch(authStateProvider);
    final canAssign = auth.isOwner || auth.isManager || auth.isStaff;

    final assignedCount = _deliveries.where((d) => d['status'] == 'assigned').length;
    final inTransitCount = _deliveries.where((d) => ['picked_up', 'in_transit'].contains(d['status'])).length;
    final deliveredCount = _deliveries.where((d) => d['status'] == 'delivered').length;
    final failedCount = _deliveries.where((d) => d['status'] == 'failed').length;

    final filtered = _statusFilter == 'all'
        ? _deliveries
        : _deliveries.where((d) => (d['status'] ?? '').toString() == _statusFilter).toList();

    return RefreshIndicator(
      color: AVRColors.primaryGreen,
      onRefresh: _loadDeliveries,
      child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        child: EnterprisePageContainer(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SectionHeader(
                title: ref.tr('nursery_delivery_fleet'),
                subtitle: auth.isDeliveryAgent
                    ? 'Assigned deliveries for ${auth.fullName.isNotEmpty ? auth.fullName : 'Delivery Rider'}'
                    : 'Fleet dispatch tracking, rider assignments & POD completion',
                trailing: Wrap(
                  spacing: 8,
                  children: [
                    OutlinedButton.icon(
                      onPressed: _loadDeliveries,
                      icon: const Icon(Icons.refresh_rounded, size: 17),
                      label: const Text('Refresh'),
                    ),
                    if (canAssign)
                      PrimaryButton(
                        label: 'Assign Rider',
                        icon: Icons.assignment_ind_outlined,
                        onPressed: _showAssignDeliveryDialog,
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 16),

              LayoutBuilder(
                builder: (context, constraints) {
                  final cols = constraints.maxWidth >= 900 ? 4 : 2;
                  return GridView.count(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    crossAxisCount: cols,
                    crossAxisSpacing: 12,
                    mainAxisSpacing: 12,
                    childAspectRatio: constraints.maxWidth >= 900 ? 2.1 : 1.9,
                    children: [
                      DashboardStatCard(title: 'Assigned', value: '$assignedCount', icon: Icons.assignment_outlined),
                      DashboardStatCard(
                        title: 'In Transit',
                        value: '$inTransitCount',
                        icon: Icons.local_shipping_outlined,
                        accentColor: AVRColors.terracotta,
                      ),
                      DashboardStatCard(
                        title: 'Delivered',
                        value: '$deliveredCount',
                        icon: Icons.done_all_rounded,
                        accentColor: AVRColors.success,
                      ),
                      DashboardStatCard(
                        title: 'Failed',
                        value: '$failedCount',
                        icon: Icons.error_outline_rounded,
                        accentColor: AVRColors.error,
                      ),
                    ],
                  );
                },
              ),
              const SizedBox(height: 16),

              FilterBar<String>(
                selected: _statusFilter,
                options: const [
                  FilterOption(value: 'all', label: 'All'),
                  FilterOption(value: 'assigned', label: 'Assigned'),
                  FilterOption(value: 'picked_up', label: 'Picked Up'),
                  FilterOption(value: 'in_transit', label: 'In Transit'),
                  FilterOption(value: 'delivered', label: 'Delivered'),
                  FilterOption(value: 'failed', label: 'Failed'),
                ],
                onSelected: (v) => setState(() => _statusFilter = v),
              ),
              const SizedBox(height: 16),

              if (_isLoading)
                const Padding(
                  padding: EdgeInsets.all(40),
                  child: LoadingStateWidget(message: 'Loading deliveries...'),
                )
              else if (_error != null)
                ErrorStateWidget(message: _error!, onRetry: _loadDeliveries)
              else if (filtered.isEmpty)
                const EmptyStateWidget(
                  icon: Icons.local_shipping_outlined,
                  title: 'No deliveries found',
                  subtitle: 'Assigned shipments and delivery routes will appear here.',
                )
              else
                Column(
                  children: filtered.map(_buildDeliveryCard).toList(),
                ),
              const SizedBox(height: 32),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildDeliveryCard(Map<String, dynamic> del) {
    final status = (del['status'] ?? 'assigned').toString();
    final deliveryId = del['id'].toString();
    final orderId = del['order_id']?.toString() ?? '';
    final orderNumber = del['order_number']?.toString() ?? 'Order';
    final customerName = '${del['customer_first'] ?? ''} ${del['customer_last'] ?? ''}'.trim();
    final phone = del['customer_phone']?.toString() ?? '';
    final address = _formatAddress(del['shipping_address']);
    final amount = double.tryParse((del['total_amount'] ?? 0).toString()) ?? 0;
    final paymentMethod = (del['payment_method'] ?? 'cash').toString().toUpperCase();
    final paymentStatus = (del['payment_status'] ?? 'pending').toString().toUpperCase();
    final isDelivered = status == 'delivered';
    final isFailed = status == 'failed';

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(orderNumber, style: AVRTextStyles.titleMedium.copyWith(color: AVRColors.primaryGreen)),
                StatusBadge(status: status),
              ],
            ),
            const SizedBox(height: 8),
            Text(customerName.isEmpty ? 'Customer' : customerName, style: AVRTextStyles.titleSmall),
            if (phone.isNotEmpty)
              Text(phone, style: AVRTextStyles.bodySmall.copyWith(color: AVRColors.enterpriseTextSecondary)),
            const SizedBox(height: 6),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(Icons.location_on_outlined, size: 16, color: AVRColors.enterpriseTextSecondary),
                const SizedBox(width: 4),
                Expanded(child: Text(address, style: AVRTextStyles.bodySmall)),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              'Amount: ₹${amount.toStringAsFixed(0)} • $paymentMethod ($paymentStatus)',
              style: AVRTextStyles.labelLarge.copyWith(color: AVRColors.deepEmerald),
            ),
            const Divider(height: 20),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                if (phone.isNotEmpty)
                  OutlinedButton.icon(
                    icon: const Icon(Icons.phone_outlined, size: 16),
                    label: const Text('Call Customer'),
                    onPressed: () => launchUrl(Uri.parse('tel:${phone.replaceAll(' ', '')}')),
                  ),
                if (orderId.isNotEmpty)
                  OutlinedButton.icon(
                    icon: const Icon(Icons.map_outlined, size: 16),
                    label: const Text('Live Track'),
                    onPressed: () => context.push('/deliveries/$orderId/track'),
                  ),
                if (status == 'assigned')
                  PrimaryButton(
                    label: 'Mark Picked Up',
                    backgroundColor: AVRColors.warning,
                    onPressed: () => _updateStatus(deliveryId, 'picked_up'),
                  ),
                if (status == 'picked_up' || status == 'assigned')
                  PrimaryButton(
                    label: 'In Transit',
                    backgroundColor: AVRColors.terracotta,
                    onPressed: () => _updateStatus(deliveryId, 'in_transit'),
                  ),
                if (!isDelivered && !isFailed) ...[
                  PrimaryButton(
                    label: 'Mark Delivered',
                    icon: Icons.check_circle_outline,
                    onPressed: () => _markDelivered(deliveryId),
                  ),
                  TextButton(
                    style: TextButton.styleFrom(foregroundColor: AVRColors.error),
                    onPressed: () => _markFailed(deliveryId),
                    child: const Text('Report Failed'),
                  ),
                ],
              ],
            ),
          ],
        ),
      ),
    );
  }
}
