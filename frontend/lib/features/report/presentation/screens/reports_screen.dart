import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import '../../../../core/data/avr_repositories.dart';
import '../../../../core/localization/app_strings.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/language_selector_dialog.dart';

class ReportsScreen extends ConsumerStatefulWidget {
  const ReportsScreen({super.key});

  @override
  ConsumerState<ReportsScreen> createState() => _ReportsScreenState();
}

class _ReportsScreenState extends ConsumerState<ReportsScreen> {
  String _selectedRange = 'month';
  bool _isLoading = true;
  String? _error;

  Map<String, dynamic> _dashboard = {};
  List<Map<String, dynamic>> _valuationList = [];
  Map<String, dynamic> _profitExpense = {};
  List<Map<String, dynamic>> _salesByDay = [];
  List<Map<String, dynamic>> _topCustomers = [];
  List<Map<String, dynamic>> _expenses = [];

  @override
  void initState() {
    super.initState();
    Future.microtask(_loadAllReports);
  }

  Future<void> _loadAllReports() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });
    try {
      final repo = ref.read(reportRepositoryProvider);
      final results = await Future.wait([
        repo.dashboard(range: _selectedRange),
        repo.sales(range: _selectedRange),
        repo.valuation(),
        repo.topCustomers(),
        repo.profitExpense(range: _selectedRange),
        repo.expenses(),
      ]);
      if (!mounted) return;
      setState(() {
        _dashboard = results[0] as Map<String, dynamic>;
        _salesByDay = results[1] as List<Map<String, dynamic>>;
        _valuationList = results[2] as List<Map<String, dynamic>>;
        _topCustomers = results[3] as List<Map<String, dynamic>>;
        _profitExpense = results[4] as Map<String, dynamic>;
        _expenses = results[5] as List<Map<String, dynamic>>;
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

  Future<void> _exportCsv(String type) async {
    try {
      final csv = await ref.read(reportRepositoryProvider).exportCsv(type, range: _selectedRange);
      final bytes = Uint8List.fromList(utf8.encode(csv));
      await Printing.sharePdf(
        bytes: bytes,
        filename: 'avrgreen_${type}_$_selectedRange.csv',
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('CSV export failed: $e'), backgroundColor: AVRColors.danger),
      );
    }
  }

  Future<void> _exportPdfSummary() async {
    try {
      final doc = pw.Document();
      final totalRev = _numVal(_dashboard['totalRevenue']);
      final totalOrders = _intVal(_dashboard['totalOrders']);
      final avgOrder = totalOrders > 0 ? totalRev / totalOrders : 0.0;
      final retailVal = _valuationList.fold<double>(0.0, (s, r) => s + _numVal(r['retail_value']));
      final totalExpenses = _numVal(_profitExpense['operatingExpenses'] ?? _profitExpense['totalExpenses']);
      final netProfit = _numVal(_profitExpense['netProfit']);
      final topPlants = (_dashboard['topSellingPlants'] as List<dynamic>? ?? []);

      doc.addPage(
        pw.MultiPage(
          pageFormat: PdfPageFormat.a4,
          build: (ctx) => [
            pw.Header(
              level: 0,
              child: pw.Text(
                'AVR GREEN — Business & Financial Report ($_selectedRange)',
                style: pw.TextStyle(fontSize: 18, fontWeight: pw.FontWeight.bold),
              ),
            ),
            pw.SizedBox(height: 8),
            pw.Text('Generated: ${DateTime.now().toIso8601String()}'),
            pw.SizedBox(height: 16),
            pw.TableHelper.fromTextArray(
              headers: ['Metric', 'Value'],
              data: [
                ['Gross Revenue', 'INR ${totalRev.toStringAsFixed(2)}'],
                ['Orders Count', '$totalOrders'],
                ['Average Order Size', 'INR ${avgOrder.toStringAsFixed(2)}'],
                ['Operating Expenses', 'INR ${totalExpenses.toStringAsFixed(2)}'],
                ['Net Profit', 'INR ${netProfit.toStringAsFixed(2)}'],
                ['Inventory Retail Valuation', 'INR ${retailVal.toStringAsFixed(2)}'],
              ],
            ),
            pw.SizedBox(height: 20),
            pw.Text('Top Selling Plants', style: pw.TextStyle(fontSize: 14, fontWeight: pw.FontWeight.bold)),
            pw.SizedBox(height: 8),
            if (topPlants.isEmpty)
              pw.Text('No plant sales recorded in this period.')
            else
              pw.TableHelper.fromTextArray(
                headers: ['Plant', 'Units Sold', 'Revenue'],
                data: topPlants.map((p) {
                  final m = Map<String, dynamic>.from(p as Map);
                  return [
                    (m['common_name'] ?? '').toString(),
                    '${m['units_sold'] ?? 0}',
                    'INR ${_numVal(m['revenue']).toStringAsFixed(2)}',
                  ];
                }).toList(),
              ),
          ],
        ),
      );
      final bytes = await doc.save();
      await Printing.sharePdf(
        bytes: bytes,
        filename: 'AVRGREEN_Report_$_selectedRange.pdf',
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('PDF export failed: $e'), backgroundColor: AVRColors.danger),
      );
    }
  }

  Future<void> _showAddExpenseDialog() async {
    final formKey = GlobalKey<FormState>();
    final titleCtrl = TextEditingController();
    final amountCtrl = TextEditingController();
    final notesCtrl = TextEditingController();
    String category = 'operations';

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: const Text('Record Nursery Expense'),
          content: Form(
            key: formKey,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  DropdownButtonFormField<String>(
                    value: category,
                    decoration: const InputDecoration(labelText: 'Category'),
                    items: const [
                      DropdownMenuItem(value: 'operations', child: Text('Operations')),
                      DropdownMenuItem(value: 'fertilizer_input', child: Text('Fertilizer & Inputs')),
                      DropdownMenuItem(value: 'labor', child: Text('Staff & Labor')),
                      DropdownMenuItem(value: 'utilities', child: Text('Utilities / Power')),
                      DropdownMenuItem(value: 'logistics', child: Text('Transport / Fuel')),
                    ],
                    onChanged: (v) => setDialogState(() => category = v ?? 'operations'),
                  ),
                  const SizedBox(height: 10),
                  TextFormField(
                    controller: titleCtrl,
                    decoration: const InputDecoration(labelText: 'Title *'),
                    validator: (v) => (v?.trim().isEmpty ?? true) ? 'Required' : null,
                  ),
                  const SizedBox(height: 10),
                  TextFormField(
                    controller: amountCtrl,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(labelText: 'Amount (₹) *'),
                    validator: (v) {
                      final n = double.tryParse(v?.trim() ?? '');
                      return (n == null || n <= 0) ? 'Enter valid amount' : null;
                    },
                  ),
                  const SizedBox(height: 10),
                  TextFormField(
                    controller: notesCtrl,
                    decoration: const InputDecoration(labelText: 'Notes'),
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
              child: const Text('Save Expense'),
            ),
          ],
        ),
      ),
    );

    if (ok == true) {
      try {
        await ref.read(reportRepositoryProvider).createExpense({
          'category': category,
          'description': titleCtrl.text.trim(),
          'amount': double.parse(amountCtrl.text.trim()),
        });
        await _loadAllReports();
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Failed to save expense: $e'), backgroundColor: AVRColors.danger),
          );
        }
      }
    }
    titleCtrl.dispose();
    amountCtrl.dispose();
    notesCtrl.dispose();
  }

  double _numVal(dynamic v) => double.tryParse((v ?? 0).toString()) ?? 0.0;
  int _intVal(dynamic v) => int.tryParse((v ?? 0).toString()) ?? 0;

  @override
  Widget build(BuildContext context) {
    ref.watch(appLanguageProvider);
    final totalRevenue = _numVal(_dashboard['totalRevenue']);
    final totalOrders = _intVal(_dashboard['totalOrders']);
    final avgOrder = totalOrders > 0 ? totalRevenue / totalOrders : 0.0;
    final totalRetailVal = _valuationList.fold<double>(0.0, (s, r) => s + _numVal(r['retail_value']));
    final totalUnits = _valuationList.fold<int>(0, (s, r) => s + _intVal(r['total_units']));
    final totalExpenses = _numVal(_profitExpense['operatingExpenses'] ?? _profitExpense['totalExpenses']);
    final netProfit = _numVal(_profitExpense['netProfit']);
    final cogs = _numVal(_profitExpense['costOfGoodsSold']);
    final topPlants = (_dashboard['topSellingPlants'] as List<dynamic>? ?? []);

    return Scaffold(
      backgroundColor: AVRColors.backgroundLight,
      appBar: AppBar(
        title: Text(
          ref.tr('reports_analytics_title'),
          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 18, color: AVRColors.textPrimary),
        ),
        backgroundColor: Colors.white,
        elevation: 0,
        actions: [
          const LanguageSelectorButton(),
          PopupMenuButton<String>(
            icon: const Icon(Icons.file_download_outlined, color: AVRColors.forestGreen),
            tooltip: 'Export Reports',
            onSelected: (choice) {
              if (choice == 'pdf') {
                _exportPdfSummary();
              } else {
                _exportCsv(choice);
              }
            },
            itemBuilder: (ctx) => const [
              PopupMenuItem(value: 'pdf', child: Text('Export PDF Report')),
              PopupMenuItem(value: 'sales', child: Text('Export Sales CSV')),
              PopupMenuItem(value: 'inventory', child: Text('Export Inventory CSV')),
              PopupMenuItem(value: 'customers', child: Text('Export Customers CSV')),
              PopupMenuItem(value: 'expenses', child: Text('Export Expenses CSV')),
            ],
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: _loadAllReports,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 820),
            child: _isLoading
                ? const Center(child: CircularProgressIndicator(color: AVRColors.forestGreen))
                : _error != null
                    ? Center(
                        child: Padding(
                          padding: const EdgeInsets.all(24),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(Icons.error_outline, size: 42, color: AVRColors.danger),
                              const SizedBox(height: 8),
                              Text(_error!, textAlign: TextAlign.center),
                              const SizedBox(height: 12),
                              ElevatedButton(onPressed: _loadAllReports, child: const Text('Retry')),
                            ],
                          ),
                        ),
                      )
                    : SingleChildScrollView(
                        physics: const AlwaysScrollableScrollPhysics(),
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            // Date Filter & Export Row
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Row(
                                  children: [
                                    Text(ref.tr('date_range_label'), style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
                                    const SizedBox(width: 10),
                                    DropdownButton<String>(
                                      value: _selectedRange,
                                      underline: const SizedBox(),
                                      onChanged: (val) {
                                        if (val != null) {
                                          setState(() => _selectedRange = val);
                                          _loadAllReports();
                                        }
                                      },
                                      items: [
                                        DropdownMenuItem(value: 'today', child: Text(ref.tr('range_today'))),
                                        DropdownMenuItem(value: 'week', child: Text(ref.tr('range_this_week'))),
                                        DropdownMenuItem(value: 'month', child: Text(ref.tr('range_this_month'))),
                                        DropdownMenuItem(value: 'year', child: Text(ref.tr('range_year_to_date'))),
                                        const DropdownMenuItem(value: 'all', child: Text('All Time')),
                                      ],
                                    ),
                                  ],
                                ),
                                TextButton.icon(
                                  onPressed: _exportPdfSummary,
                                  icon: const Icon(Icons.picture_as_pdf_outlined, size: 18),
                                  label: const Text('PDF'),
                                ),
                              ],
                            ),
                            const SizedBox(height: 12),

                            // KPI Rows
                            Row(
                              children: [
                                Expanded(
                                  child: _buildKpiCard(
                                    'Gross Sales Revenue',
                                    '₹${totalRevenue.toStringAsFixed(0)}',
                                    '$totalOrders non-cancelled orders',
                                    AVRColors.forestGreen,
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: _buildKpiCard(
                                    'Net Profit',
                                    '₹${netProfit.toStringAsFixed(0)}',
                                    'COGS ₹${cogs.toStringAsFixed(0)} • Exp ₹${totalExpenses.toStringAsFixed(0)}',
                                    netProfit >= 0 ? AVRColors.success : AVRColors.danger,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 12),
                            Row(
                              children: [
                                Expanded(
                                  child: _buildKpiCard(
                                    'Inventory Retail Value',
                                    '₹${totalRetailVal.toStringAsFixed(0)}',
                                    '$totalUnits available units',
                                    AVRColors.forestGreenDark,
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: _buildKpiCard(
                                    'Average Order Value',
                                    '₹${avgOrder.toStringAsFixed(0)}',
                                    '${_intVal(_dashboard['lowStockAlerts'])} low stock alerts',
                                    AVRColors.terracotta,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 24),

                            // Top-Selling Plants
                            Text(ref.tr('top_selling_plants'), style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                            const SizedBox(height: 10),
                            _buildCardList(
                              emptyText: 'No completed sales in selected date range.',
                              children: topPlants.map((p) {
                                final m = Map<String, dynamic>.from(p as Map);
                                final rev = _numVal(m['revenue']);
                                final share = totalRevenue > 0 ? ((rev / totalRevenue) * 100).toStringAsFixed(1) : '0.0';
                                return _buildProductRow(
                                  m['common_name']?.toString() ?? 'Plant',
                                  '${m['units_sold'] ?? 0} units',
                                  '₹${rev.toStringAsFixed(0)}',
                                  '$share%',
                                );
                              }).toList(),
                            ),
                            const SizedBox(height: 24),

                            // Daily Sales Breakdown
                            const Text('Daily Sales Trend', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                            const SizedBox(height: 10),
                            _buildCardList(
                              emptyText: 'No daily sales recorded in this range.',
                              children: _salesByDay.take(10).map((d) {
                                final day = (d['date'] ?? '').toString().split('T').first;
                                return _buildProductRow(
                                  day,
                                  '${d['order_count'] ?? d['orders'] ?? 0} orders',
                                  '₹${_numVal(d['total'] ?? d['revenue']).toStringAsFixed(0)}',
                                  'Tax ₹${_numVal(d['tax']).toStringAsFixed(0)}',
                                );
                              }).toList(),
                            ),
                            const SizedBox(height: 24),

                            // Top Customers
                            const Text('Top Customers', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                            const SizedBox(height: 10),
                            _buildCardList(
                              emptyText: 'No customer purchases recorded yet.',
                              children: _topCustomers.take(8).map((c) {
                                final fullName = '${c['first_name'] ?? ''} ${c['last_name'] ?? ''}'.trim();
                                return _buildProductRow(
                                  fullName.isEmpty ? (c['phone']?.toString() ?? 'Customer') : fullName,
                                  '${c['order_count'] ?? c['orders_count'] ?? 0} orders • ${c['phone'] ?? ''}',
                                  '₹${_numVal(c['total_spent']).toStringAsFixed(0)}',
                                  '${c['loyalty_points'] ?? 0} pts',
                                );
                              }).toList(),
                            ),
                            const SizedBox(height: 24),

                            // Expenses Ledger
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                const Text('Nursery Expenses', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                                ElevatedButton.icon(
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: AVRColors.forestGreen,
                                    foregroundColor: Colors.white,
                                    visualDensity: VisualDensity.compact,
                                  ),
                                  onPressed: _showAddExpenseDialog,
                                  icon: const Icon(Icons.add, size: 16),
                                  label: const Text('Add Expense'),
                                ),
                              ],
                            ),
                            const SizedBox(height: 10),
                            _buildCardList(
                              emptyText: 'No expenses logged yet.',
                              children: _expenses.map((exp) {
                                final id = exp['id']?.toString() ?? '';
                                return ListTile(
                                  dense: true,
                                  title: Text((exp['description'] ?? exp['title'] ?? 'Expense').toString(), style: const TextStyle(fontWeight: FontWeight.w600)),
                                  subtitle: Text('${exp['category'] ?? ''} • ${(exp['expense_date'] ?? exp['incurred_on'] ?? '').toString().split('T').first}'),
                                  trailing: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Text(
                                        '₹${_numVal(exp['amount']).toStringAsFixed(0)}',
                                        style: const TextStyle(fontWeight: FontWeight.bold, color: AVRColors.danger),
                                      ),
                                      IconButton(
                                        icon: const Icon(Icons.delete_outline, size: 18, color: Colors.grey),
                                        onPressed: () async {
                                          await ref.read(reportRepositoryProvider).deleteExpense(id);
                                          await _loadAllReports();
                                        },
                                      ),
                                    ],
                                  ),
                                );
                              }).toList(),
                            ),
                            const SizedBox(height: 40),
                          ],
                        ),
                      ),
          ),
        ),
      ),
    );
  }

  Widget _buildCardList({required String emptyText, required List<Widget> children}) {
    if (children.isEmpty) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: Colors.grey.shade200),
        ),
        child: Text(emptyText, style: const TextStyle(color: AVRColors.textSecondary, fontSize: 12.5)),
      );
    }
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.grey.shade200),
        boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.03), blurRadius: 8)],
      ),
      child: Column(
        children: [
          for (int i = 0; i < children.length; i++) ...[
            children[i],
            if (i < children.length - 1) const Divider(height: 1),
          ],
        ],
      ),
    );
  }

  Widget _buildKpiCard(String title, String value, String sub, Color color) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.grey.shade200),
        boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.03), blurRadius: 8)],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: TextStyle(fontSize: 12, color: Colors.grey.shade600, fontWeight: FontWeight.w500)),
          const SizedBox(height: 6),
          Text(value, style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: color)),
          const SizedBox(height: 4),
          Text(sub, style: TextStyle(fontSize: 11, color: Colors.grey.shade600), maxLines: 1, overflow: TextOverflow.ellipsis),
        ],
      ),
    );
  }

  Widget _buildProductRow(String name, String qty, String rev, String rightSub) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(name, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13.5)),
                Text(qty, style: TextStyle(fontSize: 11.5, color: Colors.grey.shade600)),
              ],
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(rev, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13.5, color: AVRColors.forestGreen)),
              Text(rightSub, style: TextStyle(fontSize: 11, color: Colors.grey.shade600)),
            ],
          ),
        ],
      ),
    );
  }
}
