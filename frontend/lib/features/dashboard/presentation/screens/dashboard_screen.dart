import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../../core/data/avr_repositories.dart';
import '../../../../core/localization/app_strings.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/enterprise_components.dart';
import '../../../../core/widgets/realtime_calendar_widget.dart';
import '../../../auth/data/providers/auth_provider.dart';
import '../../../customer/data/providers/offers_provider.dart';
import '../../../inventory/data/providers/owner_inventory_provider.dart';
import '../../../order/data/providers/order_provider.dart';

// ─────────────────────────────────────────────────────────────────────────────
// Enterprise Dashboard Screen — Real-Time KPIs, Sales Chart & Operations Overview
// ─────────────────────────────────────────────────────────────────────────────

class DashboardScreen extends ConsumerStatefulWidget {
  const DashboardScreen({super.key});

  @override
  ConsumerState<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends ConsumerState<DashboardScreen> {
  String _selectedRange = 'month';
  Map<String, dynamic>? _filteredReport;
  List<Map<String, dynamic>> _salesSeries = [];
  List<Map<String, dynamic>> _lowStockItems = [];
  int _pendingDeliveriesCount = 0;
  bool _loadingReport = false;
  String? _reportError;

  @override
  void initState() {
    super.initState();
    Future.microtask(_loadDashboardData);
  }

  Future<void> _loadDashboardData() async {
    final role = ref.read(authStateProvider).role ?? 'customer';
    if (role == 'customer' || role == 'delivery_agent') return;
    if (mounted) {
      setState(() {
        _loadingReport = true;
        _reportError = null;
      });
    }
    try {
      final reportRepo = ref.read(reportRepositoryProvider);
      final invRepo = ref.read(inventoryRepositoryProvider);
      final delivRepo = ref.read(deliveryRepositoryProvider);

      final futures = await Future.wait<dynamic>([
        if (role != 'staff')
          reportRepo.dashboard(range: _selectedRange)
        else
          ref.read(managementRepositoryProvider).dashboardSnapshot(),
        if (role != 'staff') reportRepo.sales(range: _selectedRange) else Future.value(<Map<String, dynamic>>[]),
        invRepo.lowStock(),
        delivRepo.all(),
      ]);

      final dash = Map<String, dynamic>.from(futures[0] as Map);
      final sales = List<Map<String, dynamic>>.from(futures[1] as List);
      final lowStock = List<Map<String, dynamic>>.from(futures[2] as List);
      final allDeliveries = List<Map<String, dynamic>>.from(futures[3] as List);
      final pendingDel = allDeliveries
          .where((d) => ['assigned', 'picked_up', 'in_transit'].contains((d['status'] ?? '').toString()))
          .length;

      if (mounted) {
        setState(() {
          _filteredReport = dash;
          _salesSeries = sales;
          _lowStockItems = lowStock;
          _pendingDeliveriesCount = pendingDel;
          _loadingReport = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _reportError = e.toString().replaceFirst('Exception: ', '');
          _loadingReport = false;
        });
      }
    }
  }

  Future<void> _refreshAll() async {
    ref.invalidate(ordersListProvider);
    ref.invalidate(ownerOffersProvider);
    ref.invalidate(ownerInventoryOverviewProvider);
    ref.invalidate(notificationsProvider);
    ref.invalidate(deliveriesProvider);
    await _loadDashboardData();
  }

  double _numVal(dynamic v) => double.tryParse((v ?? 0).toString()) ?? 0.0;
  int _intVal(dynamic v) => int.tryParse((v ?? 0).toString()) ?? 0;

  @override
  Widget build(BuildContext context) {
    final authState = ref.watch(authStateProvider);
    final role = authState.role ?? 'customer';
    final isOpsRole = role != 'customer' && role != 'delivery_agent';
    final lang = ref.watch(appLanguageProvider);
    final theme = Theme.of(context);
    final border = theme.dividerTheme.color ?? AVRColors.enterpriseBorder;
    final width = MediaQuery.of(context).size.width;
    final isDesktop = width >= 960;

    return RefreshIndicator(
      color: AVRColors.primaryGreen,
      onRefresh: _refreshAll,
      child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        child: EnterprisePageContainer(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // ── Welcome Header & Actions ───────────────────────────────────
              Wrap(
                spacing: 12,
                runSpacing: 12,
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${ref.tr('namaste_greeting')} ${authState.firstName ?? ref.tr('grower_name')}',
                        style: AVRTextStyles.headlineMedium,
                      ),
                      const SizedBox(height: 2),
                      Text(
                        _getRoleSubtitle(role, lang),
                        style: AVRTextStyles.bodySmall.copyWith(color: AVRColors.enterpriseTextSecondary),
                      ),
                    ],
                  ),
                  if (isOpsRole)
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        OutlinedButton.icon(
                          onPressed: _refreshAll,
                          icon: const Icon(Icons.refresh_rounded, size: 17),
                          label: const Text('Refresh'),
                        ),
                        PrimaryButton(
                          label: 'Add Plant',
                          icon: Icons.add_rounded,
                          onPressed: () => context.go('/manage-plants'),
                        ),
                      ],
                    ),
                ],
              ),
              const SizedBox(height: 16),

              // ── Date Filter Bar (For Management Roles) ─────────────────────
              if (isOpsRole && role != 'staff') ...[
                FilterBar<String>(
                  selected: _selectedRange,
                  options: const [
                    FilterOption(value: 'today', label: 'Today'),
                    FilterOption(value: 'week', label: 'Last 7 Days'),
                    FilterOption(value: 'month', label: 'This Month'),
                    FilterOption(value: 'year', label: 'This Year'),
                    FilterOption(value: 'all', label: 'All Time'),
                  ],
                  onSelected: (val) {
                    setState(() => _selectedRange = val);
                    _loadDashboardData();
                  },
                  trailing: _loadingReport
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2, color: AVRColors.primaryGreen),
                        )
                      : null,
                ),
                const SizedBox(height: 18),
              ],

              if (_reportError != null && isOpsRole)
                Padding(
                  padding: const EdgeInsets.only(bottom: 16),
                  child: ErrorStateWidget(
                    title: 'Some metrics could not be loaded',
                    message: _reportError!,
                    onRetry: _loadDashboardData,
                  ),
                ),

              // ── KPI Cards Grid ─────────────────────────────────────────────
              _buildKpiSection(role),
              const SizedBox(height: 22),

              // ── Operations Quick Navigation Row ────────────────────────────
              if (isOpsRole) ...[
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.88),
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: AVRColors.glassBorder),
                    boxShadow: [
                      BoxShadow(
                        color: AVRColors.deepForest.withValues(alpha: 0.04),
                        blurRadius: 12,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                  child: Wrap(
                    spacing: 10,
                    runSpacing: 10,
                    children: [
                      _quickActionButton(Icons.local_florist_outlined, 'Plants Catalog', () => context.go('/manage-plants')),
                      _quickActionButton(Icons.inventory_2_outlined, 'Adjust Stock', () => context.go('/inventory')),
                      _quickActionButton(Icons.store_outlined, 'Suppliers & POs', () => context.go('/suppliers')),
                      _quickActionButton(Icons.people_outline, 'Customers', () => context.go('/customers')),
                      _quickActionButton(Icons.payments_outlined, 'Billing & GST', () => context.go('/billing')),
                      _quickActionButton(Icons.campaign_outlined, 'Offers', () => context.go('/owner/offers')),
                      if (role != 'staff')
                        _quickActionButton(Icons.badge_outlined, 'Employees', () => context.go('/employees')),
                      if (role != 'staff')
                        _quickActionButton(Icons.bar_chart_rounded, 'Analytics', () => context.go('/reports')),
                    ],
                  ),
                ),
                const SizedBox(height: 22),
              ],

              // ── Analytics Chart + Low-Stock Alerts (Desktop Split) ─────────
              if (isOpsRole && role != 'staff') ...[
                if (isDesktop)
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(flex: 6, child: _buildSalesChartCard(theme, border)),
                      const SizedBox(width: 16),
                      Expanded(flex: 4, child: _buildLowStockAlertsCard(theme, border)),
                    ],
                  )
                else ...[
                  _buildSalesChartCard(theme, border),
                  const SizedBox(height: 16),
                  _buildLowStockAlertsCard(theme, border),
                ],
                const SizedBox(height: 22),
              ],

              // ── Recent Transactions / Orders Table ─────────────────────────
              SectionHeader(
                title: ref.tr('recent_orders'),
                subtitle: 'Latest customer & nursery commercial transactions',
                actionLabel: 'View All Orders',
                onAction: () => context.go('/orders'),
              ),
              const SizedBox(height: 10),
              _buildRecentOrdersSection(),
              const SizedBox(height: 22),

              // ── Top Plants + Supply Prebookings + Calendar ─────────────────
              if (isOpsRole) ...[
                if (isDesktop)
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(child: _buildTopSellingCard(theme, border)),
                      const SizedBox(width: 16),
                      Expanded(child: _buildPrebookingsSummaryCard(theme, border)),
                    ],
                  )
                else ...[
                  _buildTopSellingCard(theme, border),
                  const SizedBox(height: 16),
                  _buildPrebookingsSummaryCard(theme, border),
                ],
                const SizedBox(height: 22),
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: theme.cardTheme.color ?? AVRColors.whiteSurface,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: border),
                  ),
                  child: const RealtimeCalendarWidget(mode: CalendarViewMode.owner),
                ),
              ],
              const SizedBox(height: 32),
            ],
          ),
        ),
      ),
    );
  }

  Widget _quickActionButton(IconData icon, String label, VoidCallback onTap) {
    return OutlinedButton.icon(
      onPressed: onTap,
      icon: Icon(icon, size: 16),
      label: Text(label, style: const TextStyle(fontSize: 12.5)),
    );
  }

  Widget _buildKpiSection(String role) {
    final cards = _buildKpiCards(role);
    return LayoutBuilder(
      builder: (context, constraints) {
        final w = constraints.maxWidth;
        final cols = w >= 1080 ? 3 : (w >= 620 ? 2 : 1);
        final ratio = w >= 1080 ? 2.15 : (w >= 620 ? 2.0 : 2.55);

        return GridView.count(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          crossAxisCount: cols,
          crossAxisSpacing: 14,
          mainAxisSpacing: 14,
          childAspectRatio: ratio,
          children: cards,
        );
      },
    );
  }

  List<Widget> _buildKpiCards(String role) {
    if (role == 'customer') {
      final orders = ref.watch(ordersListProvider).value ?? [];
      final activeCount = orders.where((o) => o.status != 'delivered' && o.status != 'cancelled').length;
      final completed = orders.where((o) => o.status == 'delivered').length;
      final spent = orders.where((o) => o.status != 'cancelled').fold<double>(0.0, (s, o) => s + o.totalAmount);
      return [
        DashboardStatCard(
          title: 'Total Orders',
          value: '${orders.length}',
          subtitle: 'Placed across nurseries',
          icon: Icons.receipt_long_outlined,
          onTap: () => context.go('/orders'),
        ),
        DashboardStatCard(
          title: 'Active Orders',
          value: '$activeCount',
          subtitle: 'In fulfillment or transit',
          icon: Icons.local_shipping_outlined,
          accentColor: AVRColors.warning,
          onTap: () => context.go('/orders'),
        ),
        DashboardStatCard(
          title: 'Total Spend',
          value: '₹${spent.toStringAsFixed(0)}',
          subtitle: '$completed orders delivered',
          icon: Icons.account_balance_wallet_outlined,
          accentColor: AVRColors.success,
        ),
      ];
    }

    if (role == 'delivery_agent') {
      final deliveries = ref.watch(deliveriesProvider).value ?? [];
      final delivered = deliveries.where((d) => d['status'] == 'delivered').length;
      final pending = deliveries
          .where((d) => ['assigned', 'picked_up', 'in_transit'].contains(d['status']))
          .length;
      return [
        DashboardStatCard(
          title: 'Assigned Deliveries',
          value: '${deliveries.length}',
          subtitle: 'All assigned tasks',
          icon: Icons.local_shipping_outlined,
          onTap: () => context.go('/deliveries'),
        ),
        DashboardStatCard(
          title: 'Pending Dispatch',
          value: '$pending',
          subtitle: 'Awaiting completion',
          icon: Icons.pending_actions_rounded,
          accentColor: AVRColors.warning,
          onTap: () => context.go('/deliveries'),
        ),
        DashboardStatCard(
          title: 'Completed',
          value: '$delivered',
          subtitle: 'Delivered with POD',
          icon: Icons.check_circle_outline_rounded,
          accentColor: AVRColors.success,
        ),
      ];
    }

    // Owner / Manager / Staff
    final overview = ref.watch(ownerInventoryOverviewProvider).value;
    final allOrders = ref.watch(ordersListProvider).value ?? [];
    final pendingOrdersCount = allOrders
        .where((o) => o.status == 'pending' || o.status == 'requested')
        .length;
    final data = _filteredReport ?? {};
    final totalRevenue = role == 'staff'
        ? _numVal(data['sales_today'])
        : _numVal(data['totalRevenue']);
    final totalOrders = role == 'staff'
        ? _intVal(data['orders_today'])
        : _intVal(data['totalOrders']);
    final totalPlants = role == 'staff'
        ? _intVal(data['products'])
        : _intVal(data['totalPlants']);
    final lowStockAlerts = role == 'staff'
        ? _intVal(data['low_stock'])
        : _intVal(data['lowStockAlerts']);
    final totalCustomers = role == 'staff'
        ? _intVal(data['total_customers'])
        : _intVal(data['totalCustomers']);

    return [
      DashboardStatCard(
        title: role == 'staff' ? "Today's Revenue" : 'Total Revenue',
        value: '₹${totalRevenue.toStringAsFixed(0)}',
        subtitle: '$totalOrders non-cancelled orders',
        icon: Icons.currency_rupee_rounded,
        onTap: role == 'staff' ? () => context.go('/orders') : () => context.go('/reports'),
      ),
      DashboardStatCard(
        title: 'Pending Orders',
        value: '$pendingOrdersCount',
        subtitle: '${allOrders.isNotEmpty ? allOrders.length : totalOrders} total orders',
        icon: Icons.pending_actions_rounded,
        accentColor: AVRColors.warning,
        onTap: () => context.go('/orders'),
      ),
      DashboardStatCard(
        title: 'Product Count',
        value: '$totalPlants',
        subtitle: 'Ready stock: ${_formatNum(overview?.totalReadyStock ?? 0)} units',
        icon: Icons.eco_outlined,
        accentColor: AVRColors.primaryEmerald,
        onTap: () => context.go('/manage-plants'),
      ),
      DashboardStatCard(
        title: 'Low Stock Alerts',
        value: '$lowStockAlerts',
        subtitle: lowStockAlerts > 0 ? 'Reorder attention needed' : 'All items above threshold',
        icon: Icons.warning_amber_rounded,
        accentColor: lowStockAlerts > 0 ? AVRColors.error : AVRColors.success,
        onTap: () => context.go('/inventory'),
      ),
      DashboardStatCard(
        title: 'Total Customers',
        value: '$totalCustomers',
        subtitle: 'Pending deliveries: $_pendingDeliveriesCount',
        icon: Icons.people_outline_rounded,
        accentColor: AVRColors.deepForest,
        onTap: () => context.go('/customers'),
      ),
      DashboardStatCard(
        title: 'Pre-Booked Supply',
        value: _formatNum(overview?.totalPrebookedQuantity ?? 0),
        subtitle: '${overview?.pendingPrebookingsCount ?? 0} pending approvals',
        icon: Icons.bookmark_added_outlined,
        accentColor: AVRColors.terracotta,
        onTap: () => context.go('/inventory'),
      ),
    ];
  }

  Widget _buildSalesChartCard(ThemeData theme, Color border) {
    final points = _salesSeries.take(10).toList();
    final maxY = points.fold<double>(
      100,
      (prev, row) {
        final v = _numVal(row['total']);
        return v > prev ? v : prev;
      },
    );

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.88),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AVRColors.glassBorder),
        boxShadow: [
          BoxShadow(
            color: AVRColors.deepForest.withValues(alpha: 0.04),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SectionHeader(
            title: 'Sales Analytics',
            subtitle: 'Daily revenue trend ($_selectedRange)',
            actionLabel: 'Full Report',
            onAction: () => context.go('/reports'),
          ),
          const SizedBox(height: 16),
          if (points.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 36),
              child: Center(
                child: Text(
                  'No sales transactions recorded in this period.',
                  style: TextStyle(color: AVRColors.enterpriseTextSecondary, fontSize: 13),
                ),
              ),
            )
          else
            SizedBox(
              height: 220,
              child: BarChart(
                BarChartData(
                  alignment: BarChartAlignment.spaceAround,
                  maxY: maxY * 1.18,
                  gridData: FlGridData(
                    show: true,
                    drawVerticalLine: false,
                    getDrawingHorizontalLine: (_) => FlLine(color: border, strokeWidth: 1),
                  ),
                  borderData: FlBorderData(show: false),
                  titlesData: FlTitlesData(
                    topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                    rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                    leftTitles: AxisTitles(
                      sideTitles: SideTitles(
                        showTitles: true,
                        reservedSize: 48,
                        getTitlesWidget: (val, meta) => Text(
                          '₹${val.toInt()}',
                          style: const TextStyle(fontSize: 10, color: AVRColors.enterpriseTextSecondary),
                        ),
                      ),
                    ),
                    bottomTitles: AxisTitles(
                      sideTitles: SideTitles(
                        showTitles: true,
                        getTitlesWidget: (val, meta) {
                          final idx = val.toInt();
                          if (idx < 0 || idx >= points.length) return const SizedBox.shrink();
                          final rawDate = (points[idx]['date'] ?? '').toString().split('T').first;
                          final label = rawDate.length >= 10 ? rawDate.substring(5) : rawDate;
                          return Padding(
                            padding: const EdgeInsets.only(top: 6),
                            child: Text(label, style: const TextStyle(fontSize: 10, color: AVRColors.enterpriseTextSecondary)),
                          );
                        },
                      ),
                    ),
                  ),
                  barGroups: [
                    for (int i = 0; i < points.length; i++)
                      BarChartGroupData(
                        x: i,
                        barRods: [
                          BarChartRodData(
                            toY: _numVal(points[i]['total']),
                            color: AVRColors.primaryGreen,
                            width: points.length <= 5 ? 24 : 14,
                            borderRadius: const BorderRadius.vertical(top: Radius.circular(6)),
                          ),
                        ],
                      ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildLowStockAlertsCard(ThemeData theme, Color border) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.88),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AVRColors.glassBorder),
        boxShadow: [
          BoxShadow(
            color: AVRColors.deepForest.withValues(alpha: 0.04),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SectionHeader(
            title: 'Low Stock Alerts',
            subtitle: '${_lowStockItems.length} SKUs at or below threshold',
            actionLabel: 'Manage',
            onAction: () => context.go('/suppliers'),
          ),
          const SizedBox(height: 12),
          if (_lowStockItems.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 28),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.check_circle_outline_rounded, color: AVRColors.success, size: 20),
                  SizedBox(width: 8),
                  Text('All inventory levels are healthy', style: TextStyle(color: AVRColors.enterpriseTextSecondary)),
                ],
              ),
            )
          else
            Column(
              children: _lowStockItems.take(5).map((item) {
                return ListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  leading: Container(
                    width: 34,
                    height: 34,
                    decoration: BoxDecoration(
                      color: AVRColors.warning.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: const Icon(Icons.warning_amber_rounded, color: AVRColors.warning, size: 18),
                  ),
                  title: Text(
                    item['common_name']?.toString() ?? 'Plant',
                    style: AVRTextStyles.titleSmall,
                    overflow: TextOverflow.ellipsis,
                  ),
                  subtitle: Text(
                    '${item['location_name'] ?? ''} • Threshold: ${item['low_stock_threshold'] ?? 10}',
                    style: AVRTextStyles.bodySmall.copyWith(color: AVRColors.enterpriseTextSecondary),
                  ),
                  trailing: StatusBadge(status: 'low_stock'),
                );
              }).toList(),
            ),
        ],
      ),
    );
  }

  Widget _buildRecentOrdersSection() {
    final ordersAsync = ref.watch(ordersListProvider);

    return ordersAsync.when(
      loading: () => const Padding(
        padding: EdgeInsets.all(24),
        child: LoadingStateWidget(message: 'Loading recent transactions...'),
      ),
      error: (e, _) => ErrorStateWidget(
        message: '$e',
        onRetry: () => ref.invalidate(ordersListProvider),
      ),
      data: (orders) {
        final recent = orders.take(6).toList();
        return DataTableWidget<OrderRecord>(
          items: recent,
          emptyIcon: Icons.receipt_long_outlined,
          emptyTitle: ref.tr('no_nursery_orders_yet'),
          emptySubtitle: ref.tr('orders_auto_appear'),
          onRowTap: (order) => context.push('/orders/${order.id}'),
          columns: [
            EnterpriseColumn<OrderRecord>(
              label: 'ORDER #',
              cellBuilder: (o) => Text(
                o.orderNumber,
                style: AVRTextStyles.titleSmall.copyWith(color: AVRColors.primaryGreen),
              ),
            ),
            EnterpriseColumn<OrderRecord>(
              label: 'CUSTOMER / BRANCH',
              cellBuilder: (o) => Text(o.customerName ?? o.locationName, overflow: TextOverflow.ellipsis),
            ),
            EnterpriseColumn<OrderRecord>(
              label: 'STATUS',
              cellBuilder: (o) => StatusBadge(status: o.status),
            ),
            EnterpriseColumn<OrderRecord>(
              label: 'AMOUNT',
              numeric: true,
              cellBuilder: (o) => Text(
                '₹${o.totalAmount.toStringAsFixed(0)}',
                style: AVRTextStyles.titleSmall,
              ),
            ),
            EnterpriseColumn<OrderRecord>(
              label: 'ACTION',
              cellBuilder: (o) => TextButton(
                onPressed: () => context.push('/orders/${o.id}'),
                child: const Text('Inspect'),
              ),
            ),
          ],
          mobileCardBuilder: (context, order) {
            return Card(
              child: ListTile(
                onTap: () => context.push('/orders/${order.id}'),
                leading: Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(
                    color: AVRColors.enterpriseGreenSurface,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Icon(Icons.receipt_long_outlined, color: AVRColors.primaryGreen, size: 19),
                ),
                title: Text(order.orderNumber, style: AVRTextStyles.titleSmall),
                subtitle: Text(
                  order.customerName ?? order.locationName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                trailing: Column(
                  mainAxisSize: MainAxisSize.min,
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      '₹${order.totalAmount.toStringAsFixed(0)}',
                      style: AVRTextStyles.titleSmall.copyWith(color: AVRColors.primaryGreen),
                    ),
                    const SizedBox(height: 2),
                    StatusBadge(status: order.status),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildTopSellingCard(ThemeData theme, Color border) {
    final topSelling = (_filteredReport?['topSellingPlants'] as List<dynamic>? ?? []);
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.88),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AVRColors.glassBorder),
        boxShadow: [
          BoxShadow(
            color: AVRColors.deepForest.withValues(alpha: 0.04),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SectionHeader(
            title: ref.tr('top_selling_plants'),
            actionLabel: 'Catalog',
            onAction: () => context.go('/manage-plants'),
          ),
          const SizedBox(height: 12),
          if (topSelling.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 20),
              child: Text(
                'No plant sales recorded in this period.',
                style: TextStyle(color: AVRColors.enterpriseTextSecondary, fontSize: 12.5),
              ),
            )
          else
            Column(
              children: topSelling.take(5).map((entry) {
                final m = Map<String, dynamic>.from(entry as Map);
                final name = m['common_name']?.toString() ?? 'Plant';
                final units = m['units_sold'] ?? 0;
                final rev = _numVal(m['revenue']);
                return ListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.eco_outlined, color: AVRColors.primaryGreen),
                  title: Text(name, style: AVRTextStyles.titleSmall, overflow: TextOverflow.ellipsis),
                  subtitle: Text('$units units sold'),
                  trailing: Text(
                    '₹${rev.toStringAsFixed(0)}',
                    style: AVRTextStyles.titleSmall.copyWith(color: AVRColors.primaryGreen),
                  ),
                );
              }).toList(),
            ),
        ],
      ),
    );
  }

  Widget _buildPrebookingsSummaryCard(ThemeData theme, Color border) {
    final overviewAsync = ref.watch(ownerInventoryOverviewProvider);
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.88),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AVRColors.glassBorder),
        boxShadow: [
          BoxShadow(
            color: AVRColors.deepForest.withValues(alpha: 0.04),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SectionHeader(
            title: ref.tr('tab_prebookings'),
            actionLabel: 'Inventory',
            onAction: () => context.go('/inventory'),
          ),
          const SizedBox(height: 12),
          overviewAsync.when(
            loading: () => const LoadingStateWidget(),
            error: (e, _) => Text('$e', style: const TextStyle(color: AVRColors.error, fontSize: 12)),
            data: (overview) {
              if (overview.recentPrebookings.isEmpty) {
                return const Padding(
                  padding: EdgeInsets.symmetric(vertical: 20),
                  child: Text(
                    'No active pre-bookings awaiting approval.',
                    style: TextStyle(color: AVRColors.enterpriseTextSecondary, fontSize: 12.5),
                  ),
                );
              }
              return Column(
                children: overview.recentPrebookings.take(4).map((b) {
                  return ListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(Icons.bookmark_added_outlined, color: AVRColors.terracotta),
                    title: Text('${b.farmerName} • ${b.totalPlants} plants', style: AVRTextStyles.titleSmall),
                    subtitle: Text('Ready: ${b.expectedReadyDate} • ₹${b.totalAmount.toStringAsFixed(0)}'),
                    trailing: StatusBadge(status: b.status),
                  );
                }).toList(),
              );
            },
          ),
        ],
      ),
    );
  }

  String _formatNum(int num) {
    if (num >= 100000) return '${(num / 100000).toStringAsFixed(1)}L';
    if (num >= 1000) return '${(num / 1000).toStringAsFixed(1)}K';
    return num.toString();
  }

  String _getRoleSubtitle(String role, AppLanguage lang) {
    switch (role) {
      case 'owner':
        return ref.tr('role_owner_title');
      case 'manager':
        return ref.tr('branch_manager');
      case 'staff':
        return ref.tr('nursery_staff');
      case 'delivery_agent':
        return ref.tr('delivery_fleet');
      default:
        return ref.tr('commercial_grower');
    }
  }
}
