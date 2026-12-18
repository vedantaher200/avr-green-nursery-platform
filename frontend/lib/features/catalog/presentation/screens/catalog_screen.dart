import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/localization/app_strings.dart';
import '../../../../core/widgets/language_selector_dialog.dart';
import '../../data/providers/catalog_provider.dart';
import '../widgets/compact_product_card.dart';
import '../widgets/category_card.dart';
import '../../../customer/data/providers/cart_provider.dart';
import '../../../customer/data/providers/wishlist_provider.dart';

// ─────────────────────────────────────────────────────────────────────────────
// Modern Glass Mobile-First Farmer Product Marketplace Screen
// Category → Crop → Variety → Availability/Sort/Wishlist Grid
// ─────────────────────────────────────────────────────────────────────────────

class CatalogScreen extends ConsumerStatefulWidget {
  const CatalogScreen({super.key});

  @override
  ConsumerState<CatalogScreen> createState() => _CatalogScreenState();
}

class _CatalogScreenState extends ConsumerState<CatalogScreen> {
  final _searchCtrl = TextEditingController();
  String _availabilityFilter = 'all'; // 'all' | 'ready' | 'prebook' | 'saved'
  String _sortBy = 'featured'; // 'featured' | 'price_asc' | 'price_desc' | 'rating'

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final language = ref.watch(appLanguageProvider);
    final baseProducts = ref.watch(filteredCatalogProvider);
    final wishlistIds = ref.watch(wishlistProvider);
    final catalogState = ref.watch(catalogListProvider);
    final selectedCategory = ref.watch(selectedCategoryProvider);
    final selectedCrop = ref.watch(selectedCropProvider);
    final cropOptions = ref.watch(categoryCropsProvider);
    final cart = ref.watch(cartProvider);

    var products = baseProducts.where((p) {
      switch (_availabilityFilter) {
        case 'ready':
          return p.isReadyStock;
        case 'prebook':
          return p.isPrebooking;
        case 'saved':
          return wishlistIds.contains(p.id);
        default:
          return true;
      }
    }).toList();

    if (_sortBy == 'price_asc') {
      products.sort((a, b) => a.effectivePlantPrice.compareTo(b.effectivePlantPrice));
    } else if (_sortBy == 'price_desc') {
      products.sort((a, b) => b.effectivePlantPrice.compareTo(a.effectivePlantPrice));
    } else if (_sortBy == 'rating') {
      products.sort((a, b) => b.nurseryRating.compareTo(a.nurseryRating));
    }

