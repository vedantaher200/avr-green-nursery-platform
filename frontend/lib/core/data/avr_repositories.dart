import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../features/auth/data/providers/auth_provider.dart';
import '../network/api_client.dart';

typedef Json = Map<String, dynamic>;

class _Repository {
  const _Repository(this.client);
  final ApiClient client;

  Future<dynamic> get(String path, {Map<String, dynamic>? query}) async =>
      (await client.dio.get(path, queryParameters: query)).data['data'];
  Future<dynamic> post(String path, [Object? body]) async =>
      (await client.dio.post(path, data: body)).data['data'];
  Future<dynamic> patch(String path, [Object? body]) async =>
      (await client.dio.patch(path, data: body)).data['data'];
  Future<dynamic> put(String path, [Object? body]) async =>
      (await client.dio.put(path, data: body)).data['data'];
  Future<dynamic> delete(String path) async =>
      (await client.dio.delete(path)).data['data'];
}

class CatalogRepository extends _Repository {
  const CatalogRepository(super.client);

  Future<List<Json>> products({
    String? search,
    int page = 1,
    int limit = 50,
    String? sortBy,
    String? sortOrder,
    bool includeInactive = false,
  }) async =>
      List<Json>.from(await get('/products', query: {
        'page': page,
        'limit': limit,
        if (search != null && search.isNotEmpty) 'search': search,
        if (sortBy != null) 'sortBy': sortBy,
        if (sortOrder != null) 'sortOrder': sortOrder,
        if (includeInactive) 'includeInactive': 'true',
      }));

  Future<Json> product(String id) async =>
      Json.from(await get('/products/$id'));

  Future<Json> createProduct(Json body) async =>
      Json.from(await post('/products', body));

  Future<Json> updateProduct(String id, Json body) async =>
      Json.from(await patch('/products/$id', body));

  Future<void> deleteProduct(String id) async => delete('/products/$id');

  Future<List<Json>> categories() async =>
      List<Json>.from(await get('/products/categories/all'));

  Future<Json> createCategory(Json body) async =>
      Json.from(await post('/products/categories', body));
}

class OrderRepository extends _Repository {
  const OrderRepository(super.client);
  Future<List<Json>> orders({int page = 1, int limit = 50, String? status}) async =>
      List<Json>.from(await get('/orders', query: {
        'page': page,
        'limit': limit,
        if (status != null && status != 'all') 'status': status,
      }));
  Future<Json> order(String id) async => Json.from(await get('/orders/$id'));
  Future<Json> create(Json body) async =>
      Json.from(await post('/orders', body));
  Future<Json> updateStatus(String id, String status, {String? notes}) async =>
      Json.from(await patch('/orders/$id/status',
          {'status': status, if (notes != null) 'notes': notes}));
}

class DeliveryRepository extends _Repository {
  const DeliveryRepository(super.client);
  Future<List<Json>> all() async => List<Json>.from(await get('/deliveries'));
  Future<List<Json>> mine() async =>
      List<Json>.from(await get('/deliveries/agent/me'));
  Future<Json> assign(String orderId, String deliveryAgentId) async =>
      Json.from(await post('/deliveries/assign', {
        'orderId': orderId,
        'deliveryAgentId': deliveryAgentId,
      }));
  Future<Json> trackOrder(String orderId) async =>
      Json.from(await get('/deliveries/track/$orderId'));
  Future<void> updateStatus(String id, String status) async =>
      patch('/deliveries/$id/status', {'status': status});
  Future<void> location(String id, double lat, double lng) async =>
      patch('/deliveries/$id/location', {'lat': lat, 'lng': lng});
  Future<void> delivered(String id, {String? notes}) async =>
      post('/deliveries/$id/delivered', {if (notes != null) 'notes': notes});
  Future<void> failed(String id, String reason) async =>
      post('/deliveries/$id/failed', {'reason': reason});
}

