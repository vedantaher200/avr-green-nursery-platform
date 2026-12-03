import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:avrgreen/core/data/avr_repositories.dart';
import '../../../auth/data/providers/auth_provider.dart';
import '../../../catalog/data/providers/catalog_provider.dart';
import '../../../inventory/data/providers/owner_inventory_provider.dart';
import 'package:avrgreen/features/customer/data/providers/cart_provider.dart';

class OrderRecord {
  final String id;
  final String orderNumber;
  final String status;
  final double totalAmount;
  final double subtotal;
  final double taxAmount;
  final double discountAmount;
  final String paymentMethod;
  final String paymentStatus;
  final String createdAt;
  final String locationName;
  final String? nurseryName;
  final String? customerName;
  final List<dynamic> items;

  const OrderRecord({
    required this.id,
    required this.orderNumber,
    required this.status,
    required this.totalAmount,
    required this.subtotal,
    required this.taxAmount,
    this.discountAmount = 0.0,
    this.paymentMethod = 'upi',
    this.paymentStatus = 'pending',
    required this.createdAt,
    required this.locationName,
    this.nurseryName,
    this.customerName,
    this.items = const [],
  });

  factory OrderRecord.fromJson(Map<String, dynamic> json) {
    final firstName = json['first_name'] as String?;
    final lastName = json['last_name'] as String?;
    final fullName = firstName != null
        ? [firstName, lastName].where((s) => s != null && s.isNotEmpty).join(' ')
        : null;

    return OrderRecord(
      id: json['id'] as String? ?? '',
      orderNumber: json['order_number'] as String? ?? '',
      status: json['status'] as String? ?? 'pending_payment',
      totalAmount: double.tryParse(json['total_amount']?.toString() ?? '0') ?? 0.0,
      subtotal: double.tryParse(json['subtotal']?.toString() ?? '0') ?? 0.0,
      taxAmount: double.tryParse(json['tax_amount']?.toString() ?? '0') ?? 0.0,
      discountAmount: double.tryParse(json['discount_amount']?.toString() ?? '0') ?? 0.0,
      paymentMethod: json['payment_method'] as String? ?? 'upi',
      paymentStatus: json['payment_status'] as String? ?? 'pending',
      createdAt: json['created_at']?.toString() ?? DateTime.now().toIso8601String(),
      locationName: json['location_name'] as String? ?? 'Nursery Branch',
      nurseryName: json['nursery_name'] as String?,
      customerName: fullName,
      items: json['items'] as List<dynamic>? ?? const [],
    );
  }
}

final ordersListProvider = FutureProvider<List<OrderRecord>>((ref) async {
  final apiClient = ref.watch(apiClientProvider);
  final response = await apiClient.dio.get('/orders', queryParameters: {'limit': 50});
  final raw = response.data['data'];
  if (response.statusCode == 200 && raw is List) {
    return raw.map((json) => OrderRecord.fromJson(Map<String, dynamic>.from(json))).toList();
  }
  throw StateError('Unexpected response while fetching orders');
});

final orderDetailProvider = FutureProvider.family<OrderRecord, String>((ref, orderId) async {
  final apiClient = ref.watch(apiClientProvider);
  final response = await apiClient.dio.get('/orders/$orderId');
  final raw = response.data['data'];
  if (response.statusCode == 200 && raw is Map) {
    return OrderRecord.fromJson(Map<String, dynamic>.from(raw));
  }
  throw StateError('Order not found');
});

class PlaceOrderService {
  static Future<OrderRecord> checkoutAndPlaceOrder({
    required WidgetRef ref,
    required CartState cart,
    required String street,
    required String city,
    required String state,
    required String pincode,
    required String paymentMethod,
    String? offerId,
    String? notes,
  }) async {
    final apiClient = ref.read(apiClientProvider);

    // Resolve the fulfilling locationId for the cart's selected nursery tenant
    String locationId = '55555555-5555-5555-5555-555555555501';
    if (cart.currentTenantId != null) {
      try {
        final nurseryRes = await apiClient.dio.get('/marketplace/nurseries/${cart.currentTenantId}');
        final resolvedLoc = nurseryRes.data?['data']?['locationId'] as String?;
        if (resolvedLoc != null && resolvedLoc.isNotEmpty) {
          locationId = resolvedLoc;
        }
      } catch (_) {}
    }

    final payload = {
      'locationId': locationId,
      'shippingAddress': {
        'street': street,
        'city': city,
        'state': state,
        'pincode': pincode,
      },
      'items': cart.items
          .map((i) => {
                'productId': i.product.id,
                'quantity': i.quantity,
              })
          .toList(),
      'paymentMethod': paymentMethod,
      if (offerId != null) 'offerId': offerId,
      if (notes != null && notes.isNotEmpty) 'notes': notes,
    };

    final response = await apiClient.dio.post('/orders', data: payload);
    if (response.statusCode != 201 || response.data?['data'] == null) {
      throw StateError('Failed to create order');
    }

    var order = OrderRecord.fromJson(Map<String, dynamic>.from(response.data['data']));

    // For online payment methods, initiate & verify via backend PaymentProvider
    if (paymentMethod != 'cash') {
      final idempotencyKey = 'pay_${order.id}_${DateTime.now().millisecondsSinceEpoch}';
      final initRes = await apiClient.dio.post('/management/payments/initiate', data: {
        'orderId': order.id,
        'method': paymentMethod,
        'idempotencyKey': idempotencyKey,
      });
      final paymentId = initRes.data['data']['checkout']['paymentId'] as String;

      await apiClient.dio.post('/management/payments/verify', data: {
        'orderId': order.id,
        'paymentId': paymentId,
        'method': paymentMethod,
      });

      final refreshed = await apiClient.dio.get('/orders/${order.id}');
      order = OrderRecord.fromJson(Map<String, dynamic>.from(refreshed.data['data']));
    }

    ref.read(cartProvider.notifier).clearCart();
    ref.invalidate(ordersListProvider);
    ref.invalidate(catalogListProvider);
    ref.invalidate(ownerInventoryOverviewProvider);
    ref.invalidate(reportDashboardProvider);
    ref.invalidate(notificationsProvider);
    return order;
  }
}
