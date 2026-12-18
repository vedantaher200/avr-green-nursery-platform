import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../data/avr_repositories.dart';
import '../localization/app_strings.dart';
import '../theme/app_theme.dart';
import '../widgets/enterprise_components.dart';
import '../widgets/language_selector_dialog.dart';
import '../../features/auth/data/providers/auth_provider.dart';
import '../../features/customer/data/providers/cart_provider.dart';

// ─────────────────────────────────────────────────────────────────────────────
// Main App Shell — Responsive Enterprise Desktop Sidebar + TopBar / Mobile Nav
// ─────────────────────────────────────────────────────────────────────────────

class MainShell extends ConsumerStatefulWidget {
  final Widget child;
  const MainShell({super.key, required this.child});

  @override
  ConsumerState<MainShell> createState() => _MainShellState();
}

class _MainShellState extends ConsumerState<MainShell> {
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();
  bool _sidebarCollapsed = false;

  @override
  Widget build(BuildContext context) {
    final auth = ref.watch(authStateProvider);
    final role = auth.role ?? 'customer';
    final lang = ref.watch(appLanguageProvider);
    final themeMode = ref.watch(themeModeProvider);
    final location = GoRouterState.of(context).matchedLocation;
    final width = MediaQuery.of(context).size.width;

    // Customer storefront preserves its clean touch-first mobile shell
    if (role == 'customer') {
      return _CustomerMobileShell(
        lang: lang,
        location: location,
        child: widget.child,
      );
    }

    final isDesktop = width >= 768;
    final isDark = themeMode == ThemeMode.dark ||
        (themeMode == ThemeMode.system && MediaQuery.of(context).platformBrightness == Brightness.dark);

    final allItems = _getEnterpriseNavItems(role, lang);
    final bottomItems = _getMobileBottomItems(role, lang);
    final notifications = ref.watch(notificationsProvider).value ?? const [];
    final unreadCount = notifications.where((n) => n['is_read'] != true).length;

    final breadcrumbs = _buildBreadcrumbs(location, role);

    return Scaffold(
      key: _scaffoldKey,
      backgroundColor: isDark ? AVRColors.backgroundDark : AVRColors.warmIvory,
      drawer: !isDesktop
          ? Drawer(
              backgroundColor: AVRColors.deepEmerald,
              child: SafeArea(
                child: Column(
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(18, 16, 18, 14),
                      child: Row(
                        children: [
                          Container(
                            width: 38,
                            height: 38,
                            decoration: BoxDecoration(
                              color: AVRColors.primaryGreen,
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: const Icon(Icons.eco_rounded, color: Colors.white, size: 20),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'AVR GREEN',
                                  style: AVRTextStyles.titleSmall.copyWith(color: Colors.white, fontWeight: FontWeight.w800),
                                ),
                                Text(
                                  auth.fullName.isNotEmpty ? auth.fullName : 'Enterprise ERP',
                                  style: AVRTextStyles.labelSmall.copyWith(color: AVRColors.accentSage),
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    Divider(color: Colors.white.withValues(alpha: 0.12), height: 1),
                    Expanded(
                      child: ListView.builder(
                        padding: const EdgeInsets.all(10),
                        itemCount: allItems.length,
                        itemBuilder: (ctx, i) {
                          final item = allItems[i];
                          final selected = location == item.route || location.startsWith('${item.route}/');
                          return ListTile(
                            dense: true,
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                            tileColor: selected ? AVRColors.primaryGreen : Colors.transparent,
                            leading: Icon(
                              selected ? item.activeIcon : item.icon,
                              color: selected ? Colors.white : Colors.white70,
                              size: 20,
                            ),
                            title: Text(
                              item.label,
                              style: AVRTextStyles.bodyMedium.copyWith(
                                color: selected ? Colors.white : Colors.white.withValues(alpha: 0.85),
                                fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                              ),
                            ),
                            onTap: () {
                              Navigator.pop(ctx);
                              context.go(item.route);
                            },
                          );
                        },
                      ),
                    ),
                  ],
                ),
              ),
            )
          : null,
      bottomNavigationBar: !isDesktop && bottomItems.length >= 2
          ? Container(
              decoration: BoxDecoration(
                color: Theme.of(context).colorScheme.surface,
                border: Border(
                  top: BorderSide(color: Theme.of(context).dividerTheme.color ?? AVRColors.enterpriseBorder),
                ),
              ),
              child: SafeArea(
                child: SizedBox(
                  height: 62,
                  child: Row(
                    children: bottomItems.map((item) {
                      final selected = location == item.route || location.startsWith('${item.route}/');
                      return Expanded(
                        child: InkWell(
                          onTap: () => context.go(item.route),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                                decoration: BoxDecoration(
                                  color: selected ? AVRColors.enterpriseGreenSurface : Colors.transparent,
                                  borderRadius: BorderRadius.circular(14),
                                ),
                                child: Icon(
                                  selected ? item.activeIcon : item.icon,
                                  size: 20,
                                  color: selected ? AVRColors.primaryGreen : AVRColors.enterpriseTextSecondary,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                item.label,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: AVRTextStyles.labelSmall.copyWith(
                                  fontSize: 10.5,
                                  color: selected ? AVRColors.primaryGreen : AVRColors.enterpriseTextSecondary,
                                  fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                ),
              ),
            )
          : null,
      body: Row(
        children: [
          if (isDesktop)
            AppSidebar(
              items: allItems,
              currentLocation: location,
              collapsed: _sidebarCollapsed,
              onToggleCollapse: () => setState(() => _sidebarCollapsed = !_sidebarCollapsed),
              onSelectRoute: (route) => context.go(route),
              subtitle: role == 'super_admin'
                  ? 'SaaS Platform Admin'
                  : 'Enterprise Nursery ERP',
            ),
          Expanded(
            child: Column(
              children: [
                AppTopBar(
                  breadcrumbs: breadcrumbs,
                  userName: auth.fullName.isNotEmpty ? auth.fullName : (auth.firstName ?? 'User'),
                  userRole: role,
                  unreadNotifications: unreadCount,
                  isDark: isDark,
                  onMenuTap: !isDesktop ? () => _scaffoldKey.currentState?.openDrawer() : null,
                  onGlobalSearchTap: () => _openGlobalSearchDialog(context, allItems, role),
                  onNotificationsTap: () => context.go('/notifications'),
                  onToggleTheme: () => ref.read(themeModeProvider.notifier).toggle(),
                  onLanguageTap: () => showAppLanguageSelector(context),
                  onProfileTap: (role == 'owner' || role == 'manager')
                      ? () => context.go('/owner/profile')
                      : null,
                  onSettingsTap: () => context.go('/settings'),
                  onLogoutTap: () async {
                    await ref.read(authStateProvider.notifier).logout();
                    if (context.mounted) context.go('/login');
                  },
                ),
                Expanded(child: ClipRect(child: widget.child)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _openGlobalSearchDialog(
    BuildContext context,
    List<AppNavDestination> items,
    String role,
  ) async {
    await showDialog(
      context: context,
      builder: (ctx) => _GlobalSearchDialog(
        navItems: items,
        canQueryManagement: role == 'owner' || role == 'manager' || role == 'staff',
        onNavigate: (route) {
          Navigator.pop(ctx);
          context.go(route);
        },
      ),
    );
  }

  List<String> _buildBreadcrumbs(String location, String role) {
    final root = role == 'super_admin' ? 'Platform' : 'AVR GREEN';
    if (location.startsWith('/manage-plants')) return [root, 'Catalog', 'Plant Management'];
    if (location.startsWith('/catalog/')) return [root, 'Catalog', 'Plant Details'];
    if (location.startsWith('/catalog')) return [root, 'Catalog', 'Marketplace'];
    if (location.startsWith('/inventory')) return [root, 'Operations', 'Inventory'];
    if (location.startsWith('/suppliers')) return [root, 'Operations', 'Suppliers & Purchases'];
    if (location.startsWith('/orders/')) return [root, 'Operations', 'Orders', 'Order Detail'];
    if (location.startsWith('/orders')) return [root, 'Operations', 'Orders'];
    if (location.startsWith('/deliveries/') && location.endsWith('/track')) {
      return [root, 'Logistics', 'Live Tracking'];
    }
    if (location.startsWith('/deliveries')) return [root, 'Logistics', 'Deliveries'];
    if (location.startsWith('/customers')) return [root, 'People', 'Customers'];
    if (location.startsWith('/employees')) return [root, 'People', 'Employees & Roles'];
    if (location.startsWith('/billing')) return [root, 'Finance', 'Billing & Invoices'];
    if (location.startsWith('/reports')) return [root, 'Finance', 'Reports & Analytics'];
    if (location.startsWith('/owner/offers')) return [root, 'Growth', 'Offers & Campaigns'];
    if (location.startsWith('/owner/location')) return [root, 'Settings', 'Locations'];
    if (location.startsWith('/owner/profile')) return [root, 'Account', 'Business Profile'];
    if (location.startsWith('/notifications')) return [root, 'System', 'Notifications'];
    if (location.startsWith('/settings')) return [root, 'System', 'Settings'];
    if (location.startsWith('/superadmin')) return [root, 'Super Admin Console'];
    return [root, 'Dashboard'];
  }
}

// ── Global Quick Search Modal (Modules + Live Plants & Orders) ────────────────
class _GlobalSearchDialog extends ConsumerStatefulWidget {
  final List<AppNavDestination> navItems;
  final bool canQueryManagement;
  final ValueChanged<String> onNavigate;

  const _GlobalSearchDialog({
    required this.navItems,
    required this.canQueryManagement,
    required this.onNavigate,
  });

  @override
  ConsumerState<_GlobalSearchDialog> createState() => _GlobalSearchDialogState();
}

class _GlobalSearchDialogState extends ConsumerState<_GlobalSearchDialog> {
  final _ctrl = TextEditingController();
  String _query = '';
  List<Map<String, dynamic>> _plants = [];
  List<Map<String, dynamic>> _orders = [];
  bool _loading = false;

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  Future<void> _searchRemote(String q) async {
    if (q.trim().length < 2) {
      setState(() {
        _plants = [];
        _orders = [];
      });
      return;
    }
    setState(() => _loading = true);
    try {
      final plants = await ref.read(catalogRepositoryProvider).products(search: q.trim(), limit: 5);
      List<Map<String, dynamic>> orders = [];
      if (widget.canQueryManagement) {
        final allOrders = await ref.read(orderRepositoryProvider).orders(limit: 20);
        orders = allOrders
            .where((o) => (o['order_number'] ?? '').toString().toLowerCase().contains(q.trim().toLowerCase()))
            .take(4)
            .toList();
      }
      if (mounted) {
        setState(() {
          _plants = plants;
          _orders = orders;
          _loading = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final matchingNav = widget.navItems
        .where((item) => _query.isEmpty || item.label.toLowerCase().contains(_query.toLowerCase()))
        .take(6)
        .toList();

    return Dialog(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 540, maxHeight: 500),
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              SearchField(
                controller: _ctrl,
                hint: 'Jump to module, plant variety, or order #...',
                onChanged: (v) {
                  setState(() => _query = v);
                  _searchRemote(v);
                },
              ),
              const SizedBox(height: 12),
              if (_loading) const LinearProgressIndicator(minHeight: 2, color: AVRColors.primaryGreen),
              Expanded(
                child: ListView(
                  children: [
                    if (matchingNav.isNotEmpty) ...[
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 6),
                        child: Text(
                          'MODULES',
                          style: AVRTextStyles.labelSmall.copyWith(color: AVRColors.enterpriseTextSecondary),
                        ),
                      ),
                      ...matchingNav.map(
                        (item) => ListTile(
                          dense: true,
                          leading: Icon(item.icon, color: AVRColors.primaryGreen, size: 19),
                          title: Text(item.label, style: AVRTextStyles.bodyMedium.copyWith(fontWeight: FontWeight.w600)),
                          subtitle: Text(item.route, style: AVRTextStyles.bodySmall),
                          onTap: () => widget.onNavigate(item.route),
                        ),
                      ),
                    ],
                    if (_plants.isNotEmpty) ...[
                      Padding(
                        padding: const EdgeInsets.only(top: 10, bottom: 6),
                        child: Text(
                          'PLANTS',
                          style: AVRTextStyles.labelSmall.copyWith(color: AVRColors.enterpriseTextSecondary),
                        ),
                      ),
                      ..._plants.map(
                        (p) => ListTile(
                          dense: true,
                          leading: const Icon(Icons.eco_outlined, color: AVRColors.primaryGreen, size: 19),
                          title: Text(p['common_name']?.toString() ?? ''),
                          subtitle: Text('SKU: ${p['sku'] ?? ''} • ₹${p['price'] ?? 0}'),
                          onTap: () => widget.onNavigate('/manage-plants'),
                        ),
                      ),
                    ],
                    if (_orders.isNotEmpty) ...[
                      Padding(
                        padding: const EdgeInsets.only(top: 10, bottom: 6),
                        child: Text(
                          'ORDERS',
                          style: AVRTextStyles.labelSmall.copyWith(color: AVRColors.enterpriseTextSecondary),
                        ),
                      ),
                      ..._orders.map(
                        (o) => ListTile(
                          dense: true,
                          leading: const Icon(Icons.receipt_long_outlined, color: AVRColors.primaryGreen, size: 19),
                          title: Text(o['order_number']?.toString() ?? ''),
                          subtitle: Text('${o['status']} • ₹${o['total_amount'] ?? 0}'),
                          onTap: () => widget.onNavigate('/orders/${o['id']}'),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ── Customer Shell (Mobile-First Bottom Bar + Desktop Expanded Navigation) ─────
class _CustomerMobileShell extends ConsumerWidget {
  final Widget child;
  final AppLanguage lang;
  final String location;

  const _CustomerMobileShell({
    required this.child,
    required this.lang,
    required this.location,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cartCount = ref.watch(cartProvider.select((c) => c.totalItemCount));
    final auth = ref.watch(authStateProvider);
    final width = MediaQuery.of(context).size.width;
    final isDesktop = width >= 900;

    final mobileItems = [
      AppNavDestination(
        label: AppStrings.get('nav_home', lang),
        icon: Icons.home_outlined,
        activeIcon: Icons.home_rounded,
        route: '/storefront',
      ),
      AppNavDestination(
        label: AppStrings.get('nav_categories', lang),
        icon: Icons.grid_view_outlined,
        activeIcon: Icons.grid_view_rounded,
        route: '/catalog',
      ),
      const AppNavDestination(
        label: 'Cart',
        icon: Icons.shopping_bag_outlined,
        activeIcon: Icons.shopping_bag_rounded,
        route: '/cart',
      ),
      AppNavDestination(
        label: AppStrings.get('nav_orders', lang),
        icon: Icons.receipt_long_outlined,
        activeIcon: Icons.receipt_long_rounded,
        route: '/orders',
      ),
      AppNavDestination(
        label: AppStrings.get('nav_profile', lang),
        icon: Icons.person_outline_rounded,
        activeIcon: Icons.person_rounded,
        route: '/profile',
      ),
    ];

    final desktopItems = [
      ...mobileItems.sublist(0, 2),
      AppNavDestination(
        label: AppStrings.get('nav_offers', lang),
        icon: Icons.local_offer_outlined,
        activeIcon: Icons.local_offer_rounded,
        route: '/offers',
      ),
      ...mobileItems.sublist(2),
    ];

    final navList = isDesktop ? desktopItems : mobileItems;
    int currentIndex = 0;
    for (int i = 0; i < navList.length; i++) {
      if (location.startsWith(navList[i].route)) {
        currentIndex = i;
        break;
      }
    }

    if (isDesktop) {
      return Scaffold(
        backgroundColor: AVRColors.softCream,
        body: Row(
          children: [
            Container(
              width: 248,
              decoration: const BoxDecoration(
                color: AVRColors.deepForest,
              ),
              child: SafeArea(
                child: Column(
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(18, 20, 18, 16),
                      child: Row(
                        children: [
                          Container(
                            width: 40,
                            height: 40,
                            decoration: BoxDecoration(
                              color: AVRColors.primaryEmerald,
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                color: AVRColors.mintGlass.withValues(alpha: 0.3),
                              ),
                            ),
                            child: const Icon(Icons.eco_rounded, color: Colors.white, size: 22),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'AVR GREEN',
                                  style: AVRTextStyles.titleSmall.copyWith(
                                    color: Colors.white,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                                Text(
                                  auth.fullName.isNotEmpty ? auth.fullName : 'Farmer Storefront',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: AVRTextStyles.labelSmall.copyWith(
                                    color: AVRColors.accentSage,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    Divider(color: Colors.white.withValues(alpha: 0.12), height: 1),
                    Expanded(
                      child: ListView.builder(
                        padding: const EdgeInsets.all(12),
                        itemCount: desktopItems.length,
                        itemBuilder: (ctx, i) {
                          final item = desktopItems[i];
                          final selected = i == currentIndex;
                          return Padding(
                            padding: const EdgeInsets.only(bottom: 4),
                            child: ListTile(
                              dense: true,
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                              tileColor: selected
                                  ? AVRColors.primaryEmerald
                                  : Colors.transparent,
                              leading: Icon(
                                selected ? item.activeIcon : item.icon,
                                color: selected ? Colors.white : Colors.white70,
                                size: 20,
                              ),
                              title: Text(
                                item.label,
                                style: AVRTextStyles.bodyMedium.copyWith(
                                  color: selected ? Colors.white : Colors.white.withValues(alpha: 0.85),
                                  fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                                ),
                              ),
                              trailing: item.route == '/cart' && cartCount > 0
                                  ? Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                                      decoration: BoxDecoration(
                                        color: AVRColors.terracotta,
                                        borderRadius: BorderRadius.circular(999),
                                      ),
                                      child: Text(
                                        '$cartCount',
                                        style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.bold),
                                      ),
                                    )
                                  : null,
                              onTap: () => context.go(item.route),
                            ),
                          );
                        },
                      ),
                    ),
                  ],
                ),
              ),
            ),
            Expanded(child: child),
          ],
        ),
      );
    }

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      body: child,
      bottomNavigationBar: Container(
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.surface.withValues(alpha: 0.94),
          border: Border(
            top: BorderSide(color: Theme.of(context).dividerTheme.color ?? AVRColors.glassBorder),
          ),
          boxShadow: [
            BoxShadow(
              color: AVRColors.deepForest.withValues(alpha: 0.06),
              blurRadius: 14,
              offset: const Offset(0, -3),
            ),
          ],
        ),
        child: SafeArea(
          child: SizedBox(
            height: 64,
            child: Row(
              children: mobileItems.asMap().entries.map((entry) {
                final i = entry.key;
                final item = entry.value;
                final selected = i == currentIndex;
                final showCartBadge = item.route == '/cart' && cartCount > 0;
                return Expanded(
                  child: InkWell(
                    onTap: () => context.go(item.route),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Stack(
                          clipBehavior: Clip.none,
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
                              decoration: BoxDecoration(
                                color: selected ? AVRColors.mintGlass : Colors.transparent,
                                borderRadius: BorderRadius.circular(14),
                              ),
                              child: Icon(
                                selected ? item.activeIcon : item.icon,
                                size: 21,
                                color: selected ? AVRColors.primaryEmerald : AVRColors.secondaryText,
                              ),
                            ),
                            if (showCartBadge)
                              Positioned(
                                top: -2,
                                right: 2,
                                child: Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                                  decoration: const BoxDecoration(
                                    color: AVRColors.terracotta,
                                    shape: BoxShape.circle,
                                  ),
                                  child: Text(
                                    '$cartCount',
                                    style: const TextStyle(color: Colors.white, fontSize: 9, fontWeight: FontWeight.bold),
                                  ),
                                ),
                              ),
                          ],
                        ),
                        const SizedBox(height: 2),
                        Text(
                          item.label,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AVRTextStyles.labelSmall.copyWith(
                            fontSize: 10.5,
                            color: selected ? AVRColors.primaryEmerald : AVRColors.secondaryText,
                            fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              }).toList(),
            ),
          ),
        ),
      ),
    );
  }
}

List<AppNavDestination> _getEnterpriseNavItems(String role, AppLanguage lang) {
  switch (role) {
    case 'super_admin':
      return [
        AppNavDestination(
          label: AppStrings.get('nav_platform', lang),
          icon: Icons.admin_panel_settings_outlined,
          activeIcon: Icons.admin_panel_settings_rounded,
          route: '/superadmin',
          section: 'Platform',
        ),
        const AppNavDestination(
          label: 'Notifications',
          icon: Icons.notifications_none_rounded,
          activeIcon: Icons.notifications_rounded,
          route: '/notifications',
          section: 'System',
        ),
        const AppNavDestination(
          label: 'Settings',
          icon: Icons.settings_outlined,
          activeIcon: Icons.settings_rounded,
          route: '/settings',
          section: 'System',
        ),
      ];
    case 'delivery_agent':
      return [
        AppNavDestination(
          label: AppStrings.get('nav_deliveries', lang),
          icon: Icons.local_shipping_outlined,
          activeIcon: Icons.local_shipping_rounded,
          route: '/deliveries',
          section: 'Logistics',
        ),
        AppNavDestination(
          label: AppStrings.get('nav_history', lang),
          icon: Icons.receipt_long_outlined,
          activeIcon: Icons.receipt_long_rounded,
          route: '/orders',
          section: 'Logistics',
        ),
        const AppNavDestination(
          label: 'Notifications',
          icon: Icons.notifications_none_rounded,
          activeIcon: Icons.notifications_rounded,
          route: '/notifications',
          section: 'System',
        ),
        const AppNavDestination(
          label: 'Settings',
          icon: Icons.settings_outlined,
          activeIcon: Icons.settings_rounded,
          route: '/settings',
          section: 'System',
        ),
      ];
    case 'staff':
      return [
        AppNavDestination(
          label: AppStrings.get('nav_dashboard', lang),
          icon: Icons.dashboard_outlined,
          activeIcon: Icons.dashboard_rounded,
          route: '/dashboard',
          section: 'Overview',
        ),
        const AppNavDestination(
          label: 'Plant Management',
          icon: Icons.local_florist_outlined,
          activeIcon: Icons.local_florist_rounded,
          route: '/manage-plants',
          section: 'Operations',
        ),
        AppNavDestination(
          label: AppStrings.get('nav_stock', lang),
          icon: Icons.inventory_2_outlined,
          activeIcon: Icons.inventory_2_rounded,
          route: '/inventory',
          section: 'Operations',
        ),
        AppNavDestination(
          label: AppStrings.get('nav_orders', lang),
          icon: Icons.receipt_long_outlined,
          activeIcon: Icons.receipt_long_rounded,
          route: '/orders',
          section: 'Operations',
        ),
        const AppNavDestination(
          label: 'Deliveries',
          icon: Icons.local_shipping_outlined,
          activeIcon: Icons.local_shipping_rounded,
          route: '/deliveries',
          section: 'Operations',
        ),
        const AppNavDestination(
          label: 'Customers',
          icon: Icons.people_outline_rounded,
          activeIcon: Icons.people_rounded,
          route: '/customers',
          section: 'Directory',
        ),
        const AppNavDestination(
          label: 'Suppliers',
          icon: Icons.store_outlined,
          activeIcon: Icons.store_rounded,
          route: '/suppliers',
          section: 'Directory',
        ),
        const AppNavDestination(
          label: 'Billing',
          icon: Icons.payments_outlined,
          activeIcon: Icons.payments_rounded,
          route: '/billing',
          section: 'Finance',
        ),
        const AppNavDestination(
          label: 'Notifications',
          icon: Icons.notifications_none_rounded,
          activeIcon: Icons.notifications_rounded,
          route: '/notifications',
          section: 'System',
        ),
        const AppNavDestination(
          label: 'Settings',
          icon: Icons.settings_outlined,
          activeIcon: Icons.settings_rounded,
          route: '/settings',
          section: 'System',
        ),
      ];
    case 'owner':
    case 'manager':
    default:
      return [
        AppNavDestination(
          label: AppStrings.get('nav_home', lang),
          icon: Icons.dashboard_outlined,
          activeIcon: Icons.dashboard_rounded,
          route: '/dashboard',
          section: 'Overview',
        ),
        const AppNavDestination(
          label: 'Plant Management',
          icon: Icons.local_florist_outlined,
          activeIcon: Icons.local_florist_rounded,
          route: '/manage-plants',
          section: 'Catalog & Stock',
        ),
        AppNavDestination(
          label: AppStrings.get('nav_catalog', lang),
          icon: Icons.storefront_outlined,
          activeIcon: Icons.storefront_rounded,
          route: '/catalog',
          section: 'Catalog & Stock',
        ),
        AppNavDestination(
          label: AppStrings.get('nav_stock', lang),
          icon: Icons.inventory_2_outlined,
          activeIcon: Icons.inventory_2_rounded,
          route: '/inventory',
          section: 'Catalog & Stock',
        ),
        const AppNavDestination(
          label: 'Suppliers & POs',
          icon: Icons.store_outlined,
          activeIcon: Icons.store_rounded,
          route: '/suppliers',
          section: 'Catalog & Stock',
        ),
        AppNavDestination(
          label: AppStrings.get('nav_orders', lang),
          icon: Icons.receipt_long_outlined,
          activeIcon: Icons.receipt_long_rounded,
          route: '/orders',
          section: 'Sales & CRM',
        ),
        const AppNavDestination(
          label: 'Deliveries',
          icon: Icons.local_shipping_outlined,
          activeIcon: Icons.local_shipping_rounded,
          route: '/deliveries',
          section: 'Sales & CRM',
        ),
        const AppNavDestination(
          label: 'Customers',
          icon: Icons.people_outline_rounded,
          activeIcon: Icons.people_rounded,
          route: '/customers',
          section: 'Sales & CRM',
        ),
        AppNavDestination(
          label: AppStrings.get('nav_offers', lang),
          icon: Icons.campaign_outlined,
          activeIcon: Icons.campaign_rounded,
          route: '/owner/offers',
          section: 'Sales & CRM',
        ),
        const AppNavDestination(
          label: 'Billing & Invoices',
          icon: Icons.payments_outlined,
          activeIcon: Icons.payments_rounded,
          route: '/billing',
          section: 'Finance & Team',
        ),
        AppNavDestination(
          label: AppStrings.get('nav_reports', lang),
          icon: Icons.bar_chart_outlined,
          activeIcon: Icons.bar_chart_rounded,
          route: '/reports',
          section: 'Finance & Team',
        ),
        const AppNavDestination(
          label: 'Employees',
          icon: Icons.badge_outlined,
          activeIcon: Icons.badge_rounded,
          route: '/employees',
          section: 'Finance & Team',
        ),
        const AppNavDestination(
          label: 'Notifications',
          icon: Icons.notifications_none_rounded,
          activeIcon: Icons.notifications_rounded,
          route: '/notifications',
          section: 'System',
        ),
        const AppNavDestination(
          label: 'Locations',
          icon: Icons.location_on_outlined,
          activeIcon: Icons.location_on_rounded,
          route: '/owner/location',
          section: 'System',
        ),
        const AppNavDestination(
          label: 'Settings',
          icon: Icons.settings_outlined,
          activeIcon: Icons.settings_rounded,
          route: '/settings',
          section: 'System',
        ),
      ];
  }
}

List<AppNavDestination> _getMobileBottomItems(String role, AppLanguage lang) {
  if (role == 'super_admin') {
    return [
      AppNavDestination(
        label: AppStrings.get('nav_platform', lang),
        icon: Icons.admin_panel_settings_outlined,
        activeIcon: Icons.admin_panel_settings_rounded,
        route: '/superadmin',
      ),
      const AppNavDestination(
        label: 'Alerts',
        icon: Icons.notifications_none_rounded,
        activeIcon: Icons.notifications_rounded,
        route: '/notifications',
      ),
      const AppNavDestination(
        label: 'Settings',
        icon: Icons.settings_outlined,
        activeIcon: Icons.settings_rounded,
        route: '/settings',
      ),
    ];
  }
  if (role == 'delivery_agent') {
    return [
      AppNavDestination(
        label: AppStrings.get('nav_deliveries', lang),
        icon: Icons.local_shipping_outlined,
        activeIcon: Icons.local_shipping_rounded,
        route: '/deliveries',
      ),
      AppNavDestination(
        label: AppStrings.get('nav_history', lang),
        icon: Icons.history_outlined,
        activeIcon: Icons.history_rounded,
        route: '/orders',
      ),
      const AppNavDestination(
        label: 'Alerts',
        icon: Icons.notifications_none_rounded,
        activeIcon: Icons.notifications_rounded,
        route: '/notifications',
      ),
      const AppNavDestination(
        label: 'Settings',
        icon: Icons.settings_outlined,
        activeIcon: Icons.settings_rounded,
        route: '/settings',
      ),
    ];
  }
  if (role == 'staff') {
    return [
      AppNavDestination(
        label: AppStrings.get('nav_home', lang),
        icon: Icons.dashboard_outlined,
        activeIcon: Icons.dashboard_rounded,
        route: '/dashboard',
      ),
      AppNavDestination(
        label: AppStrings.get('nav_stock', lang),
        icon: Icons.inventory_2_outlined,
        activeIcon: Icons.inventory_2_rounded,
        route: '/inventory',
      ),
      AppNavDestination(
        label: AppStrings.get('nav_orders', lang),
        icon: Icons.receipt_long_outlined,
        activeIcon: Icons.receipt_long_rounded,
        route: '/orders',
      ),
      const AppNavDestination(
        label: 'Settings',
        icon: Icons.settings_outlined,
        activeIcon: Icons.settings_rounded,
        route: '/settings',
      ),
    ];
  }
  return [
    AppNavDestination(
      label: AppStrings.get('nav_home', lang),
      icon: Icons.dashboard_outlined,
      activeIcon: Icons.dashboard_rounded,
      route: '/dashboard',
    ),
    const AppNavDestination(
      label: 'Plants',
      icon: Icons.local_florist_outlined,
      activeIcon: Icons.local_florist_rounded,
      route: '/manage-plants',
    ),
    AppNavDestination(
      label: AppStrings.get('nav_stock', lang),
      icon: Icons.inventory_2_outlined,
      activeIcon: Icons.inventory_2_rounded,
      route: '/inventory',
    ),
    AppNavDestination(
      label: AppStrings.get('nav_orders', lang),
      icon: Icons.receipt_long_outlined,
      activeIcon: Icons.receipt_long_rounded,
      route: '/orders',
    ),
    AppNavDestination(
      label: AppStrings.get('nav_reports', lang),
      icon: Icons.bar_chart_outlined,
      activeIcon: Icons.bar_chart_rounded,
      route: '/reports',
    ),
  ];
}