    return Scaffold(
      backgroundColor: AVRColors.softCream,
      appBar: AppBar(
        title: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.storefront_rounded,
                color: AVRColors.primaryEmerald, size: 20),
            const SizedBox(width: 8),
            Flexible(
              child: Text(
                AppStrings.get('farmer_marketplace', language),
                style: const TextStyle(
                    fontWeight: FontWeight.w900,
                    fontSize: 16.5,
                    color: AVRColors.deepForest),
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
        backgroundColor: AVRColors.whiteSurface.withValues(alpha: 0.94),
        elevation: 0,
        actions: [
          const LanguageSelectorButton(),
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: Stack(
              alignment: Alignment.center,
              children: [
                IconButton(
                  icon: const Icon(Icons.shopping_bag_outlined,
                      color: AVRColors.forestGreenDark, size: 24),
                  onPressed: () => context.push('/cart'),
                ),
                if (cart.totalItemCount > 0)
                  Positioned(
                    top: 6,
                    right: 6,
                    child: Container(
                      padding: const EdgeInsets.all(4),
                      decoration: const BoxDecoration(
                        color: AVRColors.terracotta,
                        shape: BoxShape.circle,
                      ),
                      constraints:
                          const BoxConstraints(minWidth: 16, minHeight: 16),
                      child: Text(
                        '${cart.totalItemCount}',
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                            color: Colors.white,
                            fontSize: 9,
                            fontWeight: FontWeight.bold),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
      body: Column(
        children: [
          // ── 1. Compact Search Bar ──────────────────────────────────────────
          Container(
            color: Colors.white,
            padding: const EdgeInsets.fromLTRB(12, 4, 12, 8),
            child: TextField(
              controller: _searchCtrl,
              onChanged: (val) =>
                  ref.read(searchQueryProvider.notifier).state = val,
              style: const TextStyle(fontSize: 13),
              decoration: InputDecoration(
                hintText: 'Search variety (e.g. Abhinav, Balram, Indra)...',
                hintStyle:
                    TextStyle(color: Colors.grey.shade500, fontSize: 12.5),
                prefixIcon: const Icon(Icons.search_rounded,
                    color: AVRColors.forestGreen, size: 19),
                suffixIcon: _searchCtrl.text.isNotEmpty
                    ? IconButton(
                        icon: const Icon(Icons.clear, size: 16),
                        onPressed: () {
                          _searchCtrl.clear();
                          ref.read(searchQueryProvider.notifier).state = '';
                        },
                      )
                    : null,
                filled: true,
                fillColor: const Color(0xFFF1F5F2),
                contentPadding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(10),
                    borderSide: BorderSide.none),
              ),
            ),
          ),

          // ── 2. Primary Category Horizontal Rail ────────────────────────────
          Container(
            height: 80,
            color: Colors.white,
            padding: const EdgeInsets.only(bottom: 8),
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              itemCount: marketplaceCategories.length,
              separatorBuilder: (_, __) => const SizedBox(width: 6),
              itemBuilder: (context, index) {
                final cat = marketplaceCategories[index];
                final isSelected = selectedCategory == cat.id;
                return CategoryCard(category: cat, isSelected: isSelected);
              },
            ),
          ),

          // ── 3. Category → Crop Filter Rail ──────────────────────────────────
          if (cropOptions.length > 1)
            Container(
              height: 38,
              color: Colors.white,
              padding: const EdgeInsets.fromLTRB(12, 0, 12, 6),
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: cropOptions.length,
                separatorBuilder: (_, __) => const SizedBox(width: 5),
                itemBuilder: (context, index) {
                  final item = cropOptions[index];
                  final isSelected =
                      selectedCrop.toLowerCase() == item['crop']!.toLowerCase();
                  return ChoiceChip(
                    avatar: Text(item['emoji']!,
                        style: const TextStyle(fontSize: 10)),
                    label: Text(item['label']!),
                    selected: isSelected,
                    selectedColor: AVRColors.forestGreenDark,
                    backgroundColor: Colors.white,
                    labelStyle: TextStyle(
                      color: isSelected ? Colors.white : Colors.grey.shade800,
                      fontWeight:
                          isSelected ? FontWeight.bold : FontWeight.normal,
                      fontSize: 10.5,
                    ),
                    visualDensity: VisualDensity.compact,
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12)),
                    side: BorderSide(
                      color: isSelected
                          ? AVRColors.forestGreenDark
                          : Colors.grey.shade300,
                    ),
                    onSelected: (_) {
                      ref.read(selectedCropProvider.notifier).state =
                          item['crop']!;
                    },
                  );
                },
              ),
            ),

          // ── 4. Availability Filter + Sort + Results Header ────────────────
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 6, 12, 2),
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  for (final opt in [
                    ('all', 'All Stock'),
                    ('ready', 'Ready Now'),
                    ('prebook', 'Pre-Book'),
                    ('saved', 'Saved (${wishlistIds.length})'),
                  ]) ...[
                    ChoiceChip(
                      label: Text(opt.$2, style: const TextStyle(fontSize: 11)),
                      selected: _availabilityFilter == opt.$1,
                      selectedColor: AVRColors.mintGlass,
                      visualDensity: VisualDensity.compact,
                      onSelected: (_) =>
                          setState(() => _availabilityFilter = opt.$1),
                    ),
                    const SizedBox(width: 6),
                  ],
                  DropdownButtonHideUnderline(
                    child: DropdownButton<String>(
                      value: _sortBy,
                      isDense: true,
                      style: const TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                        color: AVRColors.deepForest,
                      ),
                      items: const [
                        DropdownMenuItem(value: 'featured', child: Text('Sort: Featured')),
                        DropdownMenuItem(value: 'price_asc', child: Text('Price: Low → High')),
                        DropdownMenuItem(value: 'price_desc', child: Text('Price: High → Low')),
                        DropdownMenuItem(value: 'rating', child: Text('Top Rated')),
                      ],
                      onChanged: (v) {
                        if (v != null) setState(() => _sortBy = v);
                      },
                    ),
                  ),
                ],
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 4, 12, 4),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Text(
                    '${products.length} ${ref.tr('varieties_available')}',
                    style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.bold,
                        color: Colors.grey.shade800),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                const SizedBox(width: 8),
                Flexible(
                  child: Text(
                    selectedCrop != 'all'
                        ? '${ref.tr('filtering_crop')}: $selectedCrop'
                        : ref.tr('all_regional_varieties'),
                    style: const TextStyle(
                        fontSize: 10.5,
                        color: AVRColors.forestGreen,
                        fontWeight: FontWeight.w700),
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.end,
                  ),
                ),
              ],
            ),
          ),

          // ── 5. Compact 2-Column Responsive Marketplace Grid ───────────────
          Expanded(
            child: catalogState.isLoading
                ? const Center(child: CircularProgressIndicator())
                : catalogState.hasError
                    ? Center(
                        child: Padding(
                          padding: const EdgeInsets.all(24),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(Icons.cloud_off_outlined, size: 40),
                              const SizedBox(height: 8),
                              Text(
                                ref.tr('marketplace_unavailable'),
                                textAlign: TextAlign.center,
                              ),
                              TextButton(
                                onPressed: () =>
                                    ref.invalidate(catalogListProvider),
                                child: Text(ref.tr('retry')),
                              ),
                            ],
                          ),
                        ),
                      )
                    : products.isEmpty
                        ? Center(
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(Icons.search_off_rounded,
                                    size: 48, color: Colors.grey.shade400),
                                const SizedBox(height: 8),
                                Text(
                                  ref.tr('no_varieties_criteria'),
                                  style: TextStyle(
                                      color: Colors.grey.shade600,
                                      fontSize: 13),
                                ),
                                const SizedBox(height: 6),
                                TextButton(
                                  onPressed: () {
                                    ref
                                        .read(selectedCategoryProvider.notifier)
                                        .state = 'all';
                                    ref
                                        .read(selectedCropProvider.notifier)
                                        .state = 'all';
                                    _searchCtrl.clear();
                                    ref
                                        .read(searchQueryProvider.notifier)
                                        .state = '';
                                  },
                                  child: Text(ref.tr('reset_filters'),
                                      style: const TextStyle(
                                          fontWeight: FontWeight.bold)),
                                ),
                              ],
                            ),
                          )
                        : LayoutBuilder(
                            builder: (context, constraints) {
                              final width = constraints.maxWidth;
                              final int crossAxisCount;
                              final double childAspectRatio;

                              if (width >= 1200) {
                                crossAxisCount = 5;
                                childAspectRatio = 0.74;
                              } else if (width >= 900) {
                                crossAxisCount = 4;
                                childAspectRatio = 0.73;
                              } else if (width >= 600) {
                                crossAxisCount = 3;
                                childAspectRatio = 0.71;
                              } else if (width >= 400) {
                                crossAxisCount = 2;
                                childAspectRatio = 0.63;
                              } else {
                                crossAxisCount = 2;
                                childAspectRatio = 0.55;
                              }

                              return GridView.builder(
                                physics: const BouncingScrollPhysics(),
                                padding:
                                    const EdgeInsets.fromLTRB(12, 6, 12, 80),
                                gridDelegate:
                                    SliverGridDelegateWithFixedCrossAxisCount(
                                  crossAxisCount: crossAxisCount,
                                  childAspectRatio: childAspectRatio,
                                  crossAxisSpacing: 12,
                                  mainAxisSpacing: 12,
                                ),
                                itemCount: products.length,
                                itemBuilder: (context, index) {
                                  final product = products[index];
                                  return CompactProductCard(product: product);
                                },
                              );
                            },
                          ),
          ),
        ],
      ),
    );
  }
}
