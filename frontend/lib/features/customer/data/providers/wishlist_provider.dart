import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Persistent local wishlist storing saved plant product IDs for Customer/Farmer browsing.
class WishlistNotifier extends StateNotifier<Set<String>> {
  WishlistNotifier() : super(<String>{}) {
    _load();
  }

  static const String _prefKey = 'avrgreen_wishlist_ids';

  Future<void> _load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final list = prefs.getStringList(_prefKey);
      if (list != null) {
        state = list.toSet();
      }
    } catch (_) {}
  }

  Future<void> toggle(String productId) async {
    final next = Set<String>.from(state);
    if (!next.add(productId)) {
      next.remove(productId);
    }
    state = next;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setStringList(_prefKey, next.toList());
    } catch (_) {}
  }
}

final wishlistProvider =
    StateNotifierProvider<WishlistNotifier, Set<String>>((ref) {
  return WishlistNotifier();
});
