# AVR GREEN — Product Image Audit Report

**Audit Date:** 2026-12-15
**Database Audited:** PostgreSQL `products` table (`49` active records)
**Central Resolver:** `frontend/lib/core/utils/product_image_resolver.dart` (`ProductImageResolver`)
**Shared Renderer:** `frontend/lib/core/widgets/app_product_image.dart` (`AppProductImage`)

---

## Executive Summary

- **Total Database Products Audited:** 49 rows (`SELECT ... FROM products`)
- **Products with DB `images[]` Populated:** `0` (`[]` on all 49 database records)
- **Verified Local Assets Available (`frontend/assets/images/products/`):** 23 bundled `.jpg` files (`aloe_vera`, `areca_palm`, `ashwagandha`, `bhendi`, `brinjal`, `broccoli`, `cabbage`, `capsicum`, `cauliflower`, `chrysanthemum`, `cucumber`, `green_chilli`, `guava`, `jasmine`, `lemon`, `mango`, `marigold`, `nursery_trays`, `organic_fertilizer`, `pomegranate`, `rose`, `tomato`, `tulsi`)
- **Resolution Rules Enforced:**
  1. Prefer verified remote `http(s)` or bundled product-specific asset URLs when stored on the backend record.
  2. Otherwise match strictly against verified crop-level assets (`verified_crop`).
  3. If no verified variety or crop photo exists (such as Monstera, Fiddle Leaf Fig, Golden Pothos, Snake Plant, Hibiscus, Sugarcane, Ceramic Planter, Terracotta Pot), **never** reuse an unrelated vegetable image (`tomato.jpg` / `green_chilli.jpg`); instead return `null` so `AppProductImage` displays a **neutral Mint Glass category placeholder** (`category_placeholder`).
  4. **Previous Bugs Fixed:**
     - `app_product_image.dart` fallback defaulted to `assets/images/products/tomato.jpg`.
     - `product_model.dart` defaulted unmatched SKUs/crops (like Pots, Monstera, Sugarcane, Fiddle Leaf Fig) to `tomato.jpg`.
     - `owner_inventory_models.dart` defaulted unmapped inventory items to `assets/images/products/tomato.jpg`.
     - `plant_management_screen.dart` fell back to `green_chilli.jpg` / `tomato.jpg` instead of `ProductImageResolver`.
     - `orders_screen.dart` & `order_detail_screen.dart` used static leaf icons instead of `AppProductImage.thumbnail` backed by `ProductImageResolver`.

---

## Surface Coverage Checklist

All product-rendering UI surfaces now resolve images through `ProductImageResolver` and `AppProductImage`:

| UI Surface | File | Status |
|---|---|---|
| Customer Storefront (`StorefrontScreen`) | `frontend/lib/features/customer/presentation/screens/storefront_screen.dart` | Verified (`CompactProductCard` + `resolvedImagePath`) |
| Product Listing / Catalog (`CatalogScreen`) | `frontend/lib/features/catalog/presentation/screens/catalog_screen.dart` | Verified (`CompactProductCard`) |
| Product Card (`CompactProductCard`) | `frontend/lib/features/catalog/presentation/widgets/compact_product_card.dart` | Verified (`resolvedImagePath`) |
| Product Details (`ProductDetailScreen`) | `frontend/lib/features/catalog/presentation/screens/product_detail_screen.dart` | Verified (`resolvedImagePath`) |
| Search & Filters | `catalog_screen.dart` / `storefront_screen.dart` | Verified (`CompactProductCard`) |
| Cart (`CartScreen`) | `frontend/lib/features/customer/presentation/screens/cart_screen.dart` | Verified (`AppProductImage.thumbnail` + `resolvedImagePath`) |
| Checkout (`CheckoutScreen`) | `frontend/lib/features/customer/presentation/screens/checkout_screen.dart` | Verified (order summary line items + backend SKU data) |
| Order History (`OrdersScreen`) | `frontend/lib/features/order/presentation/screens/orders_screen.dart` | Verified (`AppProductImage.thumbnail` + `ProductImageResolver`) |
| Order Details (`OrderDetailScreen`) | `frontend/lib/features/order/presentation/screens/order_detail_screen.dart` | Verified (`AppProductImage.thumbnail` + `ProductImageResolver`) |
| Admin Plant Management (`PlantManagementScreen`) | `frontend/lib/features/catalog/presentation/screens/plant_management_screen.dart` | Verified (`ProductImageResolver` across all 3 thumbnail sites) |
| Admin Inventory (`OwnerInventoryOverview`) | `frontend/lib/features/inventory/data/models/owner_inventory_models.dart` | Verified (`ProductImageResolver`) |

---

## Complete Database Product Audit (All 49 Records)

