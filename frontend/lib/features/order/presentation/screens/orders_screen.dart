import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../../core/localization/app_strings.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/enterprise_components.dart';
import '../../../../core/widgets/invoice_download_helper.dart';
import '../../../auth/data/providers/auth_provider.dart';
import '../../data/providers/order_provider.dart';

class OrdersScreen extends ConsumerStatefulWidget {
  const OrdersScreen({super.key});

  @override
  ConsumerState<OrdersScreen> createState() => _OrdersScreenState();
}

class _OrdersScreenState extends ConsumerState<OrdersScreen> {
  String _statusFilter = 'all';
  final _searchCtrl = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ordersAsync = ref.watch(ordersListProvider);
    final authState = ref.watch(authStateProvider);
    final isCustomer = authState.isCustomer;
    final isOwnerOrStaff = authState.isOwner || authState.isManager || authState.isStaff;

    final body = RefreshIndicator(
      color: AVRColors.primaryGreen,
      onRefresh: () async => ref.refresh(ordersListProvider),
      child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        child: EnterprisePageContainer(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SectionHeader(
                title: isOwnerOrStaff ? ref.tr('nursery_commercial_orders') : ref.tr('my_plant_orders'),
                subtitle: 'Track order lifecycle, dispatch status & GST tax invoices',
                trailing: OutlinedButton.icon(
                  onPressed: () => ref.refresh(ordersListProvider),
                  icon: const Icon(Icons.refresh_rounded, size: 17),
                  label: Text(ref.tr('refresh')),
                ),
              ),
              const SizedBox(height: 14),

              Card(
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    children: [
                      SearchField(
                        controller: _searchCtrl,
                        hint: 'Search by order #, customer, or nursery branch...',
                        onChanged: (v) => setState(() => _query = v.trim().toLowerCase()),
                        onClear: () => setState(() => _query = ''),
                      ),
                      const SizedBox(height: 12),
                      FilterBar<String>(
                        selected: _statusFilter,
                        options: const [
                          FilterOption(value: 'all', label: 'All'),
                          FilterOption(value: 'pending_payment', label: 'Pending Payment'),
                          FilterOption(value: 'confirmed', label: 'Confirmed'),
                          FilterOption(value: 'packed', label: 'Packed'),
                          FilterOption(value: 'dispatched', label: 'Dispatched'),
                          FilterOption(value: 'delivered', label: 'Delivered'),
                          FilterOption(value: 'cancelled', label: 'Cancelled'),
                        ],
                        onSelected: (v) => setState(() => _statusFilter = v),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),

              ordersAsync.when(
                loading: () => const Padding(
                  padding: EdgeInsets.all(40),
                  child: LoadingStateWidget(message: 'Loading orders...'),
                ),
                error: (err, _) => ErrorStateWidget(
                  message: 'Failed to load orders: $err',
                  onRetry: () => ref.refresh(ordersListProvider),
                ),
                data: (allOrders) {
                  final orders = allOrders.where((o) {
                    if (_statusFilter != 'all' && o.status.toLowerCase() != _statusFilter) return false;
                    if (_query.isNotEmpty) {
                      final hay = '${o.orderNumber} ${o.customerName ?? ''} ${o.locationName}'.toLowerCase();
                      if (!hay.contains(_query)) return false;
                    }
                    return true;
                  }).toList();

                  return DataTableWidget<OrderRecord>(
                    items: orders,
                    emptyIcon: Icons.receipt_long_outlined,
                    emptyTitle: isOwnerOrStaff ? ref.tr('nursery_commercial_orders') : ref.tr('no_orders_yet'),
                    emptySubtitle: _statusFilter == 'all' && _query.isEmpty
                        ? (isOwnerOrStaff
                            ? 'Commercial orders placed by customers will appear here with dispatch & invoice actions.'
                            : 'Your plant nursery orders and digital GST invoices will appear here.')
                        : 'No orders match the current search or filter.',
                    onRowTap: (order) => context.push('/orders/${order.id}'),
                    columns: [
                      EnterpriseColumn<OrderRecord>(
                        label: 'ORDER #',
                        cellBuilder: (o) => Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Text(o.orderNumber, style: AVRTextStyles.titleSmall.copyWith(color: AVRColors.primaryGreen)),
                            Text(
                              o.createdAt.split('T').first,
                              style: AVRTextStyles.bodySmall.copyWith(color: AVRColors.enterpriseTextSecondary),
                            ),
                          ],
                        ),
                      ),
                      EnterpriseColumn<OrderRecord>(
                        label: 'CUSTOMER / BRANCH',
                        cellBuilder: (o) => Text(o.customerName ?? o.locationName, overflow: TextOverflow.ellipsis),
                      ),
                      EnterpriseColumn<OrderRecord>(
                        label: 'ITEMS',
                        numeric: true,
                        cellBuilder: (o) => Text('${o.items.length}'),
                      ),
                      EnterpriseColumn<OrderRecord>(
                        label: 'STATUS',
                        cellBuilder: (o) => StatusBadge(status: o.status),
                      ),
                      EnterpriseColumn<OrderRecord>(
                        label: 'TOTAL',
                        numeric: true,
                        cellBuilder: (o) => Text('₹${o.totalAmount.toStringAsFixed(2)}', style: AVRTextStyles.titleSmall),
                      ),
                      EnterpriseColumn<OrderRecord>(
                        label: 'ACTIONS',
                        cellBuilder: (o) => Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            IconButton(
                              icon: const Icon(Icons.visibility_outlined, size: 18),
                              tooltip: 'View Details',
                              onPressed: () => context.push('/orders/${o.id}'),
                            ),
                            IconButton(
                              icon: const Icon(Icons.picture_as_pdf_outlined, size: 18, color: AVRColors.terracotta),
                              tooltip: ref.tr('invoice_pdf'),
                              onPressed: () => InvoiceDownloadHelper.downloadAndOpenInvoice(
                                context,
                                apiClient: ref.read(apiClientProvider),
                                orderId: o.id,
                                orderNumber: o.orderNumber,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                    mobileCardBuilder: (context, order) => _buildOrderCard(context, order),
                  );
                },
              ),
              const SizedBox(height: 32),
            ],
          ),
        ),
      ),
    );

    if (isCustomer) {
      return Scaffold(
        backgroundColor: Theme.of(context).scaffoldBackgroundColor,
        appBar: AppBar(
          title: Text(ref.tr('my_plant_orders'), style: AVRTextStyles.titleMedium),
        ),
        body: body,
      );
    }

    return body;
  }

