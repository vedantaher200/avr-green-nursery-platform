import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../theme/app_theme.dart';
import '../widgets/realtime_calendar_widget.dart';
import '../../features/auth/presentation/screens/login_screen.dart';
import '../../features/auth/presentation/screens/register_screen.dart';
import '../../features/auth/presentation/screens/otp_verification_screen.dart';
import '../../features/auth/presentation/screens/forgot_password_screen.dart';
import '../../features/dashboard/presentation/screens/dashboard_screen.dart';
import '../../features/catalog/presentation/screens/catalog_screen.dart';
import '../../features/catalog/presentation/screens/plant_management_screen.dart';
import '../../features/catalog/presentation/screens/product_detail_screen.dart';
import '../../features/inventory/presentation/screens/inventory_screen.dart';
import '../../features/order/presentation/screens/orders_screen.dart';
import '../../features/order/presentation/screens/order_detail_screen.dart';
import '../../features/delivery/presentation/screens/delivery_dashboard_screen.dart';
import '../../features/delivery/presentation/screens/live_tracking_screen.dart';
import '../../features/customer/presentation/screens/storefront_screen.dart';
import '../../features/customer/presentation/screens/cart_screen.dart';
import '../../features/customer/presentation/screens/checkout_screen.dart';
import '../../features/customer/presentation/screens/profile_screen.dart';
import '../../features/report/presentation/screens/reports_screen.dart';
import '../../features/superadmin/presentation/screens/superadmin_screen.dart';
import '../../features/customer/presentation/screens/farmer_offers_screen.dart';
import '../../features/customer/presentation/screens/public_nursery_storefront_screen.dart';
import '../../features/dashboard/presentation/screens/owner_offers_screen.dart';
import '../../features/dashboard/presentation/screens/manage_location_screen.dart';
import '../../features/dashboard/presentation/screens/owner_business_profile_screen.dart';
import '../../features/management/presentation/screens/customers_screen.dart';
import '../../features/management/presentation/screens/employees_screen.dart';
import '../../features/management/presentation/screens/suppliers_screen.dart';
import '../../features/management/presentation/screens/billing_screen.dart';
import '../../features/management/presentation/screens/notifications_screen.dart';
import '../../features/management/presentation/screens/settings_screen.dart';
import '../../features/auth/data/providers/auth_provider.dart';
import '../shell/main_shell.dart';

// ─────────────────────────────────────────────────────────────────────────────
// GoRouter Configuration with Role-Based Guards
// ─────────────────────────────────────────────────────────────────────────────

class _AuthRefreshNotifier extends ChangeNotifier {
  _AuthRefreshNotifier(Ref ref) {
    _sub = ref.listen<AuthState>(
      authStateProvider,
      (_, __) => notifyListeners(),
    );
  }

  late final ProviderSubscription<AuthState> _sub;

  @override
  void dispose() {
    _sub.close();
    super.dispose();
  }
}

