import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/data/avr_repositories.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/enterprise_components.dart';
import '../../../../core/widgets/invoice_download_helper.dart';
import '../../../auth/data/providers/auth_provider.dart';

class BillingScreen extends ConsumerStatefulWidget {
  const BillingScreen({super.key});

  @override
  ConsumerState<BillingScreen> createState() => _BillingScreenState();
}

class _BillingScreenState extends ConsumerState<BillingScreen> {
  bool _isLoading = true;
  String? _error;
  final _searchCtrl = TextEditingController();
  String _query = '';
  List<Map<String, dynamic>> _payments = [];
  List<Map<String, dynamic>> _invoices = [];
  List<Map<String, dynamic>> _orders = [];

  @override
  void initState() {
    super.initState();
    Future.microtask(_loadBilling);
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadBilling() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });
    try {
      final mgmt = ref.read(managementRepositoryProvider);
      final orderRepo = ref.read(orderRepositoryProvider);
      final results = await Future.wait([
        mgmt.payments(),
        mgmt.invoices(),
        orderRepo.orders(limit: 50),
      ]);
      if (!mounted) return;
      setState(() {
        _payments = results[0];
        _invoices = results[1];
        _orders = results[2];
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

  void _showInvoiceDetailDialog(Map<String, dynamic> inv) {
    final cust = '${inv['first_name'] ?? ''} ${inv['last_name'] ?? ''}'.trim();
    final gst = inv['gst_breakdown'] is Map ? Map<String, dynamic>.from(inv['gst_breakdown']) : {};
    final cgst = double.tryParse((gst['cgst'] ?? 0).toString()) ?? 0;
    final sgst = double.tryParse((gst['sgst'] ?? 0).toString()) ?? 0;
    final rate = gst['rate'] ?? 18;
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Tax Invoice • ${inv['invoice_number'] ?? 'INV'}', style: AVRTextStyles.titleMedium),
        content: SizedBox(
          width: 440,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _kv('Order Number', '#${inv['order_number'] ?? ''}'),
              _kv('Customer', cust.isEmpty ? 'Nursery Customer' : cust),
              _kv('Nursery GSTIN', (inv['gstin'] ?? 'Registered Nursery').toString()),
              _kv('Tax Rate', '$rate% GST'),
              _kv('CGST', '₹${cgst.toStringAsFixed(2)}'),
              _kv('SGST', '₹${sgst.toStringAsFixed(2)}'),
              const Divider(height: 18),
              _kv('Grand Total', '₹${inv['total_amount'] ?? 0}', bold: true),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Close')),
          PrimaryButton(
            label: 'Download PDF',
            icon: Icons.picture_as_pdf_outlined,
            onPressed: () {
              Navigator.pop(ctx);
              InvoiceDownloadHelper.downloadAndOpenInvoice(
                context,
                apiClient: ref.read(apiClientProvider),
                orderId: inv['order_id'].toString(),
                orderNumber: (inv['order_number'] ?? inv['invoice_number']).toString(),
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _kv(String label, String val, {bool bold = false}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: AVRTextStyles.bodySmall.copyWith(color: AVRColors.enterpriseTextSecondary)),
          Text(val, style: bold ? AVRTextStyles.titleMedium.copyWith(color: AVRColors.primaryGreen) : AVRTextStyles.titleSmall),
        ],
      ),
    );
  }

  Future<void> _showRecordPaymentDialog() async {
    final unpaid = _orders.where((o) => o['status'] != 'cancelled' && o['payment_status'] != 'paid').toList();
    if (unpaid.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('No pending unpaid orders found.')),
      );
      return;
    }

    String orderId = unpaid.first['id'].toString();
    String method = 'cash';
    final amountCtrl = TextEditingController(text: unpaid.first['total_amount']?.toString() ?? '0');
    final formKey = GlobalKey<FormState>();

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: const Text('Record Order Payment'),
          content: SizedBox(
            width: 420,
            child: Form(
              key: formKey,
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    DropdownButtonFormField<String>(
                      value: orderId,
                      isExpanded: true,
                      decoration: const InputDecoration(labelText: 'Order'),
                      items: unpaid
                          .map((o) => DropdownMenuItem(
                                value: o['id'].toString(),
                                child: Text('${o['order_number']} (₹${o['total_amount']})', overflow: TextOverflow.ellipsis),
                              ))
                          .toList(),
                      onChanged: (v) {
                        if (v == null) return;
                        final match = unpaid.firstWhere((o) => o['id'].toString() == v);
                        setDialogState(() {
                          orderId = v;
                          amountCtrl.text = match['total_amount']?.toString() ?? '0';
                        });
                      },
                    ),
                    const SizedBox(height: 10),
                    DropdownButtonFormField<String>(
                      value: method,
                      decoration: const InputDecoration(labelText: 'Payment Method'),
                      items: const [
                        DropdownMenuItem(value: 'cash', child: Text('Cash / Counter')),
                        DropdownMenuItem(value: 'upi', child: Text('UPI')),
                        DropdownMenuItem(value: 'card', child: Text('Card / POS')),
                        DropdownMenuItem(value: 'net_banking', child: Text('Net Banking / NEFT')),
                      ],
                      onChanged: (v) => setDialogState(() => method = v ?? 'cash'),
                    ),
                    const SizedBox(height: 10),
                    CustomTextField(
                      controller: amountCtrl,
                      label: 'Amount (₹) *',
                      keyboardType: TextInputType.number,
                      validator: (v) => (double.tryParse(v ?? '') ?? 0) <= 0 ? 'Positive amount' : null,
                    ),
                  ],
                ),
              ),
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
            PrimaryButton(
              label: 'Confirm & Generate Invoice',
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
        await ref.read(managementRepositoryProvider).recordPayment({
          'orderId': orderId,
          'method': method,
          'amount': double.parse(amountCtrl.text.trim()),
          'status': 'success',
          'idempotencyKey': 'pay_${orderId}_${DateTime.now().millisecondsSinceEpoch}',
        });
        await _loadBilling();
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Payment recorded & GST invoice generated'), backgroundColor: AVRColors.primaryGreen),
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
    amountCtrl.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final totalInvoiceValue = _invoices.fold<double>(
      0.0,
      (s, i) => s + (double.tryParse((i['total_amount'] ?? 0).toString()) ?? 0.0),
    );
    final settledCount = _payments.where((p) => p['status'] == 'success').length;
    final filteredInvoices = _invoices.where((inv) {
      if (_query.isEmpty) return true;
      final hay = '${inv['invoice_number']} ${inv['order_number']} ${inv['first_name']} ${inv['last_name']}'.toLowerCase();
      return hay.contains(_query);
    }).toList();

    return DefaultTabController(
      length: 2,
      child: Column(
        children: [
          Container(
            color: Theme.of(context).colorScheme.surface,
            padding: const EdgeInsets.fromLTRB(20, 14, 20, 0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SectionHeader(
                  title: 'Billing, Payments & GST Invoices',
                  subtitle: 'Automated GST invoice ledger, counter payments & PDF downloads',
                  trailing: Wrap(
                    spacing: 8,
                    children: [
                      OutlinedButton.icon(
                        onPressed: _loadBilling,
                        icon: const Icon(Icons.refresh_rounded, size: 17),
                        label: const Text('Refresh'),
                      ),
                      PrimaryButton(
                        label: 'Record Payment',
                        icon: Icons.payments_outlined,
                        onPressed: _showRecordPaymentDialog,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 8),
                TabBar(
                  tabs: [
                    Tab(text: 'GST Invoices (${_invoices.length})'),
                    Tab(text: 'Transactions (${_payments.length})'),
                  ],
                ),
              ],
            ),
          ),
          Expanded(
            child: _isLoading
                ? const LoadingStateWidget(message: 'Loading billing & invoices...')
                : _error != null
                    ? ErrorStateWidget(message: _error!, onRetry: _loadBilling)
                    : TabBarView(
                        children: [
                          // 1. Invoices
                          SingleChildScrollView(
                            child: EnterprisePageContainer(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  LayoutBuilder(
                                    builder: (ctx, c) => GridView.count(
                                      shrinkWrap: true,
                                      physics: const NeverScrollableScrollPhysics(),
                                      crossAxisCount: c.maxWidth >= 720 ? 3 : 1,
                                      crossAxisSpacing: 12,
                                      mainAxisSpacing: 12,
                                      childAspectRatio: c.maxWidth >= 720 ? 2.2 : 2.7,
                                      children: [
                                        DashboardStatCard(title: 'Generated Invoices', value: '${_invoices.length}', icon: Icons.receipt_outlined),
                                        DashboardStatCard(
                                          title: 'Billed Volume',
                                          value: '₹${totalInvoiceValue.toStringAsFixed(0)}',
                                          icon: Icons.currency_rupee_rounded,
                                          accentColor: AVRColors.success,
                                        ),
                                        DashboardStatCard(
                                          title: 'Settled Payments',
                                          value: '$settledCount',
                                          icon: Icons.verified_outlined,
                                          accentColor: AVRColors.terracotta,
                                        ),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(height: 14),
                                  SearchField(
                                    controller: _searchCtrl,
                                    hint: 'Filter invoices by invoice #, order #, or customer...',
                                    onChanged: (v) => setState(() => _query = v.trim().toLowerCase()),
                                    onClear: () => setState(() => _query = ''),
                                  ),
                                  const SizedBox(height: 14),
                                  DataTableWidget<Map<String, dynamic>>(
                                    items: filteredInvoices,
                                    emptyIcon: Icons.picture_as_pdf_outlined,
                                    emptyTitle: 'No GST invoices generated',
                                    emptySubtitle: 'Invoices generate automatically when orders are paid or confirmed.',
                                    onRowTap: _showInvoiceDetailDialog,
                                    columns: [
                                      EnterpriseColumn<Map<String, dynamic>>(
                                        label: 'INVOICE #',
                                        cellBuilder: (inv) => Text(inv['invoice_number']?.toString() ?? 'INV', style: AVRTextStyles.titleSmall),
                                      ),
                                      EnterpriseColumn<Map<String, dynamic>>(
                                        label: 'ORDER / CUSTOMER',
                                        cellBuilder: (inv) {
                                          final cust = '${inv['first_name'] ?? ''} ${inv['last_name'] ?? ''}'.trim();
                                          return Text('#${inv['order_number'] ?? ''}\n$cust');
                                        },
                                      ),
                                      EnterpriseColumn<Map<String, dynamic>>(
                                        label: 'GST TAX',
                                        numeric: true,
                                        cellBuilder: (inv) {
                                          final gst = inv['gst_breakdown'] is Map ? Map<String, dynamic>.from(inv['gst_breakdown']) : {};
                                          final tax = (double.tryParse((gst['cgst'] ?? 0).toString()) ?? 0) +
                                              (double.tryParse((gst['sgst'] ?? 0).toString()) ?? 0);
                                          return Text('₹${tax.toStringAsFixed(2)}');
                                        },
                                      ),
                                      EnterpriseColumn<Map<String, dynamic>>(
                                        label: 'TOTAL',
                                        numeric: true,
                                        cellBuilder: (inv) => Text('₹${inv['total_amount'] ?? 0}', style: AVRTextStyles.titleSmall),
                                      ),
                                      EnterpriseColumn<Map<String, dynamic>>(
                                        label: 'PDF',
                                        cellBuilder: (inv) => Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            IconButton(
                                              icon: const Icon(Icons.visibility_outlined, size: 18),
                                              onPressed: () => _showInvoiceDetailDialog(inv),
                                            ),
                                            IconButton(
                                              icon: const Icon(Icons.download_for_offline_outlined, size: 19, color: AVRColors.primaryGreen),
                                              onPressed: () => InvoiceDownloadHelper.downloadAndOpenInvoice(
                                                context,
                                                apiClient: ref.read(apiClientProvider),
                                                orderId: inv['order_id'].toString(),
                                                orderNumber: (inv['order_number'] ?? inv['invoice_number']).toString(),
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ],
                                    mobileCardBuilder: (_, inv) {
                                      final cust = '${inv['first_name'] ?? ''} ${inv['last_name'] ?? ''}'.trim();
                                      return Card(
                                        child: ListTile(
                                          onTap: () => _showInvoiceDetailDialog(inv),
                                          leading: const CircleAvatar(
                                            backgroundColor: AVRColors.enterpriseGreenSurface,
                                            child: Icon(Icons.picture_as_pdf_outlined, color: AVRColors.terracotta),
                                          ),
                                          title: Text(inv['invoice_number']?.toString() ?? 'INV', style: AVRTextStyles.titleSmall),
                                          subtitle: Text('#${inv['order_number'] ?? ''} • $cust • ₹${inv['total_amount'] ?? 0}'),
                                          trailing: IconButton(
                                            icon: const Icon(Icons.download_for_offline_outlined, color: AVRColors.primaryGreen),
                                            onPressed: () => InvoiceDownloadHelper.downloadAndOpenInvoice(
                                              context,
                                              apiClient: ref.read(apiClientProvider),
                                              orderId: inv['order_id'].toString(),
                                              orderNumber: (inv['order_number'] ?? inv['invoice_number']).toString(),
                                            ),
                                          ),
                                        ),
                                      );
                                    },
                                  ),
                                ],
                              ),
                            ),
                          ),

                          // 2. Payment Transactions
                          SingleChildScrollView(
                            child: EnterprisePageContainer(
                              child: DataTableWidget<Map<String, dynamic>>(
                                items: _payments,
                                emptyIcon: Icons.payments_outlined,
                                emptyTitle: 'No payment transactions',
                                emptySubtitle: 'Recorded Cash, UPI, Card, and Net Banking payments appear here.',
                                columns: [
                                  EnterpriseColumn<Map<String, dynamic>>(
                                    label: 'ORDER #',
                                    cellBuilder: (p) => Text('#${p['order_number'] ?? ''}', style: AVRTextStyles.titleSmall),
                                  ),
                                  EnterpriseColumn<Map<String, dynamic>>(
                                    label: 'METHOD',
                                    cellBuilder: (p) => Text((p['method'] ?? '').toString().toUpperCase()),
                                  ),
                                  EnterpriseColumn<Map<String, dynamic>>(
                                    label: 'REFERENCE',
                                    cellBuilder: (p) => Text((p['gateway_reference'] ?? p['idempotency_key'] ?? '').toString()),
                                  ),
                                  EnterpriseColumn<Map<String, dynamic>>(
                                    label: 'STATUS',
                                    cellBuilder: (p) => StatusBadge(status: (p['status'] ?? 'initiated').toString()),
                                  ),
                                  EnterpriseColumn<Map<String, dynamic>>(
                                    label: 'AMOUNT',
                                    numeric: true,
                                    cellBuilder: (p) => Text('₹${p['amount'] ?? 0}', style: AVRTextStyles.titleSmall),
                                  ),
                                ],
                                mobileCardBuilder: (_, p) {
                                  final st = (p['status'] ?? 'initiated').toString();
                                  return Card(
                                    child: ListTile(
                                      title: Text('Order #${p['order_number'] ?? ''} • ₹${p['amount'] ?? 0}', style: AVRTextStyles.titleSmall),
                                      subtitle: Text('${(p['method'] ?? '').toString().toUpperCase()} • Ref: ${p['gateway_reference'] ?? ''}'),
                                      trailing: StatusBadge(status: st),
                                    ),
                                  );
                                },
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