class InventoryRepository extends _Repository {
  const InventoryRepository(super.client);
  Future<List<Json>> items(
          {int page = 1, int limit = 50, String? search}) async =>
      List<Json>.from(await get('/inventory', query: {
        'page': page,
        'limit': limit,
        if (search != null && search.isNotEmpty) 'search': search
      }));
  Future<List<Json>> lowStock() async =>
      List<Json>.from(await get('/inventory/low-stock'));
  Future<List<Json>> movements(String productId) async =>
      List<Json>.from(await get('/inventory/movements/$productId'));
  Future<void> adjust(Json body) async => post('/inventory/adjust', body);
  Future<List<Json>> transfers() async =>
      List<Json>.from(await get('/inventory/transfers'));
  Future<Json> transfer(Json body) async =>
      Json.from(await post('/inventory/transfer', body));
  Future<Json> updateTransferStatus(String id, String status) async =>
      Json.from(await patch('/inventory/transfers/$id/status', {'status': status}));
}

class ManagementRepository extends _Repository {
  const ManagementRepository(super.client);

  Future<Json> dashboardSnapshot() async =>
      Json.from(await get('/management/dashboard'));

  Future<List<Json>> locations() async =>
      List<Json>.from(await get('/management/locations'));
  Future<Json> createLocation(Json body) async =>
      Json.from(await post('/management/locations', body));

  // Customers
  Future<List<Json>> customers({String? search, int page = 1, int limit = 50}) async =>
      List<Json>.from(await get('/management/customers', query: {
        'page': page,
        'limit': limit,
        if (search != null && search.isNotEmpty) 'search': search,
      }));
  Future<Json> customerDetail(String id) async =>
      Json.from(await get('/management/customers/$id'));
  Future<Json> createCustomer(Json body) async =>
      Json.from(await post('/management/customers', body));
  Future<Json> updateCustomer(String id, Json body) async =>
      Json.from(await patch('/management/customers/$id', body));

  // Suppliers & Purchase Orders
  Future<List<Json>> suppliers() async =>
      List<Json>.from(await get('/management/suppliers'));
  Future<Json> createSupplier(Json body) async =>
      Json.from(await post('/management/suppliers', body));
  Future<List<Json>> purchases() async =>
      List<Json>.from(await get('/management/purchases'));
  Future<Json> createPurchase(Json body) async =>
      Json.from(await post('/management/purchases', body));
  Future<void> receivePurchase(String id) async =>
      post('/management/purchases/$id/receive');

  // Payments & Invoices
  Future<List<Json>> payments() async =>
      List<Json>.from(await get('/management/payments'));
  Future<List<Json>> invoices() async =>
      List<Json>.from(await get('/invoices'));
  Future<Json> recordPayment(Json body) async =>
      Json.from(await post('/management/payments', body));

  // Staff, Roles, Attendance
  Future<List<Json>> roles() async =>
      List<Json>.from(await get('/management/roles'));
  Future<List<Json>> staff() async =>
      List<Json>.from(await get('/management/staff'));
  Future<Json> createStaff(Json body) async =>
      Json.from(await post('/management/staff', body));
  Future<Json> updateStaff(String id, Json body) async =>
      Json.from(await patch('/management/staff/$id', body));
  Future<void> deleteStaff(String id) async => delete('/management/staff/$id');

  Future<List<Json>> attendance({String? date}) async =>
      List<Json>.from(await get('/management/attendance', query: {
        if (date != null) 'date': date,
      }));
  Future<Json> markAttendance(Json body) async =>
      Json.from(await post('/management/attendance', body));

  // Notifications & Audit Logs
  Future<List<Json>> notifications() async =>
      List<Json>.from(await get('/management/notifications'));
  Future<void> markNotificationRead(String id) async =>
      patch('/management/notifications/$id/read');
  Future<List<Json>> auditLogs() async =>
      List<Json>.from(await get('/management/audit-logs'));