final routerProvider = Provider<GoRouter>((ref) {
  final refreshNotifier = _AuthRefreshNotifier(ref);
  ref.onDispose(refreshNotifier.dispose);

  return GoRouter(
    initialLocation: '/login',
    refreshListenable: refreshNotifier,
    debugLogDiagnostics: false,
    redirect: (context, state) {
      final authState = ref.read(authStateProvider);
      final isAuthenticated = authState.isAuthenticated;
      final isAuthRoute = state.matchedLocation.startsWith('/login') ||
          state.matchedLocation.startsWith('/register') ||
          state.matchedLocation.startsWith('/otp') ||
          state.matchedLocation.startsWith('/forgot-password');

      if (!isAuthenticated && !isAuthRoute) {
        return '/login';
      }
      if (isAuthenticated && isAuthRoute) {
        return authState.isCustomer
            ? '/storefront'
            : authState.isSuperAdmin
                ? '/superadmin'
                : authState.isDeliveryAgent
                    ? '/deliveries'
                    : '/dashboard';
      }
      final path = state.matchedLocation;
      if (path == '/superadmin' && !authState.isSuperAdmin) {
        return '/dashboard';
      }
      if (path.startsWith('/reports') && !authState.canViewReports) {
        return '/storefront';
      }
      if (path.startsWith('/inventory') && !authState.canManageInventory) {
        return '/storefront';
      }
      if (authState.isCustomer &&
          !(path.startsWith('/storefront') ||
              path.startsWith('/catalog') ||
              path.startsWith('/offers') ||
              path.startsWith('/nursery') ||
              path.startsWith('/calendar') ||
              path.startsWith('/cart') ||
              path.startsWith('/checkout') ||
              path.startsWith('/orders') ||
              path.startsWith('/profile') ||
              path.startsWith('/notifications') ||
              path.startsWith('/deliveries'))) {
        return '/storefront';
      }
      if (authState.isDeliveryAgent &&
          !(path.startsWith('/deliveries') ||
              path.startsWith('/orders') ||
              path.startsWith('/notifications') ||
              path.startsWith('/settings'))) {
        return '/deliveries';
      }
      if (authState.isStaff && path.startsWith('/employees')) {
        return '/dashboard';
      }
      if (authState.isSuperAdmin &&
          !(path.startsWith('/superadmin') ||
              path.startsWith('/notifications') ||
              path.startsWith('/settings'))) {
        return '/superadmin';
      }
      return null;
    },
    routes: [
      // ── Auth Routes ───────────────────────────────────────────────────────
      GoRoute(path: '/login', builder: (_, __) => const LoginScreen()),
      GoRoute(path: '/register', builder: (_, __) => const RegisterScreen()),
      GoRoute(
          path: '/forgot-password',
          builder: (_, __) => const ForgotPasswordScreen()),
      GoRoute(
          path: '/otp',
          builder: (_, state) => OtpVerificationScreen(
                phone: state.extra as String? ?? '',
              )),

      // ── App Shell (Authenticated) ─────────────────────────────────────────
      ShellRoute(
        builder: (context, state, child) => MainShell(child: child),
        routes: [
          GoRoute(
              path: '/dashboard', builder: (_, __) => const DashboardScreen()),
          GoRoute(path: '/catalog', builder: (_, __) => const CatalogScreen()),
          GoRoute(
            path: '/catalog/:productId',
            builder: (_, state) => ProductDetailScreen(
              productId: state.pathParameters['productId']!,
            ),
          ),
          GoRoute(
              path: '/inventory', builder: (_, __) => const InventoryScreen()),
          GoRoute(path: '/orders', builder: (_, __) => const OrdersScreen()),
          GoRoute(
            path: '/orders/:orderId',
            builder: (_, state) => OrderDetailScreen(
              orderId: state.pathParameters['orderId']!,
            ),
          ),
          GoRoute(
              path: '/deliveries',
              builder: (_, __) => const DeliveryDashboardScreen()),
          GoRoute(
            path: '/deliveries/:deliveryId/track',
            builder: (_, state) => LiveTrackingScreen(
              deliveryId: state.pathParameters['deliveryId']!,
            ),
          ),
          GoRoute(
              path: '/storefront',
              builder: (_, __) => const StorefrontScreen()),
          GoRoute(path: '/cart', builder: (_, __) => const CartScreen()),
          GoRoute(path: '/offers', builder: (_, __) => const FarmerOffersScreen()),
          GoRoute(path: '/nursery/:id', builder: (_, state) => PublicNurseryStorefrontScreen(nurseryId: state.pathParameters['id']!)),
          GoRoute(path: '/owner/offers', builder: (_, __) => const OwnerOffersScreen()),
          GoRoute(path: '/owner/location', builder: (_, __) => const ManageLocationScreen()),
          GoRoute(path: '/owner/profile', builder: (_, __) => const OwnerBusinessProfileScreen()),
          GoRoute(
            path: '/calendar',
            builder: (context, _) {
              return Scaffold(
                backgroundColor: const Color(0xFFF6F8F5),
                appBar: AppBar(
                  title: const Text('Agricultural & Production Calendar', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                  backgroundColor: Colors.white,
                  foregroundColor: AVRColors.textPrimary,
                  elevation: 0,
                ),
                body: Consumer(
                  builder: (context, ref, _) {
                    final role = ref.watch(authStateProvider).role ?? 'customer';
                    final isOwner = role == 'owner' || role == 'manager';
                    return SingleChildScrollView(
                      padding: const EdgeInsets.fromLTRB(16, 16, 16, 80),
                      child: RealtimeCalendarWidget(
                        mode: isOwner ? CalendarViewMode.owner : CalendarViewMode.farmer,
                      ),
                    );
                  },
                ),
              );
            },
          ),
          GoRoute(
              path: '/checkout', builder: (_, __) => const CheckoutScreen()),
          GoRoute(path: '/profile', builder: (_, __) => const ProfileScreen()),
          GoRoute(
              path: '/manage-plants',
              builder: (_, __) => const PlantManagementScreen()),
          GoRoute(
              path: '/customers', builder: (_, __) => const CustomersScreen()),
          GoRoute(
              path: '/employees', builder: (_, __) => const EmployeesScreen()),
          GoRoute(
              path: '/suppliers', builder: (_, __) => const SuppliersScreen()),
          GoRoute(path: '/billing', builder: (_, __) => const BillingScreen()),
          GoRoute(
              path: '/notifications',
              builder: (_, __) => const NotificationsScreen()),
          GoRoute(
              path: '/settings', builder: (_, __) => const SettingsScreen()),
          GoRoute(path: '/reports', builder: (_, __) => const ReportsScreen()),
          GoRoute(
              path: '/superadmin',
              builder: (_, __) => const SuperAdminScreen()),
        ],
      ),
    ],
  );
});
