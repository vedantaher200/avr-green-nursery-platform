import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:go_router/go_router.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/avr_widgets.dart';
import '../../../../core/data/avr_repositories.dart';
import '../../../../core/localization/app_strings.dart';
import '../../../auth/data/providers/auth_provider.dart';
import '../../../order/data/providers/order_provider.dart';
import '../../../inventory/data/providers/owner_inventory_provider.dart';
import '../../../customer/data/providers/offers_provider.dart';
import '../../../../core/widgets/realtime_calendar_widget.dart';

// Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬
// Dashboard Screen Ã¢â‚¬â€ Mobile-First Nursery Business Dashboard (Connected to Backend)
// Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬

class DashboardScreen extends ConsumerStatefulWidget {
  const DashboardScreen({super.key});

  @override
  ConsumerState<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends ConsumerState<DashboardScreen> {
  String _selectedRange = 'month';
  Map<String, dynamic>? _filteredReport;
  bool _loadingReport = false;

  @override
  void initState() {
    super.initState();
    Future.microtask(_loadFilteredReport);
  }

  Future<void> _loadFilteredReport() async {
    final role = ref.read(authStateProvider).role ?? 'customer';
    if (role == 'customer' || role == 'delivery_agent') return;
    if (mounted) setState(() => _loadingReport = true);
    try {
      final data = await ref.read(reportRepositoryProvider).dashboard(range: _selectedRange);
      if (mounted) setState(() => _filteredReport = data);
    } catch (_) {
      // Keep provider state if call fails
    } finally {
      if (mounted) setState(() => _loadingReport = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final authState = ref.watch(authStateProvider);
    final role = authState.role ?? 'customer';
    final ownerOffersAsync = ref.watch(ownerOffersProvider);
    final notificationsAsync = ref.watch(notificationsProvider);
    final unreadCount = notificationsAsync.value
            ?.where((n) => n['is_read'] != true)
            .length ??
        0;

    return Scaffold(
      backgroundColor: AVRColors.backgroundLight,
      body: RefreshIndicator(
        color: AVRColors.forestGreen,
        onRefresh: () async {
          ref.invalidate(reportDashboardProvider);
          ref.invalidate(ordersListProvider);
          ref.invalidate(ownerOffersProvider);
          ref.invalidate(ownerInventoryOverviewProvider);
          ref.invalidate(notificationsProvider);
          ref.invalidate(deliveriesProvider);
          await _loadFilteredReport();
        },
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 960),
            child: CustomScrollView(
              slivers: [
                // Ã¢â€â‚¬Ã¢â€â‚¬ Mobile-First Header Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬
                SliverAppBar(
                  expandedHeight: 130,
                  floating: false,
                  pinned: true,
                  elevation: 0,
                  backgroundColor: Colors.white,
                  surfaceTintColor: Colors.transparent,
                  flexibleSpace: FlexibleSpaceBar(
                    background: Container(
                      decoration: const BoxDecoration(
                        gradient: AVRColors.primaryGradient,
                      ),
                      padding: const EdgeInsets.fromLTRB(16, 48, 16, 16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text('${ref.tr('namaste_greeting')} ${authState.firstName ?? ref.tr('grower_name')} 🌱',
                                    style: AVRTextStyles.headlineSmall.copyWith(
                                      color: Colors.white,
                                      fontWeight: FontWeight.w700,
                                      fontSize: 18,
                                    ),
                                  ).animate().fadeIn(duration: 400.ms),
                                  const SizedBox(height: 2),
                                  Text(
                                    _getRoleTitle(role, ref.watch(appLanguageProvider)),
                                    style: AVRTextStyles.bodyMedium.copyWith(color: Colors.white70, fontSize: 13),
                                  ).animate().fadeIn(delay: 150.ms),
                                ],
                              ),
                              Container(
                                decoration: BoxDecoration(
                                  color: Colors.white.withValues(alpha: 0.15),
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: Stack(
                                  children: [
                                    IconButton(
                                      icon: const Icon(Icons.notifications_outlined, color: Colors.white, size: 20),
                                      tooltip: 'Notifications',
                                      onPressed: () => context.push('/notifications'),
                                    ),
                                    if (unreadCount > 0)
                                      Positioned(
                                        right: 6,
                                        top: 6,
                                        child: Container(
                                          padding: const EdgeInsets.all(3),
                                          decoration: const BoxDecoration(
                                            color: AVRColors.terracotta,
                                            shape: BoxShape.circle,
                                          ),
                                          constraints: const BoxConstraints(minWidth: 16, minHeight: 16),
                                          child: Text(
                                            unreadCount > 9 ? '9+' : '$unreadCount',
                                            textAlign: TextAlign.center,
                                            style: const TextStyle(color: Colors.white, fontSize: 9, fontWeight: FontWeight.bold),
                                          ),
                                        ),
                                      ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                ),

                // Ã¢â€â‚¬Ã¢â€â‚¬ Nursery Quick Action Chips (For Owner / Manager / Staff) Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬
                if (role != 'customer' && role != 'delivery_agent') ...[
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
                      child: SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: Row(
                          children: [
                            _buildQuickActionChip(
                              icon: Icons.eco_outlined,
                              label: 'Manage Plants',
                              color: AVRColors.forestGreen,
                              onTap: () => context.push('/manage-plants'),
                            ),
                            const SizedBox(width: 8),
                            _buildQuickActionChip(
                              icon: Icons.people_outline,
                              label: 'Customers',
                              color: AVRColors.forestGreenDark,
                              onTap: () => context.push('/customers'),
                            ),
                            const SizedBox(width: 8),
                            _buildQuickActionChip(
                              icon: Icons.badge_outlined,
                              label: 'Employees',
                              color: AVRColors.terracotta,
                              onTap: () => context.push('/employees'),
                            ),
                            const SizedBox(width: 8),
                            _buildQuickActionChip(
                              icon: Icons.local_shipping_outlined,
                              label: 'Suppliers & POs',
                              color: AVRColors.warning,
                              onTap: () => context.push('/suppliers'),
                            ),
                            const SizedBox(width: 8),
                            _buildQuickActionChip(
                              icon: Icons.receipt_outlined,
                              label: 'Billing & GST',
                              color: AVRColors.forestGreen,
                              onTap: () => context.push('/billing'),
                            ),
                            const SizedBox(width: 8),
                            _buildQuickActionChip(
                              icon: Icons.campaign_outlined,
                              label: ref.tr('quick_action_create_offer'),
                              color: AVRColors.warning,
                              onTap: () => context.push('/owner/offers'),
                            ),
                            const SizedBox(width: 8),
                            _buildQuickActionChip(
                              icon: Icons.inventory_2_outlined,
                              label: ref.tr('quick_action_stock_adjust'),
                              color: AVRColors.terracotta,
                              onTap: () => context.push('/inventory'),
                            ),
                            const SizedBox(width: 8),
                            _buildQuickActionChip(
                              icon: Icons.settings_outlined,
                              label: 'Settings',
                              color: AVRColors.forestGreenDark,
                              onTap: () => context.push('/settings'),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                      child: SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: Row(
                          children: [
                            const Text('Period: ', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: AVRColors.textSecondary)),
                            const SizedBox(width: 6),
                            for (final entry in const [
                              ('today', 'Today'),
                              ('week', '7 Days'),
                              ('month', '30 Days'),
                              ('year', 'This Year'),
                              ('all', 'All Time'),
                            ]) ...[
                              ChoiceChip(
                                label: Text(entry.$2, style: const TextStyle(fontSize: 11.5)),
                                selected: _selectedRange == entry.$1,
                                selectedColor: AVRColors.forestGreenSurface,
                                onSelected: (_) {
                                  if (_selectedRange != entry.$1) {
                                    setState(() => _selectedRange = entry.$1);
                                    _loadFilteredReport();
                                  }
                                },
                              ),
                              const SizedBox(width: 6),
                            ],
                            if (_loadingReport)
                              const SizedBox(
                                width: 14,
                                height: 14,
                                child: CircularProgressIndicator(strokeWidth: 2, color: AVRColors.forestGreen),
                              ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],

                // Ã¢â€â‚¬Ã¢â€â‚¬ KPI Cards Grid Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬
                SliverPadding(
                  padding: const EdgeInsets.all(16),
                  sliver: SliverToBoxAdapter(
                    child: _buildKpiGrid(role),
                  ),
                ),

                // Ã¢â€â‚¬Ã¢â€â‚¬ Nursery Owner Supply Management Sections Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬
                if (role != 'customer' && role != 'delivery_agent') ...[
                  SliverToBoxAdapter(
                    child: AVRSectionHeader(
                      title: ref.tr('offers_campaigns_title'),
                      actionLabel: 'Manage All',
                      onActionTap: () => context.push('/owner/offers'),
                    ),
                  ),
                  SliverPadding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    sliver: SliverToBoxAdapter(
                      child: _buildOwnerOffersSummary(ownerOffersAsync),
                    ),
                  ),
                  const SliverToBoxAdapter(child: SizedBox(height: 14)),

                  SliverToBoxAdapter(
                    child: AVRSectionHeader(
                      title: ref.tr('tab_prebookings'),
                      actionLabel: 'Manage All',
                      onActionTap: () => context.push('/inventory'),
                    ),
                  ),
                  SliverPadding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    sliver: SliverToBoxAdapter(
                      child: _buildOwnerPrebookingsSection(),
                    ),
                  ),
                  const SliverToBoxAdapter(child: SizedBox(height: 14)),
                  SliverToBoxAdapter(
                    child: AVRSectionHeader(
                      title: ref.tr('tab_broadcasts'),
                      actionLabel: '+ Broadcast',
                      onActionTap: () => context.push('/inventory'),
                    ),
                  ),
                  SliverPadding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    sliver: SliverToBoxAdapter(
                      child: _buildOwnerAnnouncementsSection(),
                    ),
                  ),
                  const SliverToBoxAdapter(child: SizedBox(height: 14)),
                   const SliverToBoxAdapter(child: SizedBox(height: 14)),
                   // Market Demand Signals section
                   SliverToBoxAdapter(
                     child: AVRSectionHeader(
                       title: 'Market Demand Signals',
                       actionLabel: 'View All',
                       onActionTap: () => context.push('/inventory'),
                     ),
                   ),
                   SliverPadding(
                     padding: const EdgeInsets.symmetric(horizontal: 16),
                     sliver: SliverToBoxAdapter(
                       child: _buildDemandSignalsSection(),
                     ),
                   ),
                ],

                // Ã¢â€â‚¬Ã¢â€â‚¬ Recent Commercial Orders Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬
                // ── Real-time Production & Dispatch Calendar (Sections 33, 34) ────────
                const SliverToBoxAdapter(child: SizedBox(height: 14)),
                const SliverPadding(
                  padding: EdgeInsets.symmetric(horizontal: 16),
                  sliver: SliverToBoxAdapter(
                    child: RealtimeCalendarWidget(mode: CalendarViewMode.owner),
                  ),
                ),
                const SliverToBoxAdapter(child: SizedBox(height: 10)),

                SliverToBoxAdapter(
                  child: AVRSectionHeader(
                    title: ref.tr('recent_orders'),
                    actionLabel: 'View All',
                    onActionTap: () => context.push('/orders'),
                  ),
                ),
                SliverPadding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  sliver: SliverToBoxAdapter(
                    child: _buildRecentOrdersList(),
                  ),
                ),

                // Ã¢â€â‚¬Ã¢â€â‚¬ Top Selling Nursery Seedlings Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬
                const SliverToBoxAdapter(child: SizedBox(height: 16)),
                SliverToBoxAdapter(
                  child: AVRSectionHeader(
                    title: ref.tr('top_selling_plants'),
                    actionLabel: 'Catalog',
                    onActionTap: () => context.push('/catalog'),
                  ),
                ),
                SliverPadding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  sliver: SliverToBoxAdapter(
                    child: _buildTopProductsList(),
                  ),
                ),
                const SliverToBoxAdapter(child: SizedBox(height: 80)),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildQuickActionChip({
    required IconData icon,
    required String label,
    required Color color,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: color.withValues(alpha: 0.3)),
          boxShadow: [
            BoxShadow(color: Colors.black.withValues(alpha: 0.02), blurRadius: 4),
          ],
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 16, color: color),
            const SizedBox(width: 6),
            Text(label, style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12, color: color)),
          ],
        ),
      ),
    );
  }

  Widget _buildKpiGrid(String role) {
    final kpis = _getKpisForRole(role);
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        final crossAxisCount = width > 900 ? 4 : (width > 600 ? 3 : 2);
        // Adaptive child aspect ratio guaranteeing zero overflow at all mobile & desktop viewports
        final double childAspectRatio;
        if (width > 900) {
          childAspectRatio = 1.35;
        } else if (width > 600) {
          childAspectRatio = 1.22;
        } else if (width < 360) {
          childAspectRatio = 1.0;
        } else {
          childAspectRatio = 1.08;
        }

        return GridView.count(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          crossAxisCount: crossAxisCount,
          crossAxisSpacing: 10,
          mainAxisSpacing: 10,
          childAspectRatio: childAspectRatio,
          children: kpis
              .asMap()
              .entries
              .map((e) => e.value.animate(delay: (e.key * 50).ms))
              .toList(),
        );
      },
    );
  }

  List<Widget> _getKpisForRole(String role) {
    if (role == 'customer') {
      final orders = ref.watch(ordersListProvider).value ?? [];
      final activeCount = orders.where((o) => o.status != 'delivered' && o.status != 'cancelled').length;
      final completedCount = orders.where((o) => o.status == 'delivered').length;
      final totalSpent = orders
          .where((o) => o.status != 'cancelled')
          .fold<double>(0.0, (sum, o) => sum + o.totalAmount);
      return [
        AVRStatCard(
          title: 'My Orders',
          value: '${orders.length}',
          icon: Icons.receipt_long,
          color: AVRColors.forestGreen,
          subtitle: 'All placed orders',
          onTap: () => context.push('/orders'),
        ),
        AVRStatCard(
          title: 'Active Orders',
          value: '$activeCount',
          icon: Icons.local_shipping_outlined,
          color: AVRColors.forestGreenLight,
          subtitle: 'In fulfillment',
          onTap: () => context.push('/orders'),
        ),
        AVRStatCard(
          title: 'Completed',
          value: '$completedCount',
          icon: Icons.check_circle_outline,
          color: AVRColors.success,
          subtitle: 'Delivered batches',
          onTap: () => context.push('/orders'),
        ),
        AVRStatCard(
          title: 'Total Spend',
          value: '₹${totalSpent.toStringAsFixed(0)}',
          icon: Icons.account_balance_wallet_outlined,
          color: AVRColors.terracotta,
          subtitle: 'Non-cancelled total',
          onTap: () => context.push('/orders'),
        ),
      ];
    }
    if (role == 'delivery_agent') {
      final deliveries = ref.watch(deliveriesProvider).value ?? [];
      final deliveredCount = deliveries.where((d) => d['status'] == 'delivered').length;
      final activeCount = deliveries
          .where((d) => d['status'] == 'in_transit' || d['status'] == 'assigned' || d['status'] == 'picked_up')
          .length;
      final failedCount = deliveries.where((d) => d['status'] == 'failed').length;
      return [
        AVRStatCard(
          title: "Assigned Deliveries",
          value: '${deliveries.length}',
          icon: Icons.local_shipping,
          color: AVRColors.forestGreen,
          onTap: () => context.push('/deliveries'),
        ),
        AVRStatCard(
          title: 'Delivered',
          value: '$deliveredCount',
          icon: Icons.check_circle,
          color: AVRColors.success,
          onTap: () => context.push('/deliveries'),
        ),
        AVRStatCard(
          title: 'Active / Transit',
          value: '$activeCount',
          icon: Icons.pending_actions,
          color: AVRColors.warning,
          onTap: () => context.push('/deliveries'),
        ),
        AVRStatCard(
          title: 'Failed / Returned',
          value: '$failedCount',
          icon: Icons.report_problem_outlined,
          color: AVRColors.danger,
          onTap: () => context.push('/deliveries'),
        ),
      ];
    }

    // Owner / Manager default Ã¢â‚¬â€ Powered by live backend supply & inventory overview
    final report = _filteredReport ?? ref.watch(reportDashboardProvider).value;
    final overview = ref.watch(ownerInventoryOverviewProvider).value;
    final totalRevenue = ((report?['totalRevenue'] ?? 0) as num).toDouble();
    final totalOrders = ((report?['totalOrders'] ?? 0) as num).toInt();
    final totalPlants = ((report?['totalPlants'] ?? 0) as num).toInt();
    final lowStockAlerts = ((report?['lowStockAlerts'] ?? 0) as num).toInt();
    final totalCustomers = ((report?['totalCustomers'] ?? 0) as num).toInt();

    final String readyStockStr = overview != null ? _formatNum(overview.totalReadyStock) : '0';
    final String reservedStockStr = overview != null ? _formatNum(overview.totalReservedStock) : '0';
    final String prebookedStr = overview != null ? _formatNum(overview.totalPrebookedQuantity) : '0';

    return [
      AVRStatCard(
        title: "Period Revenue",
        value: '₹${totalRevenue.toStringAsFixed(0)}',
        icon: Icons.currency_rupee,
        gradient: AVRColors.primaryGradient,
        subtitle: '$totalOrders orders in range',
        onTap: () => context.push('/reports'),
      ),
      AVRStatCard(
        title: "Plant Varieties",
        value: '$totalPlants',
        icon: Icons.eco,
        color: AVRColors.forestGreen,
        subtitle: 'Ready stock: $readyStockStr',
        onTap: () => context.push('/manage-plants'),
      ),
      AVRStatCard(
        title: "Low Stock Alerts",
        value: '$lowStockAlerts',
        icon: Icons.warning_amber_rounded,
        color: lowStockAlerts > 0 ? AVRColors.danger : AVRColors.success,
        subtitle: lowStockAlerts > 0 ? 'Items need restock' : 'All items healthy',
        onTap: () => context.push('/inventory'),
      ),
      AVRStatCard(
        title: 'Customers',
        value: '$totalCustomers',
        icon: Icons.people_outline,
        color: AVRColors.forestGreenDark,
        subtitle: 'Reserved units: $reservedStockStr',
        onTap: () => context.push('/customers'),
      ),
      AVRStatCard(
        title: 'Pre-booked Qty',
        value: prebookedStr,
        icon: Icons.bookmark_added_outlined,
        color: AVRColors.terracotta,
        subtitle: '${overview?.pendingPrebookingsCount ?? 0} pending approval',
        onTap: () => context.push('/inventory'),
      ),
      AVRStatCard(
        title: 'Future Production',
        value: _formatNum(overview?.totalFutureProduction ?? 0),
        icon: Icons.schedule,
        gradient: AVRColors.terracottaGradient,
        subtitle: (overview?.expectedProductionDate?.isNotEmpty ?? false)
            ? 'Next: ${overview!.expectedProductionDate}'
            : 'Greenhouse plug-trays',
        onTap: () => context.push('/inventory'),
      ),
    ];
  }

  String _formatNum(int num) {
    if (num >= 100000) return '${(num / 100000).toStringAsFixed(1)}L';
    if (num >= 1000) return '${(num / 1000).toStringAsFixed(1)}K';
    return num.toString();
  }

  Widget _buildRecentOrdersList() {
    final ordersAsync = ref.watch(ordersListProvider);

    return ordersAsync.when(
      loading: () => const Center(
        child: Padding(
          padding: EdgeInsets.all(24),
          child: CircularProgressIndicator(color: AVRColors.forestGreen),
        ),
      ),
      error: (e, _) => Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: Colors.grey.shade200),
        ),
        child: Center(
          child: Text('Unable to load orders: $e', style: const TextStyle(fontSize: 12, color: AVRColors.error)),
        ),
      ),
      data: (orders) {
        if (orders.isEmpty) {
          return Container(
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: Colors.grey.shade200),
            ),
            child: Center(
              child: Column(
                children: [
                  const Icon(Icons.inbox_outlined, size: 36, color: Colors.grey),
                  const SizedBox(height: 8),
                  Text(ref.tr('no_nursery_orders_yet'), style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                  const SizedBox(height: 2),
                  Text(ref.tr('orders_auto_appear'), style: const TextStyle(fontSize: 11, color: Colors.grey)),
                ],
              ),
            ),
          );
        }

        final recent = orders.take(5).toList();
        return Column(
          children: recent.asMap().entries.map((entry) {
            final order = entry.value;
            return InkWell(
              onTap: () => context.push('/orders/${order.id}'),
              borderRadius: BorderRadius.circular(16),
              child: Container(
                margin: const EdgeInsets.only(bottom: 10),
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: Colors.grey.shade200),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.03),
                      blurRadius: 10,
                      offset: const Offset(0, 2),
                    ),
                  ],
                ),
                child: Row(
                  children: [
                    Container(
                      width: 42,
                      height: 42,
                      decoration: BoxDecoration(
                        color: AVRColors.forestGreenSurface,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: const Icon(Icons.receipt_long, color: AVRColors.forestGreen, size: 20),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(order.orderNumber, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                          const SizedBox(height: 2),
                          Text(
                            order.customerName ?? order.locationName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(fontSize: 11, color: Colors.grey.shade600),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        AVRStatusBadge(status: order.status),
                        const SizedBox(height: 4),
                        Text(
                          '₹${order.totalAmount.toStringAsFixed(0)}',
                          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: AVRColors.forestGreen),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            );
          }).toList(),
        );
      },
    );
  }

  Widget _buildTopProductsList() {
    final report = _filteredReport ?? ref.watch(reportDashboardProvider).value;
    final topSelling = (report?['topSellingPlants'] as List<dynamic>? ?? []);
    if (topSelling.isEmpty) {
      return Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: Colors.grey.shade200),
        ),
        child: const Center(
          child: Text(
            'No completed sales yet for this period.',
            style: TextStyle(fontSize: 12, color: AVRColors.textSecondary),
          ),
        ),
      );
    }

    return Column(
      children: topSelling.asMap().entries.map((e) {
        final raw = Map<String, dynamic>.from(e.value as Map);
        final name = raw['common_name']?.toString() ?? raw['commonName']?.toString() ?? 'Plant';
        final sold = raw['units_sold'] ?? raw['unitsSold'] ?? 0;
        final rev = double.tryParse((raw['revenue'] ?? 0).toString()) ?? 0;
        return Container(
          margin: const EdgeInsets.only(bottom: 10),
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: Colors.grey.shade200),
            boxShadow: [
              BoxShadow(color: Colors.black.withValues(alpha: 0.03), blurRadius: 10),
            ],
          ),
          child: Row(
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: AVRColors.forestGreenSurface,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(Icons.eco, color: AVRColors.forestGreen, size: 20),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(name, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                    const SizedBox(height: 2),
                    Text('$sold units sold', style: TextStyle(fontSize: 11, color: Colors.grey.shade600)),
                  ],
                ),
              ),
              Text(
                '₹${rev.toStringAsFixed(0)}',
                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: AVRColors.forestGreen),
              ),
            ],
          ),
        ).animate(delay: (e.key * 60).ms).fadeIn();
      }).toList(),
    );
  }

  Widget _buildOwnerPrebookingsSection() {
    final overview = ref.watch(ownerInventoryOverviewProvider).value;
    final prebookings = overview?.recentPrebookings.where((b) => b.status == 'pending').toList() ?? [];

    if (prebookings.isEmpty) {
      return Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: Colors.grey.shade200),
        ),
        child: const Row(
          children: [
            Icon(Icons.check_circle_outline, color: AVRColors.success, size: 20),
            SizedBox(width: 10),
            Expanded(
              child: Text(
                'All farmer pre-bookings have been processed! No pending approvals.',
                style: TextStyle(fontSize: 12, color: AVRColors.forestGreenDark, fontWeight: FontWeight.w600),
              ),
            ),
          ],
        ),
      );
    }

    return Column(
      children: prebookings.take(3).map((b) {
        return Container(
          margin: const EdgeInsets.only(bottom: 8),
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: Colors.amber.shade200),
          ),
          child: Row(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: Colors.amber.shade50,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: const Icon(Icons.bookmark_added_outlined, color: Colors.orange, size: 20),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${b.farmerName} • ${b.quantity} ${b.unit.toUpperCase()} (${b.totalPlants} plants)',
                      style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12.5),
                    ),
                    Text(
                      'Target Ready: ${b.expectedReadyDate} • Total: ₹${b.totalAmount.toStringAsFixed(0)}',
                      style: TextStyle(fontSize: 11, color: Colors.grey.shade600),
                    ),
                  ],
                ),
              ),
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: AVRColors.forestGreen,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
                ),
                onPressed: () => context.push('/inventory'),
                child: const Text('Review', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold)),
              ),
            ],
          ),
        );
      }).toList(),
    );
  }

  Widget _buildOwnerAnnouncementsSection() {
    final overview = ref.watch(ownerInventoryOverviewProvider).value;
    final announcements = overview?.announcements ?? [];

    if (announcements.isEmpty) {
      return Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: Colors.grey.shade200),
        ),
        child: Row(
          children: [
            const Icon(Icons.campaign_outlined, color: AVRColors.terracotta, size: 20),
            const SizedBox(width: 10),
            const Expanded(
              child: Text(
                'Publish production announcements so farmers can pre-book next batches.',
                style: TextStyle(fontSize: 12, color: Colors.grey),
              ),
            ),
            TextButton(
              onPressed: () => context.push('/inventory'),
              child: const Text('Publish Now', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: AVRColors.forestGreen)),
            ),
          ],
        ),
      );
    }

    return Column(
      children: announcements.take(2).map((a) {
        return Container(
          margin: const EdgeInsets.only(bottom: 8),
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: Colors.grey.shade200),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Icon(Icons.campaign, color: AVRColors.terracotta, size: 16),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      a.title,
                      style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12.5),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                    decoration: BoxDecoration(color: Colors.green.shade50, borderRadius: BorderRadius.circular(4)),
                    child: const Text('Active', style: TextStyle(fontSize: 9.5, color: Colors.green, fontWeight: FontWeight.bold)),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                a.content,
                style: TextStyle(fontSize: 11.5, color: Colors.grey.shade700),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        );
      }).toList(),
    );
  }

  String _getRoleTitle(String role, AppLanguage lang) {
    switch (role.toLowerCase()) {
      case 'super_admin':
        return AppStrings.get('role_super_admin', lang);
      case 'owner':
        return AppStrings.get('role_nursery_owner', lang);
      case 'manager':
        return AppStrings.get('role_nursery_manager', lang);
      case 'staff':
        return AppStrings.get('role_nursery_staff', lang);
      case 'delivery_agent':
        return AppStrings.get('role_delivery_partner', lang);
      case 'customer':
      default:
        return AppStrings.get('role_farmer', lang);
    }
  }

  Widget _buildDemandSignalsSection() {
    final overview = ref.watch(ownerInventoryOverviewProvider).value;
    final signals = overview?.demandSignals ?? [];
    final totalInterested = overview?.totalInterestedFarmers ?? 0;

    if (signals.isEmpty) {
      return Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: Colors.grey.shade200),
        ),
        child: Row(
          children: [
            const Icon(Icons.trending_up, color: AVRColors.forestGreen, size: 20),
            const SizedBox(width: 10),
            const Expanded(
              child: Text(
                'No active farmer interest signals yet. Share your catalog link to receive demand notifications.',
                style: TextStyle(fontSize: 12, color: Colors.grey),
              ),
            ),
          ],
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Summary header
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          margin: const EdgeInsets.only(bottom: 10),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [const Color(0xFF2D6A4F).withValues(alpha: 0.08), const Color(0xFF52B788).withValues(alpha: 0.04)],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: const Color(0xFF2D6A4F).withValues(alpha: 0.15)),
          ),
          child: Row(
            children: [
              const Icon(Icons.people_outline, color: Color(0xFF2D6A4F), size: 18),
              const SizedBox(width: 8),
              Text(
                '$totalInterested farmers interested',
                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: Color(0xFF1B4332)),
              ),
              const Spacer(),
              Text(
                '${signals.length} varieties in demand',
                style: TextStyle(fontSize: 11, color: Colors.grey.shade700),
              ),
            ],
          ),
        ),
        ...signals.take(5).map((sig) {
          final hasNotify = sig.interestedFarmersCount > 0;
          final hasPrebook = sig.prebookedPlantsCount > 0;
          return Container(
            margin: const EdgeInsets.only(bottom: 8),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: Colors.grey.shade200),
            ),
            child: Row(
              children: [
                Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    color: const Color(0xFFE8F5E9),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: const Icon(Icons.trending_up, color: Color(0xFF2D6A4F), size: 18),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        sig.commonName + (sig.variety != null ? ' ()' : ''),
                        style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12.5),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 3),
                      Row(
                        children: [
                          if (hasNotify) ...[
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
                              decoration: BoxDecoration(
                                color: Colors.blue.shade50,
                                borderRadius: BorderRadius.circular(4),
                              ),
                              child: Text(
                                '${sig.interestedFarmersCount} interested',
                                style: TextStyle(fontSize: 9.5, color: Colors.blue.shade800, fontWeight: FontWeight.bold),
                              ),
                            ),
                            const SizedBox(width: 4),
                          ],
                          if (hasPrebook)
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
                              decoration: BoxDecoration(
                                color: Colors.green.shade50,
                                borderRadius: BorderRadius.circular(4),
                              ),
                              child: Text(
                                '${sig.prebookedPlantsCount} pre-booked',
                                style: TextStyle(fontSize: 9.5, color: Colors.green.shade800, fontWeight: FontWeight.bold),
                              ),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
                const Icon(Icons.chevron_right, size: 18, color: Colors.grey),
              ],
            ),
          );
        }),
      ],
    );
  }

  // ── Offers & Campaigns Summary Widget (Section 22, 24) ──────────────────────
  // ── Offers & Campaigns Summary Widget (Section 22, 24) ──────────────────────
  Widget _buildOwnerOffersSummary(AsyncValue<List<Map<String, dynamic>>> ownerOffersAsync) {
    return ownerOffersAsync.when(
      data: (offers) {
        if (offers.isEmpty) {
          return Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: Colors.grey.shade200),
            ),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: AVRColors.warning.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Icon(Icons.campaign_outlined, color: AVRColors.warning, size: 22),
                ),
                const SizedBox(width: 12),
                const Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Boost Farmer Bookings with Offers',
                        style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12.5),
                      ),
                      SizedBox(height: 2),
                      Text(
                        'Launch festival discounts or bulk tray pre-booking deals.',
                        style: TextStyle(fontSize: 10.5, color: Colors.grey),
                      ),
                    ],
                  ),
                ),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AVRColors.forestGreen,
                    foregroundColor: Colors.white,
                    visualDensity: VisualDensity.compact,
                    elevation: 0,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                  ),
                  onPressed: () => context.push('/owner/offers'),
                  child: const Text('Create', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold)),
                ),
              ],
            ),
          );
        }

        final active = offers.where((o) => (o['dynamic_status'] ?? o['status'])?.toString().toUpperCase() == 'ACTIVE').toList();
        return Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: AVRColors.forestGreen.withValues(alpha: 0.2)),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.02),
                blurRadius: 6,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(5),
                        decoration: BoxDecoration(
                          color: AVRColors.warning.withValues(alpha: 0.15),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: const Icon(Icons.campaign_rounded, color: AVRColors.warning, size: 15),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        '${offers.length} Published Campaigns (${active.length} Active)',
                        style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12.5, color: AVRColors.forestGreenDark),
                      ),
                    ],
                  ),
                  TextButton.icon(
                    style: TextButton.styleFrom(
                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                      visualDensity: VisualDensity.compact,
                    ),
                    icon: const Icon(Icons.add, size: 13, color: AVRColors.forestGreen),
                    label: const Text('New Offer', style: TextStyle(fontSize: 10.5, color: AVRColors.forestGreen, fontWeight: FontWeight.bold)),
                    onPressed: () => context.push('/owner/offers'),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              ...offers.take(2).map((offer) {
                final status = (offer['dynamic_status'] ?? offer['status'] ?? 'ACTIVE').toString().toUpperCase();
                final discountVal = offer['discount_value'] ?? 0;
                final discountType = offer['discount_type'] ?? 'percentage';
                final discountBadge = discountType == 'percentage' ? '$discountVal% OFF' : '₹$discountVal OFF';
                final title = offer['title']?.toString() ?? 'Special Offer';
                final redemptions = offer['current_redemptions'] ?? offer['currentRedemptions'] ?? 0;

                return Container(
                  margin: const EdgeInsets.only(bottom: 6),
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF9FAF8),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: Colors.grey.shade200),
                  ),
                  child: Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                        decoration: BoxDecoration(
                          color: status == 'ACTIVE' ? const Color(0xFFE8F5E9) : Colors.grey.shade200,
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: Text(
                          status,
                          style: TextStyle(
                            fontSize: 9,
                            fontWeight: FontWeight.bold,
                            color: status == 'ACTIVE' ? AVRColors.forestGreen : Colors.grey.shade700,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              title,
                              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 11.5),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            Text(
                              '$discountBadge • $redemptions bookings',
                              style: TextStyle(fontSize: 10, color: Colors.grey.shade600),
                            ),
                          ],
                        ),
                      ),
                      const Icon(Icons.chevron_right, size: 16, color: Colors.grey),
                    ],
                  ),
                );
              }),
            ],
          ),
        );
      },
      loading: () => const Center(child: Padding(padding: EdgeInsets.all(12), child: CircularProgressIndicator(strokeWidth: 2, color: AVRColors.forestGreen))),
      error: (_, __) => const SizedBox.shrink(),
    );
  }
}