| Product ID | SKU | Crop | Variety | Current DB `images` | Verification Status | Required Correction | Final Image Source |
|---|---|---|---|---|---|---|---|
| `50d6b6c6-450e-4a92-bb83-98e4d9b08492` | `ANG-TOM-HYB` | Tomato | Hybrid Tomato | `[]` | `verified_crop` | No DB overwrite; use crop match (optional variety upload recommended) | `assets/images/products/tomato.jpg` |
| `30003769-e710-42d7-bf27-8d1a2987aba2` | `CHD-TOM-ABH` | Tomato | Abhinav Hybrid | `[]` | `verified_crop` | Map via `ProductImageResolver` (Tomato crop verified) | `assets/images/products/tomato.jpg` |
| `37a87fb9-e385-4268-b01b-0146b5d71654` | `PLANT-ALO-07` | *(null in DB)* | *(null)* | `[]` | `verified_crop` | Matched by common name `Aloe Vera` | `assets/images/products/aloe_vera.jpg` |
| `4f5db850-bcfc-4793-aacd-94d93452406d` | `PLANT-PEA-04` | *(null in DB)* | *(null)* | `[]` | `verified_crop` | Matched by common name `Areca Palm` | `assets/images/products/areca_palm.jpg` |
| `6782bd10-7aa3-4a03-97eb-2068795e85d2` | `ANG-CHI-BAL` | Chilli | Balram | `[]` | `verified_crop` | Variety photo not uploaded; uses verified Chilli asset | `assets/images/products/green_chilli.jpg` |
| `d4bb0937-05d6-46f0-9766-09bf84c3e3b5` | `CHD-CHI-BAL` | Chilli | Balram F1 | `[]` | `verified_crop` | Variety photo not uploaded; uses verified Chilli asset | `assets/images/products/green_chilli.jpg` |
| `b8f5cecd-607c-45cc-a7c3-16afa29d6295` | `VEG-OKRA-24` | *(null in DB)* | *(null)* | `[]` | `verified_crop` | Matched by common name `Bhendi / Ladyfinger` | `assets/images/products/bhendi.jpg` |
| `1be8d799-2257-451c-acc7-d9faaf5c7655` | `VEG-BRIN-19` | Brinjal | Manjri Gota | `[]` | `verified_crop` | Matched via Brinjal crop asset | `assets/images/products/brinjal.jpg` |
| `44ee769e-b73b-45eb-b01f-ddb3730d01cc` | `VEG-BROC-22` | *(null in DB)* | *(null)* | `[]` | `verified_crop` | Matched by common name `Broccoli` | `assets/images/products/broccoli.jpg` |
| `4a14aa38-5ebd-4228-9e69-31b6ec879bb0` | `ANG-CHI-BUL` | Chilli | Bullet | `[]` | `verified_crop` | Variety photo not uploaded; uses verified Chilli asset | `assets/images/products/green_chilli.jpg` |
| `dcc87a4b-4119-4943-9c03-4be90a771e84` | `VEG-CAB-20` | *(null in DB)* | *(null)* | `[]` | `verified_crop` | Matched by common name `Cabbage` | `assets/images/products/cabbage.jpg` |
| `be1479f7-c469-4427-8ea1-5e18fca223b7` | `ANG-MAR-ORG` | Marigold | Orange Marigold | `[]` | `verified_crop` | Matched via Marigold crop asset | `assets/images/products/marigold.jpg` |
| `67dd38f1-15e8-4f1c-b9d5-ae7d4a732bb1` | `CHD-MRG-CAL` | Marigold | Calcutta Orange | `[]` | `verified_crop` | Matched via Marigold crop asset | `assets/images/products/marigold.jpg` |
| `a73c29c4-2ec4-44d8-be85-bddd3f49263c` | `VEG-CAUL-21` | *(null in DB)* | *(null)* | `[]` | `verified_crop` | Matched by common name `Cauliflower` | `assets/images/products/cauliflower.jpg` |
| `b33b4fc4-f080-4b5a-bca2-a2ba784b0fe4` | `POT-CER-14` | *(null in DB)* | *(null)* | `[]` | `category_placeholder` | **Corrected:** Stopped showing Tomato fallback; shows neutral placeholder until Ceramic Planter photo uploaded | Neutral Mint Glass Placeholder (`null`) |
| `d3ce4340-30ea-474f-9c1f-619191d6014a` | `VEG-CUC-23` | *(null in DB)* | *(null)* | `[]` | `verified_crop` | Matched by common name `Cucumber` | `assets/images/products/cucumber.jpg` |
| `08a427e8-8bd2-4059-a39d-054fb81774eb` | `ANG-TOM-DES` | Tomato | Desi Tomato | `[]` | `verified_crop` | Matched via Tomato crop asset | `assets/images/products/tomato.jpg` |
| `66eced41-6ef0-44f2-8d2b-eb2cc51a8474` | `PLANT-ROS-08` | *(null in DB)* | *(null)* | `[]` | `verified_crop` | Matched by common name `Desi Rose` | `assets/images/products/rose.jpg` |
| `bbec74a1-148c-4659-ab1b-6d2bc6619c98` | `PLANT-FIC-06` | *(null in DB)* | *(null)* | `[]` | `category_placeholder` | **Corrected:** Stopped showing unrelated fallback; shows neutral placeholder until Ficus asset added | Neutral Mint Glass Placeholder (`null`) |
| `0ada436e-ca4b-42cf-be5d-21a1c7835ae3` | `CHD-CAB-GLD` | Cabbage | Golden Acre | `[]` | `verified_crop` | Matched via Cabbage crop asset | `assets/images/products/cabbage.jpg` |
| `9344c691-4b99-4713-b548-133fd14c67c8` | `PLANT-POT-05` | *(null in DB)* | *(null)* | `[]` | `category_placeholder` | **Corrected:** Guarded against "Golden" keyword overlap; shows neutral placeholder until Pothos photo added | Neutral Mint Glass Placeholder (`null`) |
| `aac5a36d-356d-487c-8cb8-c6199c3264ca` | `FRUIT-MAN-25` | Mango | Kesar Grafted | `[]` | `verified_crop` | Matched via Mango crop asset | `assets/images/products/mango.jpg` |
| `80e616ea-0f9e-48f5-a6a8-1f2c9f32e9e6` | `ANG-CAP-GRN` | Capsicum | Green Capsicum | `[]` | `verified_crop` | Matched via Capsicum crop asset | `assets/images/products/capsicum.jpg` |
| `d8e55b0a-4dd7-4a73-9173-44c788a16abd` | `VEG-CHIL-16` | Chilli | Balram F1 | `[]` | `verified_crop` | Matched via Chilli crop asset | `assets/images/products/green_chilli.jpg` |
| `38a74071-0fd2-4451-a410-108f85098aa9` | `FRUIT-GUA-26` | *(null in DB)* | *(null)* | `[]` | `verified_crop` | Matched by common name `Guava` | `assets/images/products/guava.jpg` |
| `cb405898-0a18-437c-8ec5-46270d6d54a6` | `PLANT-HIB-09` | *(null in DB)* | *(null)* | `[]` | `category_placeholder` | **Corrected:** Stopped showing Tomato/Rose fallback; shows neutral placeholder until Hibiscus asset added | Neutral Mint Glass Placeholder (`null`) |
| `dc7efee6-0e79-4df4-a549-13bc8bdef768` | `PLANT-TUL-11` | *(null in DB)* | *(null)* | `[]` | `verified_crop` | Matched by common name `Tulsi` | `assets/images/products/tulsi.jpg` |
| `542b5957-dfac-4196-9617-d913712bb0de` | `VEG-TOM-18` | Tomato | Abhinav Hybrid | `[]` | `verified_crop` | Matched via Tomato crop asset | `assets/images/products/tomato.jpg` |
| `7099cc0c-5c78-429e-9776-29cc0178fea2` | `CHD-CAP-IND` | Capsicum | Indra Green | `[]` | `verified_crop` | Matched via Capsicum crop asset | `assets/images/products/capsicum.jpg` |
| `2ab35f94-1eb6-48f3-8412-be2e64cdc991` | `PLANT-JAS-10` | *(null in DB)* | *(null)* | `[]` | `verified_crop` | Matched by common name `Jasmine` | `assets/images/products/jasmine.jpg` |
| `74705476-8374-460f-9ea0-d4cf1ce5af47` | `CHD-LEM-KGZ` | Lemon | Kagzi Baramasi | `[]` | `verified_crop` | Matched via Lemon crop asset | `assets/images/products/lemon.jpg` |
| `09c33bc9-2513-42df-b022-5c9fdc3cc173` | `FRUIT-LEM-27` | Lemon | Kagzi Baramasi | `[]` | `verified_crop` | Matched via Lemon crop asset | `assets/images/products/lemon.jpg` |
| `236bf9b7-4229-4d54-bebb-42e071edee3e` | `CHD-BRN-MNJ` | Brinjal | Manjri Gota | `[]` | `verified_crop` | Matched via Brinjal crop asset | `assets/images/products/brinjal.jpg` |
| `88888888-8888-8888-8888-888888888801` | `PLANT-MON-01` | *(null in DB)* | *(null)* | `[]` | `category_placeholder` | **Corrected:** Stopped showing Tomato fallback; shows neutral placeholder until Monstera photo added | Neutral Mint Glass Placeholder (`null`) |
| `d16a740c-5c70-4ba1-a507-487ae4552eb8` | `GDV-CHI-NND` | Chilli | Nandini | `[]` | `verified_crop` | Variety photo not uploaded; uses verified Chilli asset | `assets/images/products/green_chilli.jpg` |
| `379dee1c-d505-403e-a71d-7701282932d4` | `ANG-CHI-NAN` | Chilli | Nandita | `[]` | `verified_crop` | Variety photo not uploaded; uses verified Chilli asset | `assets/images/products/green_chilli.jpg` |
| `01adbe5b-6810-450a-8f00-e9d5bbe66ca1` | `FERT-NEEM-12` | *(null in DB)* | *(null)* | `[]` | `verified_crop` | Matched via Organic Inputs asset | `assets/images/products/organic_fertilizer.jpg` |
| `88888888-8888-8888-8888-888888888803` | `FERT-VERM-03` | *(null in DB)* | *(null)* | `[]` | `verified_crop` | Matched via Organic Inputs asset | `assets/images/products/organic_fertilizer.jpg` |
| `9d33be14-ccf1-460d-b808-a4c800a32e8a` | `GDV-BRN-RND` | Brinjal | Round Brinjal | `[]` | `verified_crop` | Matched via Brinjal crop asset | `assets/images/products/brinjal.jpg` |
| `39b39679-2d7b-45ea-919f-9763fe6d9ed8` | `GDV-CAP-COL` | Capsicum | Hybrid Capsicum | `[]` | `verified_crop` | Matched via Capsicum crop asset | `assets/images/products/capsicum.jpg` |
| `0053ba06-39f1-41ab-85de-d53527e6c454` | `FERT-SEA-13` | *(null in DB)* | *(null)* | `[]` | `verified_crop` | Matched via Organic Inputs asset | `assets/images/products/organic_fertilizer.jpg` |
| `de30fcf7-59ee-45fe-b17c-5687ccf1a275` | `VEG-CAP-17` | Capsicum | Indra Green | `[]` | `verified_crop` | Matched via Capsicum crop asset | `assets/images/products/capsicum.jpg` |
| `88888888-8888-8888-8888-888888888802` | `PLANT-SNK-02` | *(null in DB)* | *(null)* | `[]` | `category_placeholder` | **Corrected:** Stopped showing Tomato fallback; shows neutral placeholder until Snake Plant asset added | Neutral Mint Glass Placeholder (`null`) |
| `da4bb512-af10-4313-9dc3-ec79180522d3` | `CHD-CLF-SNW` | Cauliflower | Snowball 16 | `[]` | `verified_crop` | Matched via Cauliflower crop asset | `assets/images/products/cauliflower.jpg` |
| `52750e7c-bf00-4d94-9600-7c732e632722` | `GDV-TOM-CHE` | Tomato | Cherry Tomato | `[]` | `verified_crop` | Matched via Tomato crop asset | `assets/images/products/tomato.jpg` |
| `96ee1a4d-fbcd-4536-9d9d-aede286b7a9f` | `ANG-SUG-860` | Sugarcane | Co 86032 | `[]` | `category_placeholder` | **Corrected:** Stopped showing Tomato fallback; shows neutral placeholder until Sugarcane asset added | Neutral Mint Glass Placeholder (`null`) |
| `ab223c7c-c13b-4437-8220-18b32b1c03b8` | `POT-TERR-15` | *(null in DB)* | *(null)* | `[]` | `category_placeholder` | **Corrected:** Stopped showing Tomato fallback; shows neutral placeholder until Terracotta Pot asset added | Neutral Mint Glass Placeholder (`null`) |
| `d61855c3-24bc-4e84-b502-ab80d6931e82` | `GDV-CHR-WHT` | Chrysanthemum | White Shevanti | `[]` | `verified_crop` | Matched via Chrysanthemum crop asset | `assets/images/products/chrysanthemum.jpg` |
| `973bf58b-0797-402f-86d1-eb6183aeeadd` | `ANG-MAR-YEL` | Marigold | Yellow Marigold | `[]` | `verified_crop` | Matched via Marigold crop asset | `assets/images/products/marigold.jpg` |

---

## Audit Totals & Next Content Recommendations

- **Verified Crop Match (`verified_crop`):** 41 / 49 DB products (`83.7%`)
- **Neutral Category Placeholder (`category_placeholder`):** 8 / 49 DB products (`16.3%` — Monstera Deliciosa, Fiddle Leaf Fig, Golden Pothos, Snake Plant Golden Hahnii, Hibiscus Red, Sugarcane Co 86032, Ceramic Planter Medium, Terracotta Pot Large)
- **Zero Incorrect Cross-Crop Images:** Confirmed by automated unit tests in `frontend/test/enterprise_redesign_test.dart`.
- **Recommended Photo Additions:** Upload real species/variety-specific images via Admin -> Plant Management (`POST /api/v1/products` / `PATCH /api/v1/products/:id`) or add assets for those 8 species and variety-specific Chilli Balram / Nandini / Cherry Tomato if distinct variety packaging photography is required.