  Widget _buildOrderCard(BuildContext context, OrderRecord order) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(order.orderNumber, style: AVRTextStyles.titleSmall),
                      Text(
                        order.customerName ?? order.locationName,
                        style: AVRTextStyles.bodySmall.copyWith(color: AVRColors.enterpriseTextSecondary),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
                StatusBadge(status: order.status),
              ],
            ),
            const Divider(height: 18),
            ...order.items.take(3).map(
                  (item) => Padding(
                    padding: const EdgeInsets.symmetric(vertical: 2),
                    child: Row(
                      children: [
                        const Icon(Icons.eco_outlined, size: 14, color: AVRColors.primaryGreen),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            '${item['quantity']}x ${item['common_name'] ?? 'Plant'}',
                            style: AVRTextStyles.bodySmall,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        Text('₹${item['unit_price'] ?? ''}', style: AVRTextStyles.bodySmall),
                      ],
                    ),
                  ),
                ),
            const Divider(height: 18),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  '₹${order.totalAmount.toStringAsFixed(2)}',
                  style: AVRTextStyles.titleMedium.copyWith(color: AVRColors.primaryGreen),
                ),
                Wrap(
                  spacing: 4,
                  children: [
                    TextButton.icon(
                      onPressed: () => context.push('/orders/${order.id}'),
                      icon: const Icon(Icons.local_shipping_outlined, size: 16),
                      label: Text(ref.tr('track_order')),
                    ),
                    TextButton.icon(
                      onPressed: () => InvoiceDownloadHelper.downloadAndOpenInvoice(
                        context,
                        apiClient: ref.read(apiClientProvider),
                        orderId: order.id,
                        orderNumber: order.orderNumber,
                      ),
                      icon: const Icon(Icons.download_outlined, size: 16, color: AVRColors.terracotta),
                      label: Text(ref.tr('invoice_pdf'), style: const TextStyle(color: AVRColors.terracotta)),
                    ),
                  ],
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
