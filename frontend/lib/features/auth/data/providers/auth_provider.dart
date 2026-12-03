import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:dio/dio.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import '../../../../core/network/api_client.dart';

// ─────────────────────────────────────────────────────────────────────────────
// Auth State & Providers (Riverpod)
// ─────────────────────────────────────────────────────────────────────────────

class AuthState {
  final bool isAuthenticated;
  final String? userId;
  final String? role;
  final String? tenantId;
  final String? firstName;
  final String? lastName;
  final String? email;
  final String? phone;
  final String? accessToken;

  const AuthState({
    this.isAuthenticated = false,
    this.userId,
    this.role,
    this.tenantId,
    this.firstName,
    this.lastName,
    this.email,
    this.phone,
    this.accessToken,
  });

  String get fullName =>
      [firstName, lastName].where((e) => e != null && e.trim().isNotEmpty).join(' ');

  AuthState copyWith({
    bool? isAuthenticated,
    String? userId,
    String? role,
    String? tenantId,
    String? firstName,
    String? lastName,
    String? email,
    String? phone,
    String? accessToken,
  }) {
    return AuthState(
      isAuthenticated: isAuthenticated ?? this.isAuthenticated,
      userId: userId ?? this.userId,
      role: role ?? this.role,
      tenantId: tenantId ?? this.tenantId,
      firstName: firstName ?? this.firstName,
      lastName: lastName ?? this.lastName,
      email: email ?? this.email,
      phone: phone ?? this.phone,
      accessToken: accessToken ?? this.accessToken,
    );
  }

  bool get isOwner => role == 'owner';
  bool get isManager => role == 'manager';
  bool get isSuperAdmin => role == 'super_admin';
  bool get isCustomer => role == 'customer';
  bool get isStaff => role == 'staff';
  bool get isDeliveryAgent => role == 'delivery_agent';
  bool get isSupplier => role == 'supplier';
  bool get canManageInventory => isOwner || isManager || isStaff;
  bool get canViewReports => isOwner || isManager || isSuperAdmin;
}

class AuthStateNotifier extends StateNotifier<AuthState> {
  AuthStateNotifier(this._client, this._storage) : super(const AuthState()) {
    restore();
  }
  final ApiClient _client;
  final FlutterSecureStorage _storage;

  Future<void> restore() async {
    final token = await _storage.read(key: 'access_token');
    if (token == null) return;
    try {
      final response = await _client.dio.get('/auth/me');
      final data = response.data['data'] as Map<String, dynamic>;
      state = AuthState(
        isAuthenticated: true,
        userId: data['userId'],
        role: data['roleName'],
        tenantId: data['tenantId'],
        firstName: data['firstName'],
        lastName: data['lastName'],
        email: data['email'],
        phone: data['phone'],
        accessToken: token,
      );
    } on DioException {
      await logout();
    }
  }

  Future<void> _saveAndLoadProfile(Map<String, dynamic> loginData) async {
    final token = loginData['accessToken'] as String;
    await _storage.write(key: 'access_token', value: token);
    await _storage.write(
      key: 'refresh_token',
      value: loginData['refreshToken'] as String,
    );
    final me = await _client.dio.get('/auth/me');
    final profile = me.data['data'] as Map<String, dynamic>;
    state = AuthState(
      isAuthenticated: true,
      userId: profile['userId'],
      role: profile['roleName'],
      tenantId: profile['tenantId'],
      firstName: profile['firstName'],
      lastName: profile['lastName'],
      email: profile['email'],
      phone: profile['phone'],
      accessToken: token,
    );
  }

  Future<void> loginWithPassword(String email, String password) async {
    final response = await _client.dio
        .post('/auth/login', data: {'email': email, 'password': password});
    final data = response.data['data'] as Map<String, dynamic>;
    if (data['requiresMfa'] == true) {
      throw StateError('Multi-factor verification is required.');
    }
    await _saveAndLoadProfile(data);
  }

