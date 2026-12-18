import 'package:avrgreen/core/theme/app_theme.dart';
import 'package:avrgreen/core/utils/product_image_resolver.dart';
import 'package:avrgreen/core/widgets/enterprise_components.dart';
import 'package:avrgreen/core/widgets/glass_components.dart';
import 'package:avrgreen/features/auth/presentation/screens/login_screen.dart';
import 'package:avrgreen/features/catalog/data/models/product_model.dart';
import 'package:avrgreen/features/catalog/presentation/widgets/compact_product_card.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  GoogleFonts.config.allowRuntimeFetching = false;

  group('AVR GREEN Modern Glass Emerald + Soft Cream Design System', () {
    test('Verifies exact Emerald + Soft Cream Modern Glass palette tokens', () {
      expect(AVRColors.primaryEmerald, const Color(0xFF087F5B));
      expect(AVRColors.deepForest, const Color(0xFF183C30));
      expect(AVRColors.softCream, const Color(0xFFF8F5EA));
      expect(AVRColors.mintGlass, const Color(0xFFDDF3E8));
      expect(AVRColors.whiteSurface, const Color(0xFFFFFFFF));
      expect(AVRColors.primaryText, const Color(0xFF20382E));
      expect(AVRColors.secondaryText, const Color(0xFF718078));
      expect(AVRColors.glassBorder, const Color(0x2E087F5B));
      expect(AVRColors.primaryGreen, AVRColors.primaryEmerald);
      expect(AVRColors.deepEmerald, AVRColors.deepForest);
      expect(AVRColors.warmIvory, AVRColors.softCream);
    });

    test('ProductImageResolver enforces strict crop accuracy and neutral placeholders', () {
      final tomato = ProductImageResolver.resolve(
        commonName: 'Hybrid Tomato Aryaman',
        crop: 'Tomato',
        variety: 'Aryaman',
      );
      expect(tomato.imagePath, 'assets/images/products/tomato.jpg');
      expect(tomato.status, ImageVerificationStatus.verifiedCrop);

      final balram = ProductImageResolver.resolve(
        commonName: 'Chilli Balram Seedlings',
        crop: 'Chilli',
        variety: 'Balram',
      );
      expect(balram.imagePath, 'assets/images/products/green_chilli.jpg');

      final nandini = ProductImageResolver.resolve(
        commonName: 'Chilli Nandini Seedlings',
        crop: 'Chilli',
        variety: 'Nandini',
      );
      expect(nandini.imagePath, 'assets/images/products/green_chilli.jpg');

      final cabbage = ProductImageResolver.resolve(
        commonName: 'Golden Acre Cabbage',
        crop: 'Cabbage',
        variety: 'Golden Acre',
      );
      expect(cabbage.imagePath, 'assets/images/products/cabbage.jpg');

      final cauliflower = ProductImageResolver.resolve(
        commonName: 'Snowball Cauliflower',
        crop: 'Cauliflower',
        variety: 'Snowball 16',
      );
      expect(cauliflower.imagePath, 'assets/images/products/cauliflower.jpg');

      // Items without matching verified crop asset MUST return null (neutral placeholder),
      // never an unrelated Tomato or Chilli photo.
      for (final unverified in [
        ('Monstera Deliciosa', 'Indoor', 'Deliciosa'),
        ('Fiddle Leaf Fig', 'Indoor', 'Ficus Lyrata'),
        ('Golden Pothos', 'Indoor', 'Epipremnum'),
        ('Snake Plant Golden Hahnii', 'Indoor', 'Sansevieria'),
        ('Sugarcane Seedlings Co 86032', 'Sugarcane', 'Co 86032'),
        ('Terracotta Pot Large', 'Pots & Planters', 'Terracotta'),
      ]) {
        final res = ProductImageResolver.resolve(
          commonName: unverified.$1,
          crop: unverified.$2,
          variety: unverified.$3,
        );
        expect(res.imagePath, isNull, reason: '${unverified.$1} must use placeholder');
        expect(res.status, ImageVerificationStatus.categoryPlaceholder);
      }

      final customUrl = ProductImageResolver.resolve(
        images: ['https://cdn.avrgreen.in/chilli_balram.jpg'],
        commonName: 'Chilli Balram',
        crop: 'Chilli',
      );
      expect(customUrl.imagePath, 'https://cdn.avrgreen.in/chilli_balram.jpg');
      expect(customUrl.status, ImageVerificationStatus.verifiedCustom);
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

    testWidgets('All 10 required viewport widths render Glass components and LoginScreen without overflow',
        (tester) async {
      const sizes = [
        Size(320, 640),
        Size(360, 740),
        Size(375, 812),
        Size(390, 844),
        Size(412, 915),
        Size(430, 932),
        Size(768, 1024),
        Size(1024, 768),
        Size(1280, 800),
        Size(1440, 900),
      ];

      addTearDown(tester.view.resetPhysicalSize);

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
        expect(tester.takeException(), isNull, reason: 'LoginScreen overflow at $size');
      }
    });

    testWidgets('Glass UI surfaces and CompactProductCard render cleanly across mobile and desktop widths',
        (tester) async {
      const sizes = [
        Size(320, 640),
        Size(360, 740),
        Size(375, 812),
        Size(390, 844),
        Size(412, 915),
        Size(430, 932),
        Size(768, 1024),
        Size(1024, 768),
        Size(1280, 800),
        Size(1440, 900),
      ];

      addTearDown(tester.view.resetPhysicalSize);

      const sampleProduct = Product(
        id: 'test-tomato-1',
        sku: 'VEG-TOM-ARY',
        commonName: 'Tomato Aryaman F1',
        crop: 'Tomato',
        variety: 'Aryaman',
        price: 2.5,
        trayPrice: 250,
        categoryId: 'cat-veg',
        categoryName: 'Vegetables',
        availableStock: 1200,
        care: CareInstructions(
          sunlight: 'Full Sun',
          watering: 'Daily Drip',
          fertilizer: 'NPK 19:19:19',
          temperature: '20°C - 32°C',
        ),
      );

      for (final size in sizes) {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1.0;

        await tester.pumpWidget(
          ProviderScope(
            child: MaterialApp(
              theme: AVRTheme.lightTheme,
              home: Scaffold(
                backgroundColor: AVRColors.softCream,
                body: SingleChildScrollView(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const GlassSectionHeader(
                        title: 'Featured Nurseries',
                        subtitle: 'Verified varieties',
                      ),
                      const SizedBox(height: 8),
                      GlassSearchInput(
                        hint: 'Search Tomato, Chilli...',
                        onChanged: (_) {},
                      ),
                      const SizedBox(height: 8),
                      const Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          GlassPill(label: 'Vegetables', icon: Icons.eco_outlined),
                          GlassPill(label: 'Verified Stock', icon: Icons.verified_outlined),
                        ],
                      ),
                      const SizedBox(height: 12),
                      GlassCard(
                        child: SizedBox(
                          height: 290,
                          width: size.width >= 768 ? 220 : 180,
                          child: const CompactProductCard(product: sampleProduct),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Featured Nurseries'), findsOneWidget);
        expect(tester.takeException(), isNull, reason: 'Glass UI overflow at $size');
      }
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
