// Centralized, audit-backed product image resolution for AVR GREEN.
//
// Rules enforced across all Customer & Admin surfaces:
// 1. Prefer verified product-specific image URLs or bundled paths when set.
// 2. Otherwise match strictly against verified crop/item assets present in
//    `frontend/assets/images/products/`.
// 3. Never fall back to an unrelated crop photo (e.g., never show Tomato or
//    Chilli for Monstera, Sugarcane, Fiddle Leaf Fig, Ceramic/Terracotta pots).
//    Return `null` instead so `AppProductImage` displays a neutral category placeholder.

enum ImageVerificationStatus {
  verifiedCustom,
  verifiedCrop,
  categoryPlaceholder,
}

class ProductImageResolution {
  final String? imagePath;
  final ImageVerificationStatus status;
  final String cropLabel;
  final String note;

  const ProductImageResolution({
    required this.imagePath,
    required this.status,
    required this.cropLabel,
    required this.note,
  });

  bool get hasVerifiedImage => imagePath != null && imagePath!.isNotEmpty;
}

class ProductImageResolver {
  ProductImageResolver._();

  static const Set<String> verifiedLocalAssets = {
    'assets/images/products/aloe_vera.jpg',
    'assets/images/products/areca_palm.jpg',
    'assets/images/products/ashwagandha.jpg',
    'assets/images/products/bhendi.jpg',
    'assets/images/products/brinjal.jpg',
    'assets/images/products/broccoli.jpg',
    'assets/images/products/cabbage.jpg',
    'assets/images/products/capsicum.jpg',
    'assets/images/products/cauliflower.jpg',
    'assets/images/products/chrysanthemum.jpg',
    'assets/images/products/cucumber.jpg',
    'assets/images/products/green_chilli.jpg',
    'assets/images/products/guava.jpg',
    'assets/images/products/jasmine.jpg',
    'assets/images/products/lemon.jpg',
    'assets/images/products/mango.jpg',
    'assets/images/products/marigold.jpg',
    'assets/images/products/nursery_trays.jpg',
    'assets/images/products/organic_fertilizer.jpg',
    'assets/images/products/pomegranate.jpg',
    'assets/images/products/rose.jpg',
    'assets/images/products/tomato.jpg',
    'assets/images/products/tulsi.jpg',
  };

