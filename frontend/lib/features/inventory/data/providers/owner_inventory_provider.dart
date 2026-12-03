import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../auth/data/providers/auth_provider.dart';
import '../models/owner_inventory_models.dart';

// ─────────────────────────────────────────────────────────────────────────────
// Owner Dashboard Overview Provider
// ─────────────────────────────────────────────────────────────────────────────
final ownerInventoryOverviewProvider = FutureProvider<OwnerDashboardOverview>((ref) async {
  final apiClient = ref.watch(apiClientProvider);
  final response = await apiClient.dio.get('/inventory/owner/overview');
  final data = response.data?['data'];
  if (response.statusCode == 200 && data is Map<String, dynamic>) {
    return OwnerDashboardOverview.fromJson(data);
  }
  throw StateError('Unable to load owner inventory overview');
});

// ─────────────────────────────────────────────────────────────────────────────
// Marketplace Active Announcements Provider (for Farmers & Storefront)
// ─────────────────────────────────────────────────────────────────────────────
final marketplaceAnnouncementsProvider = FutureProvider<List<NurseryAnnouncementModel>>((ref) async {
  final apiClient = ref.watch(apiClientProvider);
  final response = await apiClient.dio.get('/marketplace/announcements');
  final data = response.data?['data'];
  if (response.statusCode == 200 && data is List) {
    return data
        .map((item) => NurseryAnnouncementModel.fromJson(item as Map<String, dynamic>))
        .toList();
  }
  throw StateError('Unable to load nursery announcements');
});

// ─────────────────────────────────────────────────────────────────────────────
// Farmer Pre-Bookings Provider
// ─────────────────────────────────────────────────────────────────────────────
final farmerPreBookingsProvider = FutureProvider.family<List<PreBookingModel>, String>((ref, phone) async {
  final apiClient = ref.watch(apiClientProvider);

  try {
    final response = await apiClient.dio.get('/marketplace/pre-bookings/my', queryParameters: {'phone': phone});
    if (response.data != null && response.data['data'] is List) {
      return (response.data['data'] as List)
          .map((item) => PreBookingModel.fromJson(item as Map<String, dynamic>))
          .toList();
    }
  } catch (_) {}

  return [];
});

// ─────────────────────────────────────────────────────────────────────────────
// Owner Inventory Operations Notifier
// ─────────────────────────────────────────────────────────────────────────────
class OwnerInventoryController extends StateNotifier<AsyncValue<void>> {
  final Ref _ref;

  OwnerInventoryController(this._ref) : super(const AsyncValue.data(null));

  /// Transactionally update ready stock, future stock, pricing, and tray specs
  Future<bool> updateProductStock({
    required String productId,
    required int readyStock,
    required int futureStock,
    required String expectedReadyDate,
    required double plantPrice,
    required double trayPrice,
    required double bulkPrice,
    required int trayCapacity,
    required int minOrderQty,
    required String stockState,
    required bool isPrebookable,
  }) async {
    state = const AsyncValue.loading();
    final apiClient = _ref.read(apiClientProvider);

    try {
      await apiClient.dio.put('/inventory/owner/products/$productId/stock', data: {
        'readyStock': readyStock,
        'futureStock': futureStock,
        'expectedReadyDate': expectedReadyDate,
        'plantPrice': plantPrice,
        'trayPrice': trayPrice,
        'bulkPrice': bulkPrice,
        'trayCapacity': trayCapacity,
        'minOrderQty': minOrderQty,
        'stockState': stockState,
        'isPrebookable': isPrebookable,
      });

      _ref.invalidate(ownerInventoryOverviewProvider);
      state = const AsyncValue.data(null);
      return true;
    } catch (err, stack) {
      state = AsyncValue.error(err, stack);
      return false;
    }
  }

  /// Update Pre-Booking order status
  Future<bool> updatePreBookingStatus({
    required String preBookingId,
    required String status,
    String? notes,
  }) async {
    final apiClient = _ref.read(apiClientProvider);
    try {
      await apiClient.dio.patch('/inventory/owner/pre-bookings/$preBookingId/status', data: {
        'status': status,
        if (notes != null) 'notes': notes,
      });
      _ref.invalidate(ownerInventoryOverviewProvider);
      return true;
    } catch (err) {
      return false;
    }
  }

  /// Broadcast new nursery production announcement
  Future<bool> publishAnnouncement({
    required String title,
    required String content,
    String? crop,
    String? variety,
    int? readyQuantity,
    int? futureQuantity,
    int? expectedDays,
    String unit = 'plants',
  }) async {
    final apiClient = _ref.read(apiClientProvider);
    try {
      await apiClient.dio.post('/inventory/owner/announcements', data: {
        'title': title,
        'content': content,
        if (crop != null) 'crop': crop,
        if (variety != null) 'variety': variety,
        if (readyQuantity != null) 'readyQuantity': readyQuantity,
        if (futureQuantity != null) 'futureQuantity': futureQuantity,
        if (expectedDays != null) 'expectedDays': expectedDays,
        'unit': unit,
      });
      _ref.invalidate(ownerInventoryOverviewProvider);
      _ref.invalidate(marketplaceAnnouncementsProvider);
      return true;
    } catch (err) {
      return false;
    }
  }

  /// Place Farmer advance pre-booking order
  Future<PreBookingModel?> placeFarmerPreBooking({
    required String productId,
    required String farmerName,
    required String farmerPhone,
    String? farmerLocation,
    required String unit,
    required int quantity,
    String? notes,
  }) async {
    final apiClient = _ref.read(apiClientProvider);
    try {
      final response = await apiClient.dio.post('/marketplace/pre-bookings', data: {
        'productId': productId,
        'farmerName': farmerName,
        'farmerPhone': farmerPhone,
        if (farmerLocation != null) 'farmerLocation': farmerLocation,
        'unit': unit,
        'quantity': quantity,
        if (notes != null) 'notes': notes,
      });

      if (response.data != null && response.data['data'] != null) {
        _ref.invalidate(ownerInventoryOverviewProvider);
        return PreBookingModel.fromJson(response.data['data'] as Map<String, dynamic>);
      }
      return null;
    } catch (err) {
      return null;
    }
  }
}

final ownerInventoryControllerProvider =
    StateNotifierProvider<OwnerInventoryController, AsyncValue<void>>((ref) {
  return OwnerInventoryController(ref);
});
