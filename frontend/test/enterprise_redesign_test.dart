import 'package:avrgreen/core/theme/app_theme.dart';
import 'package:avrgreen/core/widgets/enterprise_components.dart';
import 'package:avrgreen/features/auth/presentation/screens/login_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  GoogleFonts.config.allowRuntimeFetching = false;

  group('AVR GREEN Enterprise Design System & Components', () {
    test('Verifies exact enterprise color palette tokens', () {
      expect(AVRColors.deepEmerald, const Color(0xFF123D32));
      expect(AVRColors.primaryGreen, const Color(0xFF176B52));
      expect(AVRColors.accentSage, const Color(0xFFA5BFA8));
      expect(AVRColors.warmIvory, const Color(0xFFF7F8F3));
      expect(AVRColors.whiteSurface, const Color(0xFFFFFFFF));
      expect(AVRColors.enterpriseTextPrimary, const Color(0xFF172B24));
      expect(AVRColors.enterpriseTextSecondary, const Color(0xFF738078));
      expect(AVRColors.enterpriseBorder, const Color(0xFFE5EBE5));
    });

    testWidgets('Verifies light and dark enterprise themes inside widget tree',
        (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AVRTheme.lightTheme,
          darkTheme: AVRTheme.darkTheme,
          home: const Scaffold(body: SizedBox.shrink()),
        ),
      );
      expect(AVRTheme.lightTheme.brightness, Brightness.light);
      expect(AVRTheme.darkTheme.brightness, Brightness.dark);
    });

    testWidgets('StatusBadge renders both semantic status and custom label/color',
        (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AVRTheme.lightTheme,
          home: const Scaffold(
            body: Row(
              children: [
                StatusBadge(status: 'active'),
                StatusBadge(label: '3 Unread', color: AVRColors.warning),
              ],
            ),
          ),
        ),
      );
      expect(find.text('ACTIVE'), findsOneWidget);
      expect(find.text('3 Unread'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets(
        'DataTableWidget switches cleanly between Desktop DataTable and Mobile Cards',
        (tester) async {
      final rows = [
        {'name': 'Hybrid Tomato', 'stock': '850 trays', 'status': 'active'},
        {'name': 'Marigold Orange', 'stock': '120 trays', 'status': 'low_stock'},
      ];

      Widget buildTable() => MaterialApp(
            theme: AVRTheme.lightTheme,
            home: Scaffold(
              body: SingleChildScrollView(
                child: DataTableWidget<Map<String, String>>(
                  items: rows,
                  columns: [
                    EnterpriseColumn(
                      label: 'Plant',
                      cellBuilder: (r) => Text(r['name']!),
                    ),
                    EnterpriseColumn(
                      label: 'Stock',
                      cellBuilder: (r) => Text(r['stock']!),
                    ),
                    EnterpriseColumn(
                      label: 'Status',
                      cellBuilder: (r) => StatusBadge(status: r['status']!),
                    ),
                  ],
                  mobileCardBuilder: (ctx, r) => Card(
                    key: ValueKey('mobile_${r['name']}'),
                    child: ListTile(
                      title: Text(r['name']!),
                      subtitle: Text(r['stock']!),
                      trailing: StatusBadge(status: r['status']!),
                    ),
                  ),
                ),
              ),
            ),
          );

      // Desktop 1280px renders DataTable
      tester.view.physicalSize = const Size(1280, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      await tester.pumpWidget(buildTable());
      await tester.pumpAndSettle();
      expect(find.byType(DataTable), findsOneWidget);
      expect(find.text('Hybrid Tomato'), findsOneWidget);
      expect(tester.takeException(), isNull);

      // Mobile 390px renders responsive card fallback
      tester.view.physicalSize = const Size(390, 844);
      await tester.pumpWidget(buildTable());
      await tester.pumpAndSettle();
      expect(find.byType(DataTable), findsNothing);
      expect(find.byKey(const ValueKey('mobile_Hybrid Tomato')), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('AppSidebar, AppTopBar, DashboardStatCard and FilterBar render without overflow',
        (tester) async {
      tester.view.physicalSize = const Size(1440, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      String selectedFilter = 'all';
      bool collapsed = false;

      await tester.pumpWidget(
        MaterialApp(
          theme: AVRTheme.lightTheme,
          home: StatefulBuilder(
            builder: (context, setState) => Scaffold(
              body: Row(
                children: [
                  AppSidebar(
                    collapsed: collapsed,
                    currentLocation: '/dashboard',
                    onToggleCollapse: () => setState(() => collapsed = !collapsed),
                    onSelectRoute: (_) {},
                    items: const [
                      AppNavDestination(
                        label: 'Dashboard',
                        icon: Icons.dashboard_outlined,
                        activeIcon: Icons.dashboard_rounded,
                        route: '/dashboard',
                        section: 'Overview',
                      ),
                      AppNavDestination(
                        label: 'Plants',
                        icon: Icons.eco_outlined,
                        activeIcon: Icons.eco_rounded,
                        route: '/plants',
                        section: 'Operations',
                      ),
                    ],
                  ),
                  Expanded(
                    child: Column(
                      children: [
                        AppTopBar(
                          breadcrumbs: const ['AVR GREEN', 'Dashboard'],
                          userName: 'Vedant Aher',
                          userRole: 'owner',
                          unreadNotifications: 4,
                          isDark: false,
                          onGlobalSearchTap: () {},
                          onNotificationsTap: () {},
                          onToggleTheme: () {},
                          onLogoutTap: () {},
                        ),
                        Expanded(
                          child: EnterprisePageContainer(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                FilterBar<String>(
                                  options: const [
                                    FilterOption(value: 'all', label: 'All'),
                                    FilterOption(value: 'today', label: 'Today'),
                                  ],
                                  selected: selectedFilter,
                                  onSelected: (v) => setState(() => selectedFilter = v),
                                ),
                                const SizedBox(height: 16),
                                const DashboardStatCard(
                                  title: 'Total Revenue',
                                  value: '₹48,250',
                                  subtitle: '18 orders this month',
                                  icon: Icons.payments_outlined,
                                  deltaLabel: '+12%',
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );

      await tester.pumpAndSettle();
      expect(find.text('AVR GREEN'), findsWidgets);
      expect(find.text('Total Revenue'), findsOneWidget);
      expect(find.text('₹48,250'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('LoginScreen renders cleanly across 1440px, 1280px, 768px and 390px viewports',
        (tester) async {
      final sizes = [
        const Size(1440, 900),
        const Size(1280, 800),
        const Size(768, 1024),
        const Size(390, 844),
      ];

      for (final size in sizes) {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1.0;

        await tester.pumpWidget(
          ProviderScope(
            child: MaterialApp(
              theme: AVRTheme.lightTheme,
              home: const LoginScreen(),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.byKey(const Key('farmer_phone_field')), findsOneWidget);
        expect(find.byKey(const Key('farmer_pin_field')), findsOneWidget);
        expect(tester.takeException(), isNull, reason: 'Overflow at $size');
      }

      addTearDown(tester.view.resetPhysicalSize);
    });

    testWidgets('ConfirmationDialog confirms destructive actions', (tester) async {
      bool? confirmed;

      await tester.pumpWidget(
        MaterialApp(
          theme: AVRTheme.lightTheme,
          home: Scaffold(
            body: Builder(
              builder: (context) => ElevatedButton(
                onPressed: () async {
                  confirmed = await ConfirmationDialog.show(
                    context,
                    title: 'Delete Item?',
                    message: 'Confirm removal.',
                    confirmLabel: 'Delete',
                    destructive: true,
                  );
                },
                child: const Text('Trigger'),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Trigger'));
      await tester.pumpAndSettle();
      expect(find.text('Delete Item?'), findsOneWidget);

      await tester.tap(find.text('Delete'));
      await tester.pumpAndSettle();
      expect(confirmed, true);
      expect(tester.takeException(), isNull);
    });
  });
}
