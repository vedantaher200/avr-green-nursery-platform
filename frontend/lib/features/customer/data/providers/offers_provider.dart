import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../auth/data/providers/auth_provider.dart';
import '../models/offer_model.dart';

// ─────────────────────────────────────────────────────────────────────────────
// Farmer Marketplace Public Offers Provider
// ─────────────────────────────────────────────────────────────────────────────

final marketplaceOffersProvider = FutureProvider<List<NurseryOffer>>((ref) async {
  final client = ref.watch(apiClientProvider);
  final response = await client.dio.get('/marketplace/offers');
  final data = response.data['data'] as List<dynamic>? ?? [];
  return data.map((json) => NurseryOffer.fromJson(json as Map<String, dynamic>)).toList();
});

// ─────────────────────────────────────────────────────────────────────────────
// Owner Offers Provider (Filtered by Status)
// ─────────────────────────────────────────────────────────────────────────────

final selectedOwnerOfferTabProvider = StateProvider<String>((ref) => 'all');

final ownerOffersProvider = FutureProvider.autoDispose<List<Map<String, dynamic>>>((ref) async {
  final client = ref.watch(apiClientProvider);
  final tab = ref.watch(selectedOwnerOfferTabProvider);
  try {
    final response = await client.dio.get('/owner/offers', queryParameters: {
      if (tab != 'all') 'status': tab,
    });
    final list = response.data['data'] as List<dynamic>? ?? [];
    return list.map((e) => Map<String, dynamic>.from(e as Map)).toList();
  } catch (e) {
    return [];
  }
});

// ─────────────────────────────────────────────────────────────────────────────
// Offer Details Provider
// ─────────────────────────────────────────────────────────────────────────────

final offerDetailsProvider = FutureProvider.family<Map<String, dynamic>, String>((ref, offerId) async {
  final client = ref.watch(apiClientProvider);
  final response = await client.dio.get('/marketplace/offers/$offerId');
  return Map<String, dynamic>.from(response.data['data'] as Map);
});