  Future<void> loginWithPhoneAndPin(String phone, String pin) async {
    final cleanPhone = phone.trim();
    final response = await _client.dio
        .post('/auth/login', data: {'phone': cleanPhone, 'pin': pin.trim()});
    final data = response.data['data'] as Map<String, dynamic>;
    if (data['requiresMfa'] == true) {
      throw StateError('Multi-factor verification is required.');
    }
    await _saveAndLoadProfile(data);
  }

  Future<void> registerFarmer({
    required String phone,
    required String pin,
    String? firstName,
    String? lastName,
    String? email,
  }) async {
    final cleanPhone = phone.trim();
    await _client.dio.post('/auth/register', data: {
      'phone': cleanPhone,
      'pin': pin.trim(),
      'firstName': firstName?.trim() ?? 'Farmer',
      if (lastName != null && lastName.trim().isNotEmpty) 'lastName': lastName.trim(),
      if (email != null && email.trim().isNotEmpty) 'email': email.trim(),
      'role': 'customer',
    });
    await loginWithPhoneAndPin(cleanPhone, pin);
  }

  Future<void> registerOwner({
    required String firstName,
    required String lastName,
    required String email,
    required String phone,
    required String password,
    required String nurseryName,
  }) async {
    await _client.dio.post('/auth/register', data: {
      'firstName': firstName.trim(),
      'lastName': lastName.trim(),
      'email': email.trim(),
      'phone': phone.trim(),
      'password': password,
      'nurseryName': nurseryName.trim(),
      'role': 'owner',
    });
    await loginWithPassword(email.trim(), password);
  }

  Future<Map<String, dynamic>> forgotPassword(String identifier) async {
    final isEmail = identifier.contains('@');
    final res = await _client.dio.post('/auth/forgot-password', data: {
      if (isEmail) 'email': identifier.trim() else 'phone': identifier.trim(),
    });
    return Map<String, dynamic>.from(res.data['data'] ?? {});
  }

  Future<void> resetPassword(String token, String newPassword) async {
    await _client.dio.post('/auth/reset-password', data: {
      'token': token.trim(),
      'newPassword': newPassword,
    });
  }

  Future<void> changePassword(String currentPassword, String newPassword) async {
    await _client.dio.post('/auth/change-password', data: {
      'currentPassword': currentPassword,
      'newPassword': newPassword,
    });
  }

  Future<void> updateProfile({
    String? firstName,
    String? lastName,
    String? phone,
  }) async {
    final res = await _client.dio.patch('/auth/profile', data: {
      if (firstName != null) 'firstName': firstName.trim(),
      if (lastName != null) 'lastName': lastName.trim(),
      if (phone != null) 'phone': phone.trim(),
    });
    final profile = res.data['data'] as Map<String, dynamic>;
    state = state.copyWith(
      firstName: profile['firstName'],
      lastName: profile['lastName'],
      phone: profile['phone'],
      email: profile['email'],
    );
  }

  Future<void> login({
    required String userId,
    required String role,
    required String firstName,
    String? tenantId,
    String? accessToken,
  }) async {
    state = AuthState(
      isAuthenticated: true,
      userId: userId,
      role: role,
      tenantId: tenantId,
      firstName: firstName,
      accessToken: accessToken,
    );
  }

  Future<void> logout() async {
    try {
      final token = await _storage.read(key: 'access_token');
      final refreshToken = await _storage.read(key: 'refresh_token');
      if (token != null) {
        await _client.dio.post('/auth/logout', data: {
          if (refreshToken != null) 'refreshToken': refreshToken,
        });
      }
    } catch (_) {
      // Best-effort server revocation
    }
    await _storage.deleteAll();
    state = const AuthState();
  }
}

final secureStorageProvider = Provider((_) => const FlutterSecureStorage());
final apiClientProvider = Provider<ApiClient>((ref) {
  final client = ApiClient(ref.watch(secureStorageProvider));
  client.configure();
  return client;
});

final authStateProvider = StateNotifierProvider<AuthStateNotifier, AuthState>(
  (ref) => AuthStateNotifier(
      ref.watch(apiClientProvider), ref.watch(secureStorageProvider)),
);
