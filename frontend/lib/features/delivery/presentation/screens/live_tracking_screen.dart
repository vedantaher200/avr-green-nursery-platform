import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:socket_io_client/socket_io_client.dart' as io;
import 'package:url_launcher/url_launcher.dart';
import '../../../../core/data/avr_repositories.dart';
import '../../../../core/localization/app_strings.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/enterprise_components.dart';
import '../../../auth/data/providers/auth_provider.dart';

class LiveTrackingScreen extends ConsumerStatefulWidget {
  final String deliveryId;

  const LiveTrackingScreen({super.key, required this.deliveryId});

  @override
  ConsumerState<LiveTrackingScreen> createState() => _LiveTrackingScreenState();
}

class _LiveTrackingScreenState extends ConsumerState<LiveTrackingScreen> {
  bool _isLoading = true;
  String? _error;
  Map<String, dynamic> _track = {};
  io.Socket? _socket;
  double? _liveLat;
  double? _liveLng;

  @override
  void initState() {
    super.initState();
    Future.microtask(_loadTracking);
  }

  @override
  void dispose() {
    _socket?.dispose();
    super.dispose();
  }

  Future<void> _loadTracking() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });
    try {
      final data = await ref.read(deliveryRepositoryProvider).trackOrder(widget.deliveryId);
      if (!mounted) return;
      setState(() {
        _track = data;
        _liveLat = double.tryParse((data['current_lat'] ?? '').toString());
        _liveLng = double.tryParse((data['current_lng'] ?? '').toString());
        _isLoading = false;
      });
      _connectSocketIfAvailable(data['id']?.toString());
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString().replaceFirst('Exception: ', '');
        _isLoading = false;
      });
    }
  }

  Future<void> _connectSocketIfAvailable(String? deliveryUuid) async {
    if (deliveryUuid == null || deliveryUuid.isEmpty) return;
    final token = await ref.read(secureStorageProvider).read(key: 'access_token');
    if (token == null || token.isEmpty) return;
    final apiUri = Uri.parse(ref.read(apiClientProvider).dio.options.baseUrl);
    final socketBase = '${apiUri.scheme}://${apiUri.authority}/tracking';

    _socket?.dispose();
    final sock = io.io(
      socketBase,
      io.OptionBuilder()
          .setTransports(['websocket', 'polling'])
          .setAuth({'token': token})
          .disableAutoConnect()
          .build(),
    );

    sock.onConnect((_) => sock.emit('track:delivery', deliveryUuid));
    sock.on('location:changed', (payload) {
      if (!mounted || payload is! Map) return;
      setState(() {
        _liveLat = double.tryParse((payload['lat'] ?? '').toString()) ?? _liveLat;
        _liveLng = double.tryParse((payload['lng'] ?? '').toString()) ?? _liveLng;
      });
    });
    sock.on('delivery:status_changed', (payload) {
      if (!mounted || payload is! Map) return;
      setState(() => _track = {..._track, 'status': payload['status']});
    });

    sock.connect();
    _socket = sock;
  }

  int _progressStage(String deliveryStatus, String orderStatus) {
    if (deliveryStatus == 'delivered' || orderStatus == 'delivered') return 4;
    if (deliveryStatus == 'in_transit' || deliveryStatus == 'picked_up') return 3;
    if (deliveryStatus == 'assigned' || orderStatus == 'dispatched') return 2;
    if (orderStatus == 'packed' || orderStatus == 'confirmed') return 1;
    return 0;
  }

  @override
  Widget build(BuildContext context) {
    ref.watch(appLanguageProvider);
    final isCustomer = ref.watch(authStateProvider).isCustomer;
    final deliveryStatus = (_track['status'] ?? 'pending').toString();
    final orderStatus = (_track['order_status'] ?? 'confirmed').toString();
    final stage = _progressStage(deliveryStatus, orderStatus);
    final agentFirst = _track['agent_first']?.toString() ?? '';
    final agentLast = _track['agent_last']?.toString() ?? '';
    final agentName = '$agentFirst $agentLast'.trim();
    final agentPhone = _track['agent_phone']?.toString() ?? '';
    final orderNumber = _track['order_number']?.toString() ?? widget.deliveryId;

    final body = _isLoading
        ? const LoadingStateWidget(message: 'Fetching tracking status...')
        : _error != null
            ? ErrorStateWidget(message: _error!, onRetry: _loadTracking)
            : RefreshIndicator(
                color: AVRColors.primaryGreen,
                onRefresh: _loadTracking,
                child: SingleChildScrollView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  child: EnterprisePageContainer(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        SectionHeader(
                          title: 'Live Tracking • #$orderNumber',
                          subtitle: 'Real-time dispatch milestones and GPS telemetry',
                          trailing: Wrap(
                            spacing: 8,
                            children: [
                              OutlinedButton.icon(
                                onPressed: () => context.pop(),
                                icon: const Icon(Icons.arrow_back_rounded, size: 17),
                                label: const Text('Back'),
                              ),
                              OutlinedButton.icon(
                                onPressed: _loadTracking,
                                icon: const Icon(Icons.refresh_rounded, size: 17),
                                label: const Text('Refresh'),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 16),

                        // Route Visualization Card
                        Card(
                          clipBehavior: Clip.antiAlias,
                          child: SizedBox(
                            height: 210,
                            width: double.infinity,
                            child: Container(
                              color: AVRColors.enterpriseGreenSurface,
                              child: Stack(
                                alignment: Alignment.center,
                                children: [
                                  CustomPaint(size: const Size(double.infinity, 210), painter: _RoutePainter()),
                                  Positioned(
                                    left: 36,
                                    top: 58,
                                    child: _mapPin(Icons.storefront_rounded, AVRColors.deepEmerald, ref.tr('nursery_branch')),
                                  ),
                                  Positioned(
                                    left: stage >= 4 ? null : (stage >= 2 ? 170 : 95),
                                    right: stage >= 4 ? 48 : null,
                                    top: stage >= 4 ? 88 : 84,
                                    child: _mapPin(
                                      Icons.local_shipping_rounded,
                                      AVRColors.terracotta,
                                      deliveryStatus.toUpperCase().replaceAll('_', ' '),
                                    ),
                                  ),
                                  Positioned(
                                    right: 36,
                                    bottom: 42,
                                    child: _mapPin(Icons.home_rounded, AVRColors.success, ref.tr('customer_home')),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 16),

                        Card(
                          child: Padding(
                            padding: const EdgeInsets.all(18),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                  children: [
                                    Text('Dispatch Agent & Telemetry', style: AVRTextStyles.titleMedium),
                                    StatusBadge(status: orderStatus),
                                  ],
                                ),
                                if (_liveLat != null && _liveLng != null) ...[
                                  const SizedBox(height: 6),
                                  Text(
                                    'Latest GPS Coordinates: ${_liveLat!.toStringAsFixed(5)}, ${_liveLng!.toStringAsFixed(5)}',
                                    style: AVRTextStyles.bodySmall.copyWith(color: AVRColors.enterpriseTextSecondary),
                                  ),
                                ],
                                const Divider(height: 22),
                                Row(
                                  children: [
                                    Container(
                                      width: 44,
                                      height: 44,
                                      decoration: BoxDecoration(
                                        color: AVRColors.enterpriseGreenSurface,
                                        borderRadius: BorderRadius.circular(12),
                                      ),
                                      child: const Icon(Icons.person_outline_rounded, color: AVRColors.primaryGreen),
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            agentName.isEmpty ? 'Rider assignment pending' : agentName,
                                            style: AVRTextStyles.titleSmall,
                                          ),
                                          Text(
                                            agentPhone.isEmpty ? 'AVR GREEN Logistics Desk' : agentPhone,
                                            style: AVRTextStyles.bodySmall.copyWith(color: AVRColors.enterpriseTextSecondary),
                                          ),
                                        ],
                                      ),
                                    ),
                                    if (agentPhone.isNotEmpty)
                                      OutlinedButton.icon(
                                        onPressed: () => launchUrl(Uri.parse('tel:${agentPhone.replaceAll(' ', '')}')),
                                        icon: const Icon(Icons.phone_outlined, size: 17),
                                        label: const Text('Call Rider'),
                                      ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(height: 16),

                        Card(
                          child: Padding(
                            padding: const EdgeInsets.all(18),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text('Delivery Milestones', style: AVRTextStyles.titleMedium),
                                const SizedBox(height: 14),
                                _buildMilestone('Order Confirmed', stage >= 1),
                                _buildMilestone('Packed & Quality Checked', stage >= 1),
                                _buildMilestone('Dispatched from Nursery', stage >= 2),
                                _buildMilestone('Out for Delivery', stage >= 3),
                                _buildMilestone('Delivered to Customer', stage >= 4, isLast: true),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(height: 32),
                      ],
                    ),
                  ),
                ),
              );

    if (isCustomer) {
      return Scaffold(
        backgroundColor: Theme.of(context).scaffoldBackgroundColor,
        appBar: AppBar(title: Text('Track #$orderNumber')),
        body: body,
      );
    }

    return body;
  }

  Widget _mapPin(IconData icon, Color color, String label) {
    return Column(
      children: [
        Container(
          padding: const EdgeInsets.all(9),
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
          child: Icon(icon, color: Colors.white, size: 20),
        ),
        const SizedBox(height: 4),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
          decoration: BoxDecoration(
            color: AVRColors.whiteSurface,
            borderRadius: BorderRadius.circular(6),
            border: Border.all(color: AVRColors.enterpriseBorder),
          ),
          child: Text(label, style: AVRTextStyles.labelSmall.copyWith(fontSize: 10)),
        ),
      ],
    );
  }

  Widget _buildMilestone(String title, bool done, {bool isLast = false}) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Column(
          children: [
            Container(
              width: 20,
              height: 20,
              decoration: BoxDecoration(
                color: done ? AVRColors.success : AVRColors.enterpriseBorder,
                shape: BoxShape.circle,
              ),
              child: Icon(done ? Icons.check : Icons.circle, size: 11, color: Colors.white),
            ),
            if (!isLast)
              Container(
                width: 2,
                height: 26,
                color: done ? AVRColors.success : AVRColors.enterpriseBorder,
              ),
          ],
        ),
        const SizedBox(width: 12),
        Padding(
          padding: const EdgeInsets.only(top: 1),
          child: Text(
            title,
            style: AVRTextStyles.titleSmall.copyWith(
              color: done ? AVRColors.enterpriseTextPrimary : AVRColors.enterpriseTextSecondary,
              fontWeight: done ? FontWeight.w700 : FontWeight.w500,
            ),
          ),
        ),
      ],
    );
  }
}

class _RoutePainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = AVRColors.primaryGreen.withValues(alpha: 0.4)
      ..strokeWidth = 3
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;

    final path = Path()
      ..moveTo(60, 82)
      ..quadraticBezierTo(size.width * 0.48, 165, size.width - 60, size.height - 64);

    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
