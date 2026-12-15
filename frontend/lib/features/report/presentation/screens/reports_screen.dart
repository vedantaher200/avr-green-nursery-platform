import 'dart:convert';
import 'dart:typed_data';
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import '../../../../core/data/avr_repositories.dart';
import '../../../../core/localization/app_strings.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/enterprise_components.dart';

class ReportsScreen extends ConsumerStatefulWidget {
  const ReportsScreen({super.key});

  @override
  ConsumerState<ReportsScreen> createState() => _ReportsScreenState();
}

class _ReportsScreenState extends ConsumerState<ReportsScreen> {
  String _selectedRange = 'month';
  String _activeSection = 'sales';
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
      final csv = await ref
          .read(reportRepositoryProvider)
          .exportCsv(type, range: _selectedRange);
      final bytes = Uint8List.fromList(utf8.encode(csv));
      await Printing.sharePdf(
        bytes: bytes,
        filename: 'avrgreen_${type}_$_selectedRange.csv',
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('CSV export failed: $e'),
          backgroundColor: AVRColors.danger,
        ),
      );
    }
  }

  Future<void> _exportPdfSummary() async {
    try {
      final doc = pw.Document();
      final totalRev = _numVal(_dashboard['totalRevenue']);
      final totalOrders = _intVal(_dashboard['totalOrders']);
      final avgOrder = totalOrders > 0 ? totalRev / totalOrders : 0.0;
      final retailVal = _valuationList.fold<double>(
        0.0,
        (s, r) => s + _numVal(r['retail_value']),
      );
      final totalExpenses = _numVal(
        _profitExpense['operatingExpenses'] ?? _profitExpense['totalExpenses'],
      );
      final netProfit = _numVal(_profitExpense['netProfit']);
      final topPlants =
          (_dashboard['topSellingPlants'] as List<dynamic>? ?? []);

      doc.addPage(
        pw.MultiPage(
          pageFormat: PdfPageFormat.a4,
          build: (ctx) => [
            pw.Header(
              level: 0,
              child: pw.Text(
                'AVR GREEN — Business & Financial Report ($_selectedRange)',
                style: pw.TextStyle(
                  fontSize: 18,
                  fontWeight: pw.FontWeight.bold,
                ),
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
                [
                  'Operating Expenses',
                  'INR ${totalExpenses.toStringAsFixed(2)}',
                ],
                ['Net Profit', 'INR ${netProfit.toStringAsFixed(2)}'],
                [
                  'Inventory Retail Valuation',
                  'INR ${retailVal.toStringAsFixed(2)}',
                ],
              ],
            ),
            pw.SizedBox(height: 20),
            pw.Text(
              'Top Selling Plants',
              style: pw.TextStyle(fontSize: 14, fontWeight: pw.FontWeight.bold),
            ),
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
        SnackBar(
          content: Text('PDF export failed: $e'),
          backgroundColor: AVRColors.danger,
        ),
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
                    initialValue: category,
                    decoration: const InputDecoration(labelText: 'Category'),
                    items: const [
                      DropdownMenuItem(
                        value: 'operations',
                        child: Text('Operations'),
                      ),
                      DropdownMenuItem(
                        value: 'fertilizer_input',
                        child: Text('Fertilizer & Inputs'),
                      ),
                      DropdownMenuItem(
                        value: 'labor',
                        child: Text('Staff & Labor'),
                      ),
                      DropdownMenuItem(
                        value: 'utilities',
                        child: Text('Utilities / Power'),
                      ),
                      DropdownMenuItem(
                        value: 'logistics',
                        child: Text('Transport / Fuel'),
                      ),
                    ],
                    onChanged: (v) =>
                        setDialogState(() => category = v ?? 'operations'),
                  ),
                  const SizedBox(height: 10),
                  CustomTextField(
                    controller: titleCtrl,
                    label: 'Title *',
                    validator: (v) =>
                        (v?.trim().isEmpty ?? true) ? 'Required' : null,
                  ),
                  const SizedBox(height: 10),
                  CustomTextField(
                    controller: amountCtrl,
                    keyboardType: TextInputType.number,
                    label: 'Amount (₹) *',
                    validator: (v) {
                      final n = double.tryParse(v?.trim() ?? '');
                      return (n == null || n <= 0) ? 'Enter valid amount' : null;
                    },
                  ),
                  const SizedBox(height: 10),
                  CustomTextField(controller: notesCtrl, label: 'Notes'),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel'),
            ),
            PrimaryButton(
              label: 'Save Expense',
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
        await ref.read(reportRepositoryProvider).createExpense({
          'category': category,
          'description': titleCtrl.text.trim(),
          'amount': double.parse(amountCtrl.text.trim()),
        });
        await _loadAllReports();
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Failed to save expense: $e'),
              backgroundColor: AVRColors.danger,
            ),
          );
        }
      }
    }
    titleCtrl.dispose();
    amountCtrl.dispose();
    notesCtrl.dispose();
  }

  Future<void> _confirmDeleteExpense(Map<String, dynamic> exp) async {
    final id = exp['id']?.toString() ?? '';
    final label = (exp['description'] ?? exp['title'] ?? 'expense').toString();
    final confirmed = await ConfirmationDialog.show(
      context,
      title: 'Delete Expense Record?',
      message: 'Remove "$label" from the nursery expenses ledger?',
      confirmLabel: 'Delete',
      destructive: true,
    );
    if (!confirmed) return;
    try {
      await ref.read(reportRepositoryProvider).deleteExpense(id);
      await _loadAllReports();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Delete failed: $e'),
            backgroundColor: AVRColors.danger,
          ),
        );
      }
    }
  }

  double _numVal(dynamic v) => double.tryParse((v ?? 0).toString()) ?? 0.0;
  int _intVal(dynamic v) => int.tryParse((v ?? 0).toString()) ?? 0;

  Widget _buildSalesChart() {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final chartDays = _salesByDay.take(14).toList().reversed.toList();

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SectionHeader(
              title: 'Daily Sales Revenue Trend',
              subtitle: 'Gross daily sales across the selected reporting window',
            ),
            const SizedBox(height: 18),
            if (chartDays.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 24),
                child: EmptyStateWidget(
                  icon: Icons.bar_chart_rounded,
                  title: 'No sales recorded yet',
                  subtitle: 'Daily bar analytics appear once orders complete.',
                ),
              )
            else
              SizedBox(
                height: 220,
                child: BarChart(
                  BarChartData(
                    gridData: FlGridData(
                      drawVerticalLine: false,
                      getDrawingHorizontalLine: (v) => FlLine(
                        color: isDark
                            ? AVRColors.borderDark
                            : AVRColors.enterpriseBorder,
                        strokeWidth: 1,
                      ),
                    ),
                    borderData: FlBorderData(show: false),
                    titlesData: FlTitlesData(
                      rightTitles: const AxisTitles(
                        sideTitles: SideTitles(showTitles: false),
                      ),
                      topTitles: const AxisTitles(
                        sideTitles: SideTitles(showTitles: false),
                      ),
                      leftTitles: AxisTitles(
                        sideTitles: SideTitles(
                          showTitles: true,
                          reservedSize: 48,
                          getTitlesWidget: (val, _) => Text(
                            val >= 1000
                                ? '₹${(val / 1000).toStringAsFixed(0)}k'
                                : '₹${val.toInt()}',
                            style: theme.textTheme.labelSmall,
                          ),
                        ),
                      ),
                      bottomTitles: AxisTitles(
                        sideTitles: SideTitles(
                          showTitles: true,
                          getTitlesWidget: (val, _) {
                            final idx = val.toInt();
                            if (idx < 0 || idx >= chartDays.length) {
                              return const SizedBox.shrink();
                            }
                            final raw = (chartDays[idx]['date'] ?? '')
                                .toString()
                                .split('T')
                                .first;
                            final label = raw.length >= 10
                                ? raw.substring(5)
                                : raw;
                            return Padding(
                              padding: const EdgeInsets.only(top: 6),
                              child: Text(
                                label,
                                style: theme.textTheme.labelSmall?.copyWith(
                                  fontSize: 10,
                                ),
                              ),
                            );
                          },
                        ),
                      ),
                    ),
                    barGroups: [
                      for (int i = 0; i < chartDays.length; i++)
                        BarChartGroupData(
                          x: i,
                          barRods: [
                            BarChartRodData(
                              toY: _numVal(
                                chartDays[i]['total'] ??
                                    chartDays[i]['revenue'],
                              ),
                              color: AVRColors.primaryGreen,
                              width: 16,
                              borderRadius: const BorderRadius.vertical(
                                top: Radius.circular(6),
                              ),
                            ),
                          ],
                        ),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildSalesTab(double totalRevenue) {
    final topPlants = (_dashboard['topSellingPlants'] as List<dynamic>? ?? [])
        .map((e) => Map<String, dynamic>.from(e as Map))
        .toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _buildSalesChart(),
        const SizedBox(height: 16),
        SectionHeader(
          title: ref.tr('top_selling_plants'),
          subtitle: 'Best-performing varieties ranked by net sales revenue',
        ),
        const SizedBox(height: 10),
        DataTableWidget<Map<String, dynamic>>(
          items: topPlants,
          emptyTitle: 'No completed sales',
          emptySubtitle: 'No plant sales recorded in this date range.',
          emptyIcon: Icons.local_florist_outlined,
          columns: [
            EnterpriseColumn(
              label: 'Plant Variety',
              cellBuilder: (m) => Text(
                (m['common_name'] ?? 'Plant').toString(),
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
            ),
            EnterpriseColumn(
              label: 'Units Sold',
              numeric: true,
              cellBuilder: (m) => Text('${m['units_sold'] ?? 0}'),
            ),
            EnterpriseColumn(
              label: 'Revenue Share',
              numeric: true,
              cellBuilder: (m) {
                final rev = _numVal(m['revenue']);
                final share = totalRevenue > 0
                    ? ((rev / totalRevenue) * 100).toStringAsFixed(1)
                    : '0.0';
                return StatusBadge(
                  label: '$share%',
                  color: AVRColors.primaryGreen,
                );
              },
            ),
            EnterpriseColumn(
              label: 'Revenue',
              numeric: true,
              cellBuilder: (m) => Text(
                '₹${_numVal(m['revenue']).toStringAsFixed(0)}',
                style: const TextStyle(
                  fontWeight: FontWeight.bold,
                  color: AVRColors.primaryGreen,
                ),
              ),
            ),
          ],
          mobileCardBuilder: (ctx, m) {
            final rev = _numVal(m['revenue']);
            final share = totalRevenue > 0
                ? ((rev / totalRevenue) * 100).toStringAsFixed(1)
                : '0.0';
            return Card(
              child: ListTile(
                title: Text(
                  (m['common_name'] ?? 'Plant').toString(),
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
                subtitle: Text('${m['units_sold'] ?? 0} units sold • $share%'),
                trailing: Text(
                  '₹${rev.toStringAsFixed(0)}',
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    color: AVRColors.primaryGreen,
                  ),
                ),
              ),
            );
          },
        ),
        const SizedBox(height: 16),
        const SectionHeader(
          title: 'Daily Sales Log',
          subtitle: 'Order count, tax, and gross revenue per day',
        ),
        const SizedBox(height: 10),
        DataTableWidget<Map<String, dynamic>>(
          items: _salesByDay.take(15).toList(),
          emptyTitle: 'No daily sales recorded',
          emptySubtitle: 'Orders in this range will summarize here daily.',
          emptyIcon: Icons.calendar_today_outlined,
          columns: [
            EnterpriseColumn(
              label: 'Date',
              cellBuilder: (d) =>
                  Text((d['date'] ?? '').toString().split('T').first),
            ),
            EnterpriseColumn(
              label: 'Orders',
              numeric: true,
              cellBuilder: (d) =>
                  Text('${d['order_count'] ?? d['orders'] ?? 0}'),
            ),
            EnterpriseColumn(
              label: 'GST Tax',
              numeric: true,
              cellBuilder: (d) =>
                  Text('₹${_numVal(d['tax']).toStringAsFixed(0)}'),
            ),
            EnterpriseColumn(
              label: 'Total',
              numeric: true,
              cellBuilder: (d) => Text(
                '₹${_numVal(d['total'] ?? d['revenue']).toStringAsFixed(0)}',
                style: const TextStyle(
                  fontWeight: FontWeight.bold,
                  color: AVRColors.primaryGreen,
                ),
              ),
            ),
          ],
          mobileCardBuilder: (ctx, d) => Card(
            child: ListTile(
              title: Text((d['date'] ?? '').toString().split('T').first),
              subtitle: Text(
                '${d['order_count'] ?? d['orders'] ?? 0} orders • Tax ₹${_numVal(d['tax']).toStringAsFixed(0)}',
              ),
              trailing: Text(
                '₹${_numVal(d['total'] ?? d['revenue']).toStringAsFixed(0)}',
                style: const TextStyle(
                  fontWeight: FontWeight.bold,
                  color: AVRColors.primaryGreen,
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildInventoryTab() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SectionHeader(
          title: 'Inventory Valuation Report',
          subtitle: 'Live stock quantity and retail value across plant batches',
        ),
        const SizedBox(height: 10),
        DataTableWidget<Map<String, dynamic>>(
          items: _valuationList,
          emptyTitle: 'No inventory valuation data',
          emptySubtitle: 'Add plants & inventory lots to see stock valuation.',
          emptyIcon: Icons.inventory_2_outlined,
          columns: [
            EnterpriseColumn(
              label: 'Plant / Category',
              cellBuilder: (r) => Text(
                (r['common_name'] ?? r['category_name'] ?? 'Item').toString(),
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
            ),
            EnterpriseColumn(
              label: 'Available Units',
              numeric: true,
              cellBuilder: (r) => Text('${_intVal(r['total_units'])}'),
            ),
            EnterpriseColumn(
              label: 'Retail Valuation',
              numeric: true,
              cellBuilder: (r) => Text(
                '₹${_numVal(r['retail_value']).toStringAsFixed(0)}',
                style: const TextStyle(
                  fontWeight: FontWeight.bold,
                  color: AVRColors.primaryGreen,
                ),
              ),
            ),
          ],
          mobileCardBuilder: (ctx, r) => Card(
            child: ListTile(
              title: Text(
                (r['common_name'] ?? r['category_name'] ?? 'Item').toString(),
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
              subtitle: Text('${_intVal(r['total_units'])} units in stock'),
              trailing: Text(
                '₹${_numVal(r['retail_value']).toStringAsFixed(0)}',
                style: const TextStyle(
                  fontWeight: FontWeight.bold,
                  color: AVRColors.primaryGreen,
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildCustomersTab() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SectionHeader(
          title: 'Top Customer Accounts',
          subtitle: 'Customers ranked by cumulative spend and order frequency',
        ),
        const SizedBox(height: 10),
        DataTableWidget<Map<String, dynamic>>(
          items: _topCustomers,
          emptyTitle: 'No customer purchases yet',
          emptySubtitle: 'Completed customer orders will surface top buyers.',
          emptyIcon: Icons.people_outline,
          columns: [
            EnterpriseColumn(
              label: 'Customer',
              cellBuilder: (c) {
                final fullName =
                    '${c['first_name'] ?? ''} ${c['last_name'] ?? ''}'.trim();
                return Text(
                  fullName.isEmpty
                      ? (c['phone']?.toString() ?? 'Customer')
                      : fullName,
                  style: const TextStyle(fontWeight: FontWeight.w600),
                );
              },
            ),
            EnterpriseColumn(
              label: 'Phone',
              cellBuilder: (c) => Text((c['phone'] ?? '—').toString()),
            ),
            EnterpriseColumn(
              label: 'Orders',
              numeric: true,
              cellBuilder: (c) =>
                  Text('${c['order_count'] ?? c['orders_count'] ?? 0}'),
            ),
            EnterpriseColumn(
              label: 'Loyalty Pts',
              numeric: true,
              cellBuilder: (c) => Text('${c['loyalty_points'] ?? 0}'),
            ),
            EnterpriseColumn(
              label: 'Total Spent',
              numeric: true,
              cellBuilder: (c) => Text(
                '₹${_numVal(c['total_spent']).toStringAsFixed(0)}',
                style: const TextStyle(
                  fontWeight: FontWeight.bold,
                  color: AVRColors.primaryGreen,
                ),
              ),
            ),
          ],
          mobileCardBuilder: (ctx, c) {
            final fullName =
                '${c['first_name'] ?? ''} ${c['last_name'] ?? ''}'.trim();
            return Card(
              child: ListTile(
                title: Text(
                  fullName.isEmpty
                      ? (c['phone']?.toString() ?? 'Customer')
                      : fullName,
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
                subtitle: Text(
                  '${c['order_count'] ?? c['orders_count'] ?? 0} orders • ${c['loyalty_points'] ?? 0} pts',
                ),
                trailing: Text(
                  '₹${_numVal(c['total_spent']).toStringAsFixed(0)}',
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    color: AVRColors.primaryGreen,
                  ),
                ),
              ),
            );
          },
        ),
      ],
    );
  }

  Widget _buildExpensesTab() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionHeader(
          title: 'Nursery Expenses Ledger',
          subtitle: 'Operating, input, labor, utility, and logistics expenses',
          trailing: PrimaryButton(
            label: 'Add Expense',
            icon: Icons.add,
            onPressed: _showAddExpenseDialog,
          ),
        ),
        const SizedBox(height: 10),
        DataTableWidget<Map<String, dynamic>>(
          items: _expenses,
          emptyTitle: 'No expenses logged',
          emptySubtitle:
              'Record nursery operational expenses to calculate true net profit.',
          emptyIcon: Icons.account_balance_wallet_outlined,
          columns: [
            EnterpriseColumn(
              label: 'Description',
              cellBuilder: (e) => Text(
                (e['description'] ?? e['title'] ?? 'Expense').toString(),
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
            ),
            EnterpriseColumn(
              label: 'Category',
              cellBuilder: (e) => StatusBadge(
                label: (e['category'] ?? 'general').toString(),
                color: AVRColors.info,
              ),
            ),
            EnterpriseColumn(
              label: 'Date',
              cellBuilder: (e) => Text(
                (e['expense_date'] ?? e['incurred_on'] ?? '')
                    .toString()
                    .split('T')
                    .first,
              ),
            ),
            EnterpriseColumn(
              label: 'Amount',
              numeric: true,
              cellBuilder: (e) => Text(
                '₹${_numVal(e['amount']).toStringAsFixed(0)}',
                style: const TextStyle(
                  fontWeight: FontWeight.bold,
                  color: AVRColors.danger,
                ),
              ),
            ),
            EnterpriseColumn(
              label: 'Action',
              cellBuilder: (e) => IconButton(
                icon: const Icon(
                  Icons.delete_outline,
                  color: AVRColors.danger,
                  size: 19,
                ),
                tooltip: 'Delete Expense',
                onPressed: () => _confirmDeleteExpense(e),
              ),
            ),
          ],
          mobileCardBuilder: (ctx, exp) => Card(
            child: ListTile(
              title: Text(
                (exp['description'] ?? exp['title'] ?? 'Expense').toString(),
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
              subtitle: Text(
                '${exp['category'] ?? ''} • ${(exp['expense_date'] ?? exp['incurred_on'] ?? '').toString().split('T').first}',
              ),
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    '₹${_numVal(exp['amount']).toStringAsFixed(0)}',
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      color: AVRColors.danger,
                    ),
                  ),
                  IconButton(
                    icon: const Icon(
                      Icons.delete_outline,
                      size: 18,
                      color: AVRColors.danger,
                    ),
                    onPressed: () => _confirmDeleteExpense(exp),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    ref.watch(appLanguageProvider);
    final totalRevenue = _numVal(_dashboard['totalRevenue']);
    final totalOrders = _intVal(_dashboard['totalOrders']);
    final avgOrder = totalOrders > 0 ? totalRevenue / totalOrders : 0.0;
    final totalRetailVal = _valuationList.fold<double>(
      0.0,
      (s, r) => s + _numVal(r['retail_value']),
    );
    final totalUnits = _valuationList.fold<int>(
      0,
      (s, r) => s + _intVal(r['total_units']),
    );
    final totalExpenses = _numVal(
      _profitExpense['operatingExpenses'] ?? _profitExpense['totalExpenses'],
    );
    final netProfit = _numVal(_profitExpense['netProfit']);
    final cogs = _numVal(_profitExpense['costOfGoodsSold']);
    final theme = Theme.of(context);

    if (_isLoading) {
      return const LoadingStateWidget(
        message: 'Compiling financial, sales, and inventory analytics...',
      );
    }

    if (_error != null) {
      return ErrorStateWidget(message: _error!, onRetry: _loadAllReports);
    }

    return Container(
      color: theme.scaffoldBackgroundColor,
      child: RefreshIndicator(
        color: AVRColors.primaryGreen,
        onRefresh: _loadAllReports,
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          child: EnterprisePageContainer(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SectionHeader(
                  title: ref.tr('reports_analytics_title'),
                  subtitle:
                      'Sales performance, net margin analysis, stock valuation & statutory exports',
                  trailing: Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      PopupMenuButton<String>(
                        tooltip: 'Export Reports',
                        onSelected: (choice) {
                          if (choice == 'pdf') {
                            _exportPdfSummary();
                          } else {
                            _exportCsv(choice);
                          }
                        },
                        itemBuilder: (ctx) => const [
                          PopupMenuItem(
                            value: 'pdf',
                            child: Text('Export PDF Report'),
                          ),
                          PopupMenuItem(
                            value: 'sales',
                            child: Text('Export Sales CSV'),
                          ),
                          PopupMenuItem(
                            value: 'inventory',
                            child: Text('Export Inventory CSV'),
                          ),
                          PopupMenuItem(
                            value: 'customers',
                            child: Text('Export Customers CSV'),
                          ),
                          PopupMenuItem(
                            value: 'expenses',
                            child: Text('Export Expenses CSV'),
                          ),
                        ],
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 10,
                          ),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(
                              color: theme.dividerTheme.color ??
                                  AVRColors.enterpriseBorder,
                            ),
                          ),
                          child: const Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(Icons.file_download_outlined, size: 18),
                              SizedBox(width: 6),
                              Text(
                                'Export CSV / PDF',
                                style: TextStyle(fontWeight: FontWeight.w600),
                              ),
                            ],
                          ),
                        ),
                      ),
                      PrimaryButton(
                        label: 'Add Expense',
                        icon: Icons.add,
                        onPressed: _showAddExpenseDialog,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                FilterBar<String>(
                  options: [
                    FilterOption(
                      value: 'today',
                      label: ref.tr('range_today'),
                    ),
                    FilterOption(
                      value: 'week',
                      label: ref.tr('range_this_week'),
                    ),
                    FilterOption(
                      value: 'month',
                      label: ref.tr('range_this_month'),
                    ),
                    FilterOption(
                      value: 'year',
                      label: ref.tr('range_year_to_date'),
                    ),
                    const FilterOption(value: 'all', label: 'All Time'),
                  ],
                  selected: _selectedRange,
                  onSelected: (val) {
                    setState(() => _selectedRange = val);
                    _loadAllReports();
                  },
                ),
                const SizedBox(height: 18),
                LayoutBuilder(
                  builder: (context, constraints) {
                    final cols = constraints.maxWidth >= 1060
                        ? 4
                        : constraints.maxWidth >= 600
                            ? 2
                            : 1;
                    final cards = [
                      DashboardStatCard(
                        title: 'Gross Sales Revenue',
                        value: '₹${totalRevenue.toStringAsFixed(0)}',
                        subtitle: '$totalOrders non-cancelled orders',
                        icon: Icons.payments_outlined,
                        accentColor: AVRColors.primaryGreen,
                      ),
                      DashboardStatCard(
                        title: 'Net Profit',
                        value: '₹${netProfit.toStringAsFixed(0)}',
                        subtitle:
                            'COGS ₹${cogs.toStringAsFixed(0)} • Exp ₹${totalExpenses.toStringAsFixed(0)}',
                        icon: Icons.trending_up_rounded,
                        accentColor: netProfit >= 0
                            ? AVRColors.success
                            : AVRColors.danger,
                      ),
                      DashboardStatCard(
                        title: 'Inventory Retail Value',
                        value: '₹${totalRetailVal.toStringAsFixed(0)}',
                        subtitle: '$totalUnits available units',
                        icon: Icons.inventory_2_outlined,
                        accentColor: AVRColors.deepEmerald,
                      ),
                      DashboardStatCard(
                        title: 'Average Order Value',
                        value: '₹${avgOrder.toStringAsFixed(0)}',
                        subtitle:
                            '${_intVal(_dashboard['lowStockAlerts'])} low stock alerts',
                        icon: Icons.shopping_bag_outlined,
                        accentColor: AVRColors.terracotta,
                      ),
                    ];
                    return GridView.count(
                      crossAxisCount: cols,
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      mainAxisSpacing: 12,
                      crossAxisSpacing: 12,
                      childAspectRatio: cols == 4 ? 1.8 : 2.1,
                      children: cards,
                    );
                  },
                ),
                const SizedBox(height: 20),
                FilterBar<String>(
                  options: const [
                    FilterOption(
                      value: 'sales',
                      label: 'Sales & Top Plants',
                      icon: Icons.bar_chart_rounded,
                    ),
                    FilterOption(
                      value: 'inventory',
                      label: 'Inventory Valuation',
                      icon: Icons.inventory_2_outlined,
                    ),
                    FilterOption(
                      value: 'customers',
                      label: 'Customer Reports',
                      icon: Icons.people_outline,
                    ),
                    FilterOption(
                      value: 'expenses',
                      label: 'Expenses & P&L',
                      icon: Icons.account_balance_wallet_outlined,
                    ),
                  ],
                  selected: _activeSection,
                  onSelected: (v) => setState(() => _activeSection = v),
                ),
                const SizedBox(height: 16),
                if (_activeSection == 'sales') _buildSalesTab(totalRevenue),
                if (_activeSection == 'inventory') _buildInventoryTab(),
                if (_activeSection == 'customers') _buildCustomersTab(),
                if (_activeSection == 'expenses') _buildExpensesTab(),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
