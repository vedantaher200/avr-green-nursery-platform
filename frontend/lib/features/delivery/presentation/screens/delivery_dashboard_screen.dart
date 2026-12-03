import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../../../core/data/avr_repositories.dart';
import '../../../../core/localization/app_strings.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/language_selector_dialog.dart';
import '../../../auth/data/providers/auth_provider.dart';

class DeliveryDashboardScreen extends ConsumerStatefulWidget {
  const DeliveryDashboardScreen({super.key});

  @override
  ConsumerState<DeliveryDashboardScreen> createState() => _DeliveryDashboardScreenState();
}

class _DeliveryDashboardScreenState extends ConsumerState<DeliveryDashboardScreen> {
  bool _isLoading = true;
  String? _error;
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
          SnackBar(content: Text('Delivery marked ${nextStatus.replaceAll('_', ' ')}'), backgroundColor: AVRColors.forestGreen),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Update failed: $e'), backgroundColor: AVRColors.danger),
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
        content: TextField(
          controller: notesCtrl,
          decoration: const InputDecoration(
            labelText: 'Proof of Delivery Notes',
            hintText: 'Handed over healthy seedlings at farm gate',
          ),
          maxLines: 2,
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: AVRColors.forestGreen, foregroundColor: Colors.white),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Complete Delivery'),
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
            const SnackBar(content: Text('Delivery marked completed'), backgroundColor: AVRColors.success),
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
          child: TextFormField(
            controller: reasonCtrl,
            decoration: const InputDecoration(labelText: 'Failure Reason *', hintText: 'Customer unreachable / gate closed'),
            validator: (v) => (v?.trim().length ?? 0) < 3 ? 'Enter reason' : null,
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: AVRColors.danger, foregroundColor: Colors.white),
            onPressed: () {
              if (formKey.currentState!.validate()) Navigator.pop(ctx, true);
            },
            child: const Text('Mark Failed'),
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
            SnackBar(content: Text('Failed: $e'), backgroundColor: AVRColors.danger),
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
                  : 'No confirmed/packed orders awaiting dispatch.',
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
              ElevatedButton(
                onPressed: () => Navigator.pop(ctx, true),
                child: const Text('Assign & Dispatch'),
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
          SnackBar(content: Text('Assignment error: $e'), backgroundColor: AVRColors.danger),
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

    return Scaffold(
      backgroundColor: AVRColors.backgroundLight,
      appBar: AppBar(
        title: Text(ref.tr('nursery_delivery_fleet'), style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 18, color: AVRColors.textPrimary)),
        backgroundColor: Colors.white,
        elevation: 0,
        actions: [
          if (canAssign)
            IconButton(
              icon: const Icon(Icons.assignment_ind_outlined, color: AVRColors.forestGreen),
              tooltip: 'Assign Delivery',
              onPressed: _showAssignDeliveryDialog,
            ),
          const LanguageSelectorButton(),
          IconButton(
            icon: const Icon(Icons.refresh, color: AVRColors.forestGreen),
            onPressed: _loadDeliveries,
          ),
        ],
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 720),
          child: Column(
            children: [
              Container(
                margin: const EdgeInsets.all(16),
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  gradient: AVRColors.primaryGradient,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Row(
                  children: [
                    const CircleAvatar(
                      backgroundColor: Colors.white,
                      radius: 24,
                      child: Icon(Icons.two_wheeler, color: AVRColors.forestGreen, size: 28),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            auth.isDeliveryAgent
                                ? 'Rider: ${auth.fullName.isNotEmpty ? auth.fullName : 'Delivery Partner'}'
                                : 'Fleet Dispatch Console (${auth.role?.toUpperCase() ?? 'STAFF'})',
                            style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 15),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            '${_deliveries.length} Active & Recent Deliveries',
                            style: const TextStyle(color: Colors.white70, fontSize: 12),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: _isLoading
                    ? const Center(child: CircularProgressIndicator(color: AVRColors.forestGreen))
                    : _error != null
                        ? Center(
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(_error!, textAlign: TextAlign.center),
                                const SizedBox(height: 8),
                                ElevatedButton(onPressed: _loadDeliveries, child: const Text('Retry')),
                              ],
                            ),
                          )
                        : _deliveries.isEmpty
                            ? RefreshIndicator(
                                onRefresh: _loadDeliveries,
                                child: ListView(
                                  children: const [
                                    SizedBox(height: 80),
                                    Icon(Icons.local_shipping_outlined, size: 54, color: Colors.grey),
                                    SizedBox(height: 12),
                                    Center(child: Text('No deliveries assigned yet.', style: TextStyle(fontWeight: FontWeight.w600))),
                                  ],
                                ),
                              )
                            : RefreshIndicator(
                                onRefresh: _loadDeliveries,
                                child: ListView.separated(
                                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
                                  itemCount: _deliveries.length,
                                  separatorBuilder: (_, __) => const SizedBox(height: 14),
                                  itemBuilder: (context, index) => _buildDeliveryCard(_deliveries[index]),
                                ),
                              ),
              ),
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

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.grey.shade200),
        boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.04), blurRadius: 8)],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(orderNumber, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15, color: AVRColors.forestGreen)),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: isDelivered
                      ? AVRColors.forestGreenSurface
                      : (isFailed ? Colors.red.shade50 : AVRColors.terracottaSurface),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  status.toUpperCase().replaceAll('_', ' '),
                  style: TextStyle(
                    color: isDelivered ? AVRColors.forestGreen : (isFailed ? AVRColors.danger : AVRColors.terracotta),
                    fontWeight: FontWeight.bold,
                    fontSize: 11,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(customerName.isEmpty ? 'Customer' : customerName, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14)),
          if (phone.isNotEmpty) Text(phone, style: TextStyle(fontSize: 12, color: Colors.grey.shade700)),
          const SizedBox(height: 6),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Icon(Icons.location_on_outlined, size: 16, color: Colors.grey),
              const SizedBox(width: 4),
              Expanded(child: Text(address, style: TextStyle(fontSize: 12.5, color: Colors.grey.shade700))),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            'Amount: ₹${amount.toStringAsFixed(0)} • $paymentMethod ($paymentStatus)',
            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: AVRColors.forestGreenDark),
          ),
          const Divider(height: 20),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              if (phone.isNotEmpty)
                OutlinedButton.icon(
                  icon: const Icon(Icons.phone, size: 16),
                  label: const Text('Call'),
                  onPressed: () => launchUrl(Uri.parse('tel:${phone.replaceAll(' ', '')}')),
                ),
              if (orderId.isNotEmpty)
                OutlinedButton.icon(
                  icon: const Icon(Icons.map_outlined, size: 16),
                  label: const Text('Track'),
                  onPressed: () => context.push('/deliveries/$orderId/track'),
                ),
              if (status == 'assigned')
                ElevatedButton(
                  style: ElevatedButton.styleFrom(backgroundColor: AVRColors.warning, foregroundColor: Colors.white),
                  onPressed: () => _updateStatus(deliveryId, 'picked_up'),
                  child: const Text('Mark Picked Up'),
                ),
              if (status == 'picked_up' || status == 'assigned')
                ElevatedButton(
                  style: ElevatedButton.styleFrom(backgroundColor: AVRColors.terracotta, foregroundColor: Colors.white),
                  onPressed: () => _updateStatus(deliveryId, 'in_transit'),
                  child: const Text('In Transit'),
                ),
              if (!isDelivered && !isFailed) ...[
                ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(backgroundColor: AVRColors.forestGreen, foregroundColor: Colors.white),
                  icon: const Icon(Icons.check_circle_outline, size: 16),
                  label: const Text('Delivered'),
                  onPressed: () => _markDelivered(deliveryId),
                ),
                TextButton(
                  style: TextButton.styleFrom(foregroundColor: AVRColors.danger),
                  onPressed: () => _markFailed(deliveryId),
                  child: const Text('Mark Failed'),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }
}
