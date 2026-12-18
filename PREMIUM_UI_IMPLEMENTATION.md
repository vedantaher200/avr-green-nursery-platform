# AVR GREEN — Premium Mobile-First Modern Glass UI Implementation

**Theme Direction:** Modern Glass (Emerald `#087F5B` + Soft Cream `#F8F5EA` + Mint Glass `#DDF3E8` + Deep Forest `#183C30`)
**Responsive Strategy:** Mobile First (`70%` Mobile + `30%` Desktop)
**Baseline Verification:** `flutter analyze` (0 issues), `flutter test` (47 passed), `flutter build web` (succeeded), backend `tsc` + 94 automated assertions (0 failures)

---

## 1. Modern Glass Design System & Tokens

- **Updated [app_theme.dart](file:///c:/Users/vedan/OneDrive/Desktop/AVRGREEN-Nursery-Platform/frontend/lib/core/theme/app_theme.dart):**
  - `AVRColors.primaryEmerald`: `#087F5B`
  - `AVRColors.deepForest`: `#183C30`
  - `AVRColors.softCream`: `#F8F5EA`
  - `AVRColors.mintGlass`: `#DDF3E8`
  - `AVRColors.whiteSurface`: `#FFFFFF`
  - `AVRColors.primaryText`: `#20382E`
  - `AVRColors.secondaryText`: `#718078`
  - `AVRColors.glassBorder`: `#2E087F5B` (translucent emerald green border)
  - Updated Material 3 `ColorScheme`, `cardTheme`, `inputDecorationTheme`, `navigationBarTheme`, and `bottomNavigationBarTheme` to inherit Emerald + Soft Cream glass tokens across all Customer and Admin routes while preserving accessible contrast and existing semantic colors.
- **Created [glass_components.dart](file:///c:/Users/vedan/OneDrive/Desktop/AVRGREEN-Nursery-Platform/frontend/lib/core/widgets/glass_components.dart):**
  - `GlassCard` — Translucent surface (`0.82` white alpha on light, `0.86` cardDark on dark), subtle border (`AVRColors.glassBorder`), optional `BackdropFilter` (`enableBlur: false` default for low-end mobile GPU safety), rounded `18px` corners, ink splash when `onTap` is set.
  - `GlassPill` — Rounded glass chip with icon and tap support.
  - `GlassSearchInput` — Pill-shaped glass search input with clear button.
  - `GlassSectionHeader` — Consistent header with optional subtitle and action button/trailing widget.

---

## 2. Customer / Farmer Application Upgrades

- **Customer Responsive Shell ([main_shell.dart](file:///c:/Users/vedan/OneDrive/Desktop/AVRGREEN-Nursery-Platform/frontend/lib/core/shell/main_shell.dart)):**
  - Mobile (`< 900px`): Frosted glass-styled `NavigationBar` inside `SafeArea` with 5 destinations: **Home**, **Categories**, **Cart** (with live item count badge), **Orders**, **Profile**.
  - Desktop (`>= 900px`): Expanded Deep Forest (`#183C30`) navigation rail supporting **Home**, **Categories**, **Offers**, **Cart** (live badge), **Orders**, **Profile**.
- **Customer Home Storefront ([storefront_screen.dart](file:///c:/Users/vedan/OneDrive/Desktop/AVRGREEN-Nursery-Platform/frontend/lib/features/customer/presentation/screens/storefront_screen.dart)):**
  - Personalized Glass Welcome & Quick Shopping Access card displaying the authenticated customer's name (`authStateProvider`).
  - Live **Recent Orders** card powered by `ordersListProvider`.
  - Soft Cream (`#F8F5EA`) backdrop and refined responsive grid aspect ratios (`0.55` at `<400px` widths up to `0.73` desktop) eliminating small-phone card clipping.
- **Catalog, Product Cards & Details:**
  - [wishlist_provider.dart](file:///c:/Users/vedan/OneDrive/Desktop/AVRGREEN-Nursery-Platform/frontend/lib/features/customer/data/providers/wishlist_provider.dart): Persistent `SharedPreferences` wishlist (`avrgreen_wishlist_ids`).
  - [compact_product_card.dart](file:///c:/Users/vedan/OneDrive/Desktop/AVRGREEN-Nursery-Platform/frontend/lib/features/catalog/presentation/widgets/compact_product_card.dart): Glass border/radius `16`, wishlist heart toggle, centralized `product.resolvedImagePath`, and bounded image/metadata layout safe down to `320px` viewports.
  - [catalog_screen.dart](file:///c:/Users/vedan/OneDrive/Desktop/AVRGREEN-Nursery-Platform/frontend/lib/features/catalog/presentation/screens/catalog_screen.dart): Availability & Saved filter chips (`All Stock`, `Ready Now`, `Pre-Book`, `Saved (N)`), Sort dropdown (`Featured`, `Price Low → High`, `Price High → Low`, `Top Rated`), Soft Cream background.
  - [product_detail_screen.dart](file:///c:/Users/vedan/OneDrive/Desktop/AVRGREEN-Nursery-Platform/frontend/lib/features/catalog/presentation/screens/product_detail_screen.dart): Live wishlist toggle in `SliverAppBar` + resolved image fallback.
  - [cart_screen.dart](file:///c:/Users/vedan/OneDrive/Desktop/AVRGREEN-Nursery-Platform/frontend/lib/features/customer/presentation/screens/cart_screen.dart): Uses `product.resolvedImagePath` on cart thumbnails.
  - [profile_screen.dart](file:///c:/Users/vedan/OneDrive/Desktop/AVRGREEN-Nursery-Platform/frontend/lib/features/customer/presentation/screens/profile_screen.dart): Soft Cream `#F8F5EA` background and live **Saved Plants & Wishlist** count link.
  - [orders_screen.dart](file:///c:/Users/vedan/OneDrive/Desktop/AVRGREEN-Nursery-Platform/frontend/lib/features/order/presentation/screens/orders_screen.dart) & [order_detail_screen.dart](file:///c:/Users/vedan/OneDrive/Desktop/AVRGREEN-Nursery-Platform/frontend/lib/features/order/presentation/screens/order_detail_screen.dart): Upgraded line-item rows from static leaf icons to `AppProductImage.thumbnail` backed by `ProductImageResolver`.

---

## 3. Centralized Product Image Resolution

- Created [product_image_resolver.dart](file:///c:/Users/vedan/OneDrive/Desktop/AVRGREEN-Nursery-Platform/frontend/lib/core/utils/product_image_resolver.dart) (`ProductImageResolver.resolve(...)`) and integrated across:
  - [app_product_image.dart](file:///c:/Users/vedan/OneDrive/Desktop/AVRGREEN-Nursery-Platform/frontend/lib/core/widgets/app_product_image.dart) (shows Mint Glass neutral category placeholder when `imagePath` is empty instead of defaulting to `tomato.jpg`)
  - [product_model.dart](file:///c:/Users/vedan/OneDrive/Desktop/AVRGREEN-Nursery-Platform/frontend/lib/features/catalog/data/models/product_model.dart) (`resolvedImagePath`)
  - [owner_inventory_models.dart](file:///c:/Users/vedan/OneDrive/Desktop/AVRGREEN-Nursery-Platform/frontend/lib/features/inventory/data/models/owner_inventory_models.dart)
  - [plant_management_screen.dart](file:///c:/Users/vedan/OneDrive/Desktop/AVRGREEN-Nursery-Platform/frontend/lib/features/catalog/presentation/screens/plant_management_screen.dart)
- Full 49-product database mapping is documented in [PRODUCT_IMAGE_AUDIT.md](file:///c:/Users/vedan/OneDrive/Desktop/AVRGREEN-Nursery-Platform/PRODUCT_IMAGE_AUDIT.md).

---

## 4. Admin / Owner Dashboard & Operations

- Updated [dashboard_screen.dart](file:///c:/Users/vedan/OneDrive/Desktop/AVRGREEN-Nursery-Platform/frontend/lib/features/dashboard/presentation/screens/dashboard_screen.dart) & [enterprise_components.dart](file:///c:/Users/vedan/OneDrive/Desktop/AVRGREEN-Nursery-Platform/frontend/lib/core/widgets/enterprise_components.dart):
  - `DashboardStatCard` updated to Modern Glass surface (`18px` radius, `AVRColors.glassBorder`, Mint Glass icon well, subtle soft depth shadow).
  - Admin KPI grid surfaces real PostgreSQL-backed figures for **Total Revenue**, **Pending Orders** (with total order count subtitle), **Product Count** (with ready stock units), **Low Stock Alerts**, **Total Customers** (with pending deliveries), and **Pre-Booked Supply**.
  - Quick navigation strip, Sales Analytics `fl_chart`, Low-Stock Alerts, Recent Transactions, Top Selling Plants, and Calendar inherit Soft Cream + Modern Glass containers while preserving full role-based permissions (`owner`, `manager`, `staff`, `super_admin`) and existing routes.