  // Settings
  Future<Json> settings() async => Json.from(await get('/management/settings'));
  Future<Json> updateSettings(Json body) async =>
      Json.from(await put('/management/settings', body));

  // Super Admin
  Future<List<Json>> adminTenants() async =>
      List<Json>.from(await get('/management/admin/tenants'));
  Future<List<Json>> adminPlans() async =>
      List<Json>.from(await get('/management/admin/plans'));
  Future<Json> updateTenantStatus(String id, String status) async =>
      Json.from(await patch('/management/admin/tenants/$id/status', {'status': status}));
  Future<List<Json>> adminAuditLogs() async =>
      List<Json>.from(await get('/management/admin/audit-logs'));
}

class ReportRepository extends _Repository {
  const ReportRepository(super.client);
  Future<Json> dashboard({String? range, String? from, String? to}) async =>
      Json.from(await get('/reports/dashboard', query: {
        if (range != null) 'range': range,
        if (from != null) 'from': from,
        if (to != null) 'to': to,
      }));
  Future<List<Json>> sales({String? from, String? to, String? range}) async =>
      List<Json>.from(await get('/reports/sales', query: {
        if (from != null) 'from': from,
        if (to != null) 'to': to,
        if (range != null) 'range': range,
      }));
  Future<List<Json>> valuation() async =>
      List<Json>.from(await get('/reports/inventory-valuation'));
  Future<List<Json>> topCustomers() async =>
      List<Json>.from(await get('/reports/top-customers'));
  Future<Json> profitExpense({String? range, String? from, String? to}) async =>
      Json.from(await get('/reports/profit-expense', query: {
        if (range != null) 'range': range,
        if (from != null) 'from': from,
        if (to != null) 'to': to,
      }));
  Future<List<Json>> expenses() async =>
      List<Json>.from(await get('/reports/expenses'));
  Future<Json> createExpense(Json body) async =>
      Json.from(await post('/reports/expenses', body));
  Future<void> deleteExpense(String id) async => delete('/reports/expenses/$id');
  Future<String> exportCsv(String type, {String? range}) async {
    final res = await client.dio.get<String>(
      '/reports/export',
      queryParameters: {'type': type, if (range != null) 'range': range},
    );
    return res.data ?? '';
  }
}

final catalogRepositoryProvider =
    Provider((ref) => CatalogRepository(ref.watch(apiClientProvider)));
final orderRepositoryProvider =
    Provider((ref) => OrderRepository(ref.watch(apiClientProvider)));
final deliveryRepositoryProvider =
    Provider((ref) => DeliveryRepository(ref.watch(apiClientProvider)));
final inventoryRepositoryProvider =
    Provider((ref) => InventoryRepository(ref.watch(apiClientProvider)));
final managementRepositoryProvider =
    Provider((ref) => ManagementRepository(ref.watch(apiClientProvider)));
final reportRepositoryProvider =
    Provider((ref) => ReportRepository(ref.watch(apiClientProvider)));

final productsProvider = FutureProvider<List<Json>>(
    (ref) => ref.watch(catalogRepositoryProvider).products());
final categoriesProvider = FutureProvider<List<Json>>(
    (ref) => ref.watch(catalogRepositoryProvider).categories());
final ordersProvider = FutureProvider<List<Json>>(
    (ref) => ref.watch(orderRepositoryProvider).orders());
final deliveriesProvider = FutureProvider<List<Json>>(
    (ref) => ref.watch(deliveryRepositoryProvider).mine());
final inventoryProvider = FutureProvider<List<Json>>(
    (ref) => ref.watch(inventoryRepositoryProvider).items());
final reportDashboardProvider = FutureProvider<Json>(
    (ref) => ref.watch(reportRepositoryProvider).dashboard());
final notificationsProvider = FutureProvider<List<Json>>(
    (ref) => ref.watch(managementRepositoryProvider).notifications());