  /// Resolves a verified image path or returns `imagePath: null` for a neutral
  /// category placeholder when no verified variety/crop photo exists.
  static ProductImageResolution resolve({
    List<String> images = const [],
    String sku = '',
    String commonName = '',
    String crop = '',
    String variety = '',
    String categoryName = '',
  }) {
    final effectiveCrop = crop.trim().isNotEmpty
        ? crop.trim()
        : (categoryName.trim().isNotEmpty ? categoryName.trim() : commonName.trim());

    // 1. Verified explicit image stored on the product record
    if (images.isNotEmpty) {
      final first = images.first.trim();
      if (first.startsWith('http://') || first.startsWith('https://')) {
        return ProductImageResolution(
          imagePath: first,
          status: ImageVerificationStatus.verifiedCustom,
          cropLabel: effectiveCrop,
          note: 'Using remote product image URL from backend record',
        );
      }
      if (verifiedLocalAssets.contains(first)) {
        return ProductImageResolution(
          imagePath: first,
          status: ImageVerificationStatus.verifiedCustom,
          cropLabel: effectiveCrop,
          note: 'Using verified local product asset from backend record',
        );
      }
    }

    // 2. Deterministic crop-level matching (strictly to matching crop assets)
    final haystack =
        '${sku.toLowerCase()} ${commonName.toLowerCase()} ${crop.toLowerCase()} ${variety.toLowerCase()}';

    // Exact disqualifiers for unrelated houseplants/pots/sugarcane that share
    // broad words (e.g., "Golden Pothos" vs "Golden Acre Cabbage").
    if (haystack.contains('monstera') ||
        haystack.contains('fiddle leaf') ||
        haystack.contains('pothos') ||
        haystack.contains('snake plant') ||
        haystack.contains('hibiscus') ||
        haystack.contains('sugarcane') ||
        haystack.contains('coconut') ||
        haystack.contains('ceramic planter') ||
        haystack.contains('terracotta pot')) {
      return ProductImageResolution(
        imagePath: null,
        status: ImageVerificationStatus.categoryPlaceholder,
        cropLabel: effectiveCrop.isEmpty ? 'Nursery Item' : effectiveCrop,
        note: 'No verified species/variety asset bundled; showing neutral category placeholder',
      );
    }

    String? matched;
    String matchedLabel = effectiveCrop;

    if (haystack.contains('capsicum') ||
        haystack.contains('bell pepper') ||
        haystack.contains('shimla') ||
        haystack.contains('indra') ||
        haystack.contains('bachata')) {
      matched = 'assets/images/products/capsicum.jpg';
      matchedLabel = 'Capsicum';
    } else if (haystack.contains('chilli') ||
        haystack.contains('chili') ||
        haystack.contains('mirch') ||
        haystack.contains('balram') ||
        haystack.contains('nandini') ||
        haystack.contains('nandita') ||
        haystack.contains('bullet') ||
        haystack.contains('teja') ||
        haystack.contains('sitara') ||
        haystack.contains('armoor')) {
      matched = 'assets/images/products/green_chilli.jpg';
      matchedLabel = 'Chilli';
    } else if (haystack.contains('tomato') ||
        haystack.contains('tamat') ||
        haystack.contains('abhinav') ||
        haystack.contains('saaho') ||
        haystack.contains('lakshmi') ||
        haystack.contains('sugar ruby') ||
        haystack.contains('us 440')) {
      matched = 'assets/images/products/tomato.jpg';
      matchedLabel = 'Tomato';
    } else if (haystack.contains('brinjal') ||
        haystack.contains('eggplant') ||
        haystack.contains('baingan') ||
        haystack.contains('manjri gota') ||
        haystack.contains('ravaiya') ||
        haystack.contains('panchganga') ||
        haystack.contains('kalpataru')) {
      matched = 'assets/images/products/brinjal.jpg';
      matchedLabel = 'Brinjal';
    } else if (haystack.contains('cabbage') ||
        haystack.contains('band gobhi') ||
        haystack.contains('golden acre') ||
        haystack.contains('green hero')) {
      matched = 'assets/images/products/cabbage.jpg';
      matchedLabel = 'Cabbage';
    } else if (haystack.contains('cauliflower') ||
        haystack.contains('phool gobhi') ||
        haystack.contains('snowball') ||
        haystack.contains('girija')) {
      matched = 'assets/images/products/cauliflower.jpg';
      matchedLabel = 'Cauliflower';
    } else if (haystack.contains('broccoli')) {
      matched = 'assets/images/products/broccoli.jpg';
      matchedLabel = 'Broccoli';
    } else if (haystack.contains('cucumber') ||
        haystack.contains('kheera') ||
        haystack.contains('malini')) {
      matched = 'assets/images/products/cucumber.jpg';
      matchedLabel = 'Cucumber';
    } else if (haystack.contains('okra') ||
        haystack.contains('bhendi') ||
        haystack.contains('ladyfinger') ||
        haystack.contains('radhika') ||
        haystack.contains('singham')) {
      matched = 'assets/images/products/bhendi.jpg';
      matchedLabel = 'Okra / Bhendi';
    } else if (haystack.contains('marigold') ||
        haystack.contains('genda') ||
        haystack.contains('zendu') ||
        haystack.contains('calcutta')) {
      matched = 'assets/images/products/marigold.jpg';
      matchedLabel = 'Marigold';
    } else if (haystack.contains('chrysanthemum') ||
        haystack.contains('shevanti') ||
        haystack.contains('guldaudi')) {
      matched = 'assets/images/products/chrysanthemum.jpg';
      matchedLabel = 'Chrysanthemum';
    } else if (haystack.contains('rose') || haystack.contains('gulab')) {
      matched = 'assets/images/products/rose.jpg';
      matchedLabel = 'Rose';
    } else if (haystack.contains('jasmine') ||
        haystack.contains('mogra') ||
        haystack.contains('chameli')) {
      matched = 'assets/images/products/jasmine.jpg';
      matchedLabel = 'Jasmine';
    } else if (haystack.contains('pomegranate') ||
        haystack.contains('dalimb') ||
        haystack.contains('bhagwa') ||
        haystack.contains('anar')) {
      matched = 'assets/images/products/pomegranate.jpg';
      matchedLabel = 'Pomegranate';
    } else if (haystack.contains('mango') ||
        haystack.contains('amrapali') ||
        haystack.contains('kesar') ||
        haystack.contains('alphonso') ||
        haystack.contains('dasheri')) {
      matched = 'assets/images/products/mango.jpg';
      matchedLabel = 'Mango';
    } else if (haystack.contains('guava') ||
        haystack.contains('amrood') ||
        haystack.contains('safeda') ||
        haystack.contains('taiwan pink') ||
        haystack.contains('lucknow 49')) {
      matched = 'assets/images/products/guava.jpg';
      matchedLabel = 'Guava';
    } else if (haystack.contains('lemon') ||
        haystack.contains('nimbu') ||
        haystack.contains('kagzi')) {
      matched = 'assets/images/products/lemon.jpg';
      matchedLabel = 'Lemon';
    } else if (haystack.contains('ashwagandha') || haystack.contains('nagori')) {
      matched = 'assets/images/products/ashwagandha.jpg';
      matchedLabel = 'Ashwagandha';
    } else if (haystack.contains('aloe') || haystack.contains('korpad')) {
      matched = 'assets/images/products/aloe_vera.jpg';
      matchedLabel = 'Aloe Vera';
    } else if (haystack.contains('tulsi') || haystack.contains('basil')) {
      matched = 'assets/images/products/tulsi.jpg';
      matchedLabel = 'Tulsi';
    } else if (haystack.contains('areca palm')) {
      matched = 'assets/images/products/areca_palm.jpg';
      matchedLabel = 'Areca Palm';
    } else if (haystack.contains('pro-tray') ||
        haystack.contains('nursery tray') ||
        haystack.contains('cavity') && haystack.contains('tray')) {
      matched = 'assets/images/products/nursery_trays.jpg';
      matchedLabel = 'Nursery Trays';
    } else if (haystack.contains('fertilizer') ||
        haystack.contains('vermicompost') ||
        haystack.contains('neem cake') ||
        haystack.contains('seaweed tonic') ||
        haystack.contains('bio-npk')) {
      matched = 'assets/images/products/organic_fertilizer.jpg';
      matchedLabel = 'Organic Inputs';
    }

    if (matched != null) {
      return ProductImageResolution(
        imagePath: matched,
        status: ImageVerificationStatus.verifiedCrop,
        cropLabel: matchedLabel,
        note: 'Verified crop-level photo matched ($matchedLabel)',
      );
    }

    return ProductImageResolution(
      imagePath: null,
      status: ImageVerificationStatus.categoryPlaceholder,
      cropLabel: effectiveCrop.isEmpty ? 'Nursery Plant' : effectiveCrop,
      note: 'No verified crop/variety photo available; rendering neutral placeholder',
    );
  }
}

