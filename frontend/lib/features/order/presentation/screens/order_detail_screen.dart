import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../../core/data/avr_repositories.dart';
import '../../../../core/localization/app_strings.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/invoice_download_helper.dart';
import '../../../auth/data/providers/auth_provider.dart';
import '../../data/providers/order_provider.dart';

class OrderDetailScreen extends ConsumerStatefulWidget {
  final String orderId;

  const OrderDetailScreen({super.key, required this.orderId});

  @override
  ConsumerState<OrderDetailScreen> createState() => _OrderDetailScreenState();
}

class _OrderDetailScreenState extends ConsumerState<OrderDetailScreen> {
  bool _isLoading = true;
  bool _isUpdating = false;
  String? _error;
  OrderRecord? _order;

  @override
  void initState() {
    super.initState();
    Future.microtask(_loadOrder);
  }

  Future<void> _loadOrder() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });
    try {
      final json = await ref.read(orderRepositoryProvider).order(widget.orderId);
      if (!mounted) return;
      setState(() {
        _order = OrderRecord.fromJson(json);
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

  Future<void> _updateOrderStatus(String status, {String? confirmMessage}) async {
    if (confirmMessage != null) {
      final ok = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text('Confirm: ${status.toUpperCase()}'),
          content: Text(confirmMessage),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('No')),
            ElevatedButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Yes')),
          ],
        ),
      );
      if (ok != true) return;
    }

    setState(() => _isUpdating = true);
    try {
      await ref.read(orderRepositoryProvider).updateStatus(widget.orderId, status);
      ref.invalidate(ordersListProvider);
      ref.invalidate(inventoryProvider);
      ref.invalidate(reportDashboardProvider);
      await _loadOrder();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Order updated to $status'), backgroundColor: AVRColors.forestGreen),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to update status: $e'), backgroundColor: AVRColors.danger),
        );
      }
    } finally {
      if (mounted) setState(() => _isUpdating = false);
    }
  }

  int _statusStage(String status) {
    switch (status.toLowerCase()) {
      case 'pending_payment':
        return 0;
      case 'confirmed':
        return 1;
      case 'packed':
        return 2;
      case 'dispatched':
        return 3;
      case 'delivered':
        return 4;
      default:
        return -1;
    }
  }

  @override
  Widget build(BuildContext context) {
    ref.watch(appLanguageProvider);
    final auth = ref.watch(authStateProvider);
    final isStaff = auth.isOwner || auth.isManager || auth.isStaff;
    final order = _order;

    return Scaffold(
      backgroundColor: AVRColors.backgroundLight,
      appBar: AppBar(
        title: Text(
          order != null ? 'Order #${order.orderNumber}' : 'Order Details',
          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 17, color: AVRColors.textPrimary),
        ),
        backgroundColor: Colors.white,
        elevation: 0,
        actions: [
          if (order != null)
            IconButton(
              icon: const Icon(Icons.picture_as_pdf, color: AVRColors.terracotta),
              tooltip: ref.tr('download_invoice'),
              onPressed: () => InvoiceDownloadHelper.downloadAndOpenInvoice(
                context,
                apiClient: ref.read(apiClientProvider),
                orderId: order.id,
                orderNumber: order.orderNumber,
              ),
            ),
          IconButton(
            icon: const Icon(Icons.refresh, color: AVRColors.forestGreen),
            onPressed: _loadOrder,
          ),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator(color: AVRColors.forestGreen))
          : (_error != null || order == null)
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.error_outline, size: 42, color: AVRColors.danger),
                        const SizedBox(height: 8),
                        Text(_error ?? 'Order not found', textAlign: TextAlign.center),
                        const SizedBox(height: 12),
                        ElevatedButton(onPressed: _loadOrder, child: const Text('Retry')),
                      ],
                    ),
                  ),
                )
              : Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 680),
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Container(
                            padding: const EdgeInsets.all(18),
                            decoration: BoxDecoration(
                              gradient: order.status == 'cancelled' ? AVRColors.terracottaGradient : AVRColors.primaryGradient,
                              borderRadius: BorderRadius.circular(16),
                            ),
                            child: Row(
                              children: [
                                Container(
                                  padding: const EdgeInsets.all(10),
                                  decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.2), shape: BoxShape.circle),
                                  child: Icon(
                                    order.status == 'cancelled' ? Icons.cancel_outlined : Icons.local_shipping,
                                    color: Colors.white,
                                    size: 28,
                                  ),
                                ),
                                const SizedBox(width: 14),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        '${ref.tr('status_label')}: ${order.status.toUpperCase().replaceAll('_', ' ')}',
                                        style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 16),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        'Branch: ${order.locationName}',
                                        style: const TextStyle(color: Colors.white70, fontSize: 12),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 20),

                          if (order.status != 'cancelled') ...[
                            const Text('Fulfillment Timeline', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                            const SizedBox(height: 10),
                            Container(
                              padding: const EdgeInsets.all(16),
                              decoration: BoxDecoration(
                                color: Colors.white,
                                borderRadius: BorderRadius.circular(16),
                                border: Border.all(color: Colors.grey.shade200),
                              ),
                              child: Column(
                                children: [
                                  _buildTimelineStep('Order Placed', 'Recorded & stock reserved', _statusStage(order.status) >= 0),
                                  _buildTimelineStep('Order Confirmed', 'Verified by nursery', _statusStage(order.status) >= 1),
                                  _buildTimelineStep('Greenhouse Packing', 'Saplings inspected & packed', _statusStage(order.status) >= 2),
                                  _buildTimelineStep('Dispatched', 'Handed over for delivery', _statusStage(order.status) >= 3),
                                  _buildTimelineStep('Delivered', 'Completed & invoice finalized', _statusStage(order.status) >= 4, isLast: true),
                                ],
                              ),
                            ),
                            const SizedBox(height: 20),
                          ],

                          const Text('Ordered Items', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                          const SizedBox(height: 10),
                          Container(
                            padding: const EdgeInsets.all(16),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(color: Colors.grey.shade200),
                            ),
                            child: Column(
                              children: [
                                if (order.items.isEmpty)
                                  const Text('No line items available.', style: TextStyle(color: Colors.grey))
                                else
                                  ...order.items.map((i) {
                                    final qty = int.tryParse(i['quantity']?.toString() ?? '1') ?? 1;
                                    final price = double.tryParse((i['unit_price'] ?? i['unitPrice'] ?? 0).toString()) ?? 0;
                                    return Padding(
                                      padding: const EdgeInsets.symmetric(vertical: 6),
                                      child: Row(
                                        children: [
                                          const Icon(Icons.spa, size: 14, color: AVRColors.forestGreen),
                                          const SizedBox(width: 8),
                                          Expanded(
                                            child: Text(
                                              '${qty}x ${i['common_name'] ?? 'Plant'}',
                                              style: const TextStyle(fontWeight: FontWeight.w500, fontSize: 13),
                                            ),
                                          ),
                                          Text('₹${(price * qty).toStringAsFixed(2)}', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                                        ],
                                      ),
                                    );
                                  }),
                                const Divider(height: 24),
                                _buildFeeRow(ref.tr('subtotal'), '₹${order.subtotal.toStringAsFixed(2)}'),
                                const SizedBox(height: 4),
                                _buildFeeRow('CGST', '₹${(order.taxAmount / 2).toStringAsFixed(2)}'),
                                const SizedBox(height: 4),
                                _buildFeeRow('SGST', '₹${(order.taxAmount / 2).toStringAsFixed(2)}'),
                                const Divider(height: 24),
                                Row(
                                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                  children: [
                                    Text('${ref.tr('total')}:', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
                                    Text(
                                      '₹${order.totalAmount.toStringAsFixed(2)}',
                                      style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 18, color: AVRColors.forestGreen),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 20),

                          if (isStaff && order.status != 'delivered' && order.status != 'cancelled') ...[
                            const Text('Nursery Staff Actions', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
                            const SizedBox(height: 8),
                            Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              children: [
                                if (order.status == 'pending_payment')
                                  ElevatedButton(
                                    onPressed: _isUpdating ? null : () => _updateOrderStatus('confirmed'),
                                    child: const Text('Confirm Order'),
                                  ),
                                if (order.status == 'confirmed')
                                  ElevatedButton(
                                    onPressed: _isUpdating ? null : () => _updateOrderStatus('packed'),
                                    child: const Text('Mark Packed'),
                                  ),
                                if (order.status == 'packed' || order.status == 'confirmed')
                                  ElevatedButton(
                                    onPressed: _isUpdating ? null : () => _updateOrderStatus('dispatched'),
                                    child: const Text('Mark Dispatched'),
                                  ),
                                if (order.status == 'dispatched')
                                  ElevatedButton(
                                    style: ElevatedButton.styleFrom(backgroundColor: AVRColors.success, foregroundColor: Colors.white),
                                    onPressed: _isUpdating ? null : () => _updateOrderStatus('delivered'),
                                    child: const Text('Mark Delivered'),
                                  ),
                                TextButton(
                                  style: TextButton.styleFrom(foregroundColor: AVRColors.danger),
                                  onPressed: _isUpdating
                                      ? null
                                      : () => _updateOrderStatus(
                                            'cancelled',
                                            confirmMessage: 'Cancel order #${order.orderNumber} and release reserved stock?',
                                          ),
                                  child: const Text('Cancel Order'),
                                ),
                              ],
                            ),
                            const SizedBox(height: 16),
                          ],

                          if (!isStaff && (order.status == 'pending_payment' || order.status == 'confirmed')) ...[
                            SizedBox(
                              width: double.infinity,
                              child: OutlinedButton.icon(
                                style: OutlinedButton.styleFrom(
                                  foregroundColor: AVRColors.danger,
                                  side: const BorderSide(color: AVRColors.danger),
                                  padding: const EdgeInsets.symmetric(vertical: 12),
                                ),
                                icon: const Icon(Icons.cancel_outlined),
                                label: const Text('Cancel Order'),
                                onPressed: _isUpdating
                                    ? null
                                    : () => _updateOrderStatus(
                                          'cancelled',
                                          confirmMessage: 'Are you sure you want to cancel order #${order.orderNumber}?',
                                        ),
                              ),
                            ),
                            const SizedBox(height: 12),
                          ],

                          SizedBox(
                            width: double.infinity,
                            child: ElevatedButton.icon(
                              style: ElevatedButton.styleFrom(
                                backgroundColor: AVRColors.forestGreen,
                                foregroundColor: Colors.white,
                                padding: const EdgeInsets.symmetric(vertical: 14),
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                                elevation: 0,
                              ),
                              onPressed: () => context.push('/deliveries/${order.id}/track'),
                              icon: const Icon(Icons.map_outlined),
                              label: Text(ref.tr('live_tracking_title'), style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
                            ),
                          ),
                          const SizedBox(height: 32),
                        ],
                      ),
                    ),
                  ),
                ),
    );
  }

  Widget _buildTimelineStep(String title, String subtitle, bool isCompleted, {bool isLast = false}) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Column(
          children: [
            Container(
              width: 22,
              height: 22,
              decoration: BoxDecoration(color: isCompleted ? AVRColors.success : Colors.grey.shade300, shape: BoxShape.circle),
              child: Icon(isCompleted ? Icons.check : Icons.circle, size: 12, color: Colors.white),
            ),
            if (!isLast) Container(width: 2, height: 30, color: isCompleted ? AVRColors.success : Colors.grey.shade300),
          ],
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13.5, color: isCompleted ? AVRColors.textPrimary : Colors.grey.shade600),
              ),
              Text(subtitle, style: TextStyle(fontSize: 11.5, color: Colors.grey.shade600)),
              const SizedBox(height: 10),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildFeeRow(String label, String value) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(label, style: TextStyle(color: Colors.grey.shade700, fontSize: 13)),
        Text(value, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
      ],
    );
  }
}
