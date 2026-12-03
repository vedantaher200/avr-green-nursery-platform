import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/data/avr_repositories.dart';
import '../../../../core/theme/app_theme.dart';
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
  List<Map<String, dynamic>> _payments = [];
  List<Map<String, dynamic>> _invoices = [];
  List<Map<String, dynamic>> _orders = [];

  @override
  void initState() {
    super.initState();
    Future.microtask(_loadBilling);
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
          content: Form(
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
                  TextFormField(
                    controller: amountCtrl,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(labelText: 'Amount (₹) *'),
                    validator: (v) => (double.tryParse(v ?? '') ?? 0) <= 0 ? 'Positive amount' : null,
                  ),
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
              child: const Text('Confirm & Generate Invoice'),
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
            const SnackBar(content: Text('Payment recorded & GST invoice generated'), backgroundColor: AVRColors.forestGreen),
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
    amountCtrl.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        backgroundColor: AVRColors.backgroundLight,
        appBar: AppBar(
          title: const Text('Sales, Billing & GST Invoices', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18)),
          backgroundColor: Colors.white,
          elevation: 0,
          actions: [
            IconButton(icon: const Icon(Icons.refresh, color: AVRColors.forestGreen), onPressed: _loadBilling),
          ],
          bottom: TabBar(
            labelColor: AVRColors.forestGreen,
            indicatorColor: AVRColors.forestGreen,
            tabs: [
              Tab(text: 'GST Invoices (${_invoices.length})'),
              Tab(text: 'Transactions (${_payments.length})'),
            ],
          ),
        ),
        floatingActionButton: FloatingActionButton.extended(
          backgroundColor: AVRColors.forestGreen,
          foregroundColor: Colors.white,
          onPressed: _showRecordPaymentDialog,
          icon: const Icon(Icons.payments_outlined),
          label: const Text('Record Payment'),
        ),
        body: _isLoading
            ? const Center(child: CircularProgressIndicator(color: AVRColors.forestGreen))
            : _error != null
                ? Center(child: Text(_error!))
                : TabBarView(
                    children: [
                      // 1. Invoices
                      _invoices.isEmpty
                          ? const Center(child: Text('No GST invoices generated yet.'))
                          : RefreshIndicator(
                              onRefresh: _loadBilling,
                              child: ListView.builder(
                                padding: const EdgeInsets.fromLTRB(16, 12, 16, 80),
                                itemCount: _invoices.length,
                                itemBuilder: (ctx, i) {
                                  final inv = _invoices[i];
                                  final cust = '${inv['first_name'] ?? ''} ${inv['last_name'] ?? ''}'.trim();
                                  final gst = inv['gst_breakdown'] is Map ? Map<String, dynamic>.from(inv['gst_breakdown']) : {};
                                  final totalTax = (double.tryParse((gst['cgst'] ?? 0).toString()) ?? 0) +
                                      (double.tryParse((gst['sgst'] ?? 0).toString()) ?? 0);
                                  return Card(
                                    margin: const EdgeInsets.only(bottom: 10),
                                    child: ListTile(
                                      leading: const CircleAvatar(
                                        backgroundColor: AVRColors.forestGreenSurface,
                                        child: Icon(Icons.picture_as_pdf_outlined, color: AVRColors.terracotta),
                                      ),
                                      title: Text(inv['invoice_number']?.toString() ?? 'INV', style: const TextStyle(fontWeight: FontWeight.bold)),
                                      subtitle: Text(
                                        'Order #${inv['order_number'] ?? ''} • $cust\nTotal: ₹${inv['total_amount'] ?? 0} (Tax: ₹${totalTax.toStringAsFixed(2)})',
                                      ),
                                      isThreeLine: true,
                                      trailing: IconButton(
                                        icon: const Icon(Icons.download_for_offline_outlined, color: AVRColors.forestGreen),
                                        tooltip: 'Download / Print PDF',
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
                            ),

                      // 2. Payment Transactions
                      _payments.isEmpty
                          ? const Center(child: Text('No payment transactions recorded yet.'))
                          : RefreshIndicator(
                              onRefresh: _loadBilling,
                              child: ListView.builder(
                                padding: const EdgeInsets.fromLTRB(16, 12, 16, 80),
                                itemCount: _payments.length,
                                itemBuilder: (ctx, i) {
                                  final p = _payments[i];
                                  final st = (p['status'] ?? 'initiated').toString();
                                  return Card(
                                    margin: const EdgeInsets.only(bottom: 10),
                                    child: ListTile(
                                      leading: CircleAvatar(
                                        backgroundColor: st == 'success' ? AVRColors.forestGreenSurface : Colors.orange.shade50,
                                        child: Icon(
                                          st == 'success' ? Icons.check_circle_outline : Icons.hourglass_bottom,
                                          color: st == 'success' ? AVRColors.success : AVRColors.warning,
                                        ),
                                      ),
                                      title: Text('Order #${p['order_number'] ?? ''} • ₹${p['amount'] ?? 0}',
                                          style: const TextStyle(fontWeight: FontWeight.bold)),
                                      subtitle: Text(
                                        'Method: ${(p['method'] ?? '').toString().toUpperCase()} • ${st.toUpperCase()}\nRef: ${p['gateway_reference'] ?? p['idempotency_key'] ?? ''}',
                                      ),
                                      isThreeLine: true,
                                    ),
                                  );
                                },
                              ),
                            ),
                    ],
                  ),
      ),
    );
  }
}
