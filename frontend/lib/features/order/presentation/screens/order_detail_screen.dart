import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../../core/data/avr_repositories.dart';
import '../../../../core/localization/app_strings.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/product_image_resolver.dart';
import '../../../../core/widgets/app_product_image.dart';
import '../../../../core/widgets/enterprise_components.dart';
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
      final ok = await ConfirmationDialog.show(
        context,
        title: 'Confirm Status Change',
        message: confirmMessage,
        confirmLabel: 'Proceed',
        destructive: status == 'cancelled',
      );
      if (!ok) return;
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
          SnackBar(content: Text('Order updated to $status'), backgroundColor: AVRColors.primaryGreen),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to update status: $e'), backgroundColor: AVRColors.error),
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
    final isCustomer = auth.isCustomer;
    final isStaff = auth.isOwner || auth.isManager || auth.isStaff;
    final isDesktop = MediaQuery.of(context).size.width >= 960;
    final order = _order;

    final content = _isLoading
        ? const LoadingStateWidget(message: 'Loading order details...')
        : (_error != null || order == null)
            ? ErrorStateWidget(message: _error ?? 'Order not found', onRetry: _loadOrder)
            : RefreshIndicator(
                color: AVRColors.primaryGreen,
                onRefresh: _loadOrder,
                child: SingleChildScrollView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  child: EnterprisePageContainer(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        SectionHeader(
                          title: 'Order #${order.orderNumber}',
                          subtitle: 'Branch: ${order.locationName} • Placed ${order.createdAt.split('T').first}',
                          trailing: Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: [
                              OutlinedButton.icon(
                                onPressed: () => context.pop(),
                                icon: const Icon(Icons.arrow_back_rounded, size: 17),
                                label: const Text('Back'),
                              ),
                              OutlinedButton.icon(
                                onPressed: () => InvoiceDownloadHelper.downloadAndOpenInvoice(
                                  context,
                                  apiClient: ref.read(apiClientProvider),
                                  orderId: order.id,
                                  orderNumber: order.orderNumber,
                                ),
                                icon: const Icon(Icons.picture_as_pdf_outlined, size: 17, color: AVRColors.terracotta),
                                label: Text(ref.tr('download_invoice')),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 18),

                        if (isDesktop)
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Expanded(flex: 6, child: _buildLeftColumn(order)),
                              const SizedBox(width: 16),
                              Expanded(flex: 4, child: _buildRightColumn(order, isStaff)),
                            ],
                          )
                        else ...[
                          _buildRightColumn(order, isStaff),
                          const SizedBox(height: 16),
                          _buildLeftColumn(order),
                        ],
                        const SizedBox(height: 32),
                      ],
                    ),
                  ),
                ),
              );

    if (isCustomer) {
      return Scaffold(
        backgroundColor: Theme.of(context).scaffoldBackgroundColor,
        appBar: AppBar(title: Text(order != null ? 'Order #${order.orderNumber}' : 'Order Details')),
        body: content,
      );
    }

    return content;
  }

  Widget _buildLeftColumn(OrderRecord order) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (order.status != 'cancelled') ...[
          Card(
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Fulfillment Timeline', style: AVRTextStyles.titleMedium),
                  const SizedBox(height: 14),
                  _buildTimelineStep('Order Placed', 'Recorded & stock reserved', _statusStage(order.status) >= 0),
                  _buildTimelineStep('Order Confirmed', 'Verified by nursery team', _statusStage(order.status) >= 1),
                  _buildTimelineStep('Greenhouse Packing', 'Saplings inspected & packed', _statusStage(order.status) >= 2),
                  _buildTimelineStep('Dispatched', 'Handed over to delivery agent', _statusStage(order.status) >= 3),
                  _buildTimelineStep('Delivered', 'Completed & invoice finalized', _statusStage(order.status) >= 4, isLast: true),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
        ],
        Card(
          child: Padding(
            padding: const EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Ordered Items (${order.items.length})', style: AVRTextStyles.titleMedium),
                const SizedBox(height: 12),
                if (order.items.isEmpty)
                  const Text('No line items available.', style: TextStyle(color: AVRColors.enterpriseTextSecondary))
                else
                  ...order.items.map((i) {
                    final qty = int.tryParse(i['quantity']?.toString() ?? '1') ?? 1;
                    final price = double.tryParse((i['unit_price'] ?? i['unitPrice'] ?? 0).toString()) ?? 0;
                    final name = (i['common_name'] ?? 'Plant').toString();
                    final resolved = ProductImageResolver.resolve(
                      images: i['images'] is List ? List<String>.from(i['images']) : const [],
                      sku: (i['sku'] ?? '').toString(),
                      commonName: name,
                      crop: (i['crop'] ?? name).toString(),
                      variety: (i['variety'] ?? '').toString(),
                    );
                    return ListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      leading: AppProductImage.thumbnail(
                        imagePath: resolved.imagePath,
                        cropName: name,
                        size: 38,
                      ),
                      title: Text(name, style: AVRTextStyles.titleSmall),
                      subtitle: Text('$qty units × ₹${price.toStringAsFixed(2)}'),
                      trailing: Text('₹${(price * qty).toStringAsFixed(2)}', style: AVRTextStyles.titleSmall),
                    );
                  }),
                const Divider(height: 22),
                _buildFeeRow(ref.tr('subtotal'), '₹${order.subtotal.toStringAsFixed(2)}'),
                const SizedBox(height: 6),
                _buildFeeRow('CGST', '₹${(order.taxAmount / 2).toStringAsFixed(2)}'),
                const SizedBox(height: 6),
                _buildFeeRow('SGST', '₹${(order.taxAmount / 2).toStringAsFixed(2)}'),
                const Divider(height: 20),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text('${ref.tr('total')}:', style: AVRTextStyles.titleMedium),
                    Text(
                      '₹${order.totalAmount.toStringAsFixed(2)}',
                      style: AVRTextStyles.titleLarge.copyWith(color: AVRColors.primaryGreen),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildRightColumn(OrderRecord order, bool isStaff) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text('Order Summary', style: AVRTextStyles.titleMedium),
                    StatusBadge(status: order.status),
                  ],
                ),
                const Divider(height: 20),
                _buildFeeRow('Customer', order.customerName ?? 'Nursery Customer'),
                const SizedBox(height: 6),
                _buildFeeRow('Branch', order.locationName),
                const SizedBox(height: 6),
                _buildFeeRow('Payment Status', order.paymentStatus.toUpperCase()),
                const SizedBox(height: 16),
                PrimaryButton(
                  label: ref.tr('live_tracking_title'),
                  icon: Icons.map_outlined,
                  fullWidth: true,
                  onPressed: () => context.push('/deliveries/${order.id}/track'),
                ),
              ],
            ),
          ),
        ),
        if (isStaff && order.status != 'delivered' && order.status != 'cancelled') ...[
          const SizedBox(height: 14),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Staff Operations', style: AVRTextStyles.titleMedium),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      if (order.status == 'pending_payment')
                        PrimaryButton(
                          label: 'Confirm Order',
                          isLoading: _isUpdating,
                          onPressed: () => _updateOrderStatus('confirmed'),
                        ),
                      if (order.status == 'confirmed')
                        PrimaryButton(
                          label: 'Mark Packed',
                          isLoading: _isUpdating,
                          onPressed: () => _updateOrderStatus('packed'),
                        ),
                      if (order.status == 'packed' || order.status == 'confirmed')
                        PrimaryButton(
                          label: 'Mark Dispatched',
                          isLoading: _isUpdating,
                          onPressed: () => _updateOrderStatus('dispatched'),
                        ),
                      if (order.status == 'dispatched')
                        PrimaryButton(
                          label: 'Mark Delivered',
                          backgroundColor: AVRColors.success,
                          isLoading: _isUpdating,
                          onPressed: () => _updateOrderStatus('delivered'),
                        ),
                      OutlinedButton(
                        style: OutlinedButton.styleFrom(foregroundColor: AVRColors.error),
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
                ],
              ),
            ),
          ),
        ],
        if (!isStaff && (order.status == 'pending_payment' || order.status == 'confirmed')) ...[
          const SizedBox(height: 14),
          OutlinedButton.icon(
            style: OutlinedButton.styleFrom(
              foregroundColor: AVRColors.error,
              side: const BorderSide(color: AVRColors.error),
              padding: const EdgeInsets.symmetric(vertical: 13),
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
        ],
      ],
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
              decoration: BoxDecoration(
                color: isCompleted ? AVRColors.success : AVRColors.enterpriseBorder,
                shape: BoxShape.circle,
              ),
              child: Icon(isCompleted ? Icons.check : Icons.circle, size: 12, color: Colors.white),
            ),
            if (!isLast)
              Container(
                width: 2,
                height: 28,
                color: isCompleted ? AVRColors.success : AVRColors.enterpriseBorder,
              ),
          ],
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: AVRTextStyles.titleSmall),
              Text(subtitle, style: AVRTextStyles.bodySmall.copyWith(color: AVRColors.enterpriseTextSecondary)),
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
        Text(label, style: AVRTextStyles.bodySmall.copyWith(color: AVRColors.enterpriseTextSecondary)),
        Text(value, style: AVRTextStyles.titleSmall),
      ],
    );
  }
}
