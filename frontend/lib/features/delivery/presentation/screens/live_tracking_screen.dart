import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:socket_io_client/socket_io_client.dart' as io;
import 'package:url_launcher/url_launcher.dart';
import '../../../../core/data/avr_repositories.dart';
import '../../../../core/localization/app_strings.dart';
import '../../../../core/theme/app_theme.dart';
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
    final deliveryStatus = (_track['status'] ?? 'pending').toString();
    final orderStatus = (_track['order_status'] ?? 'confirmed').toString();
    final stage = _progressStage(deliveryStatus, orderStatus);
    final agentFirst = _track['agent_first']?.toString() ?? '';
    final agentLast = _track['agent_last']?.toString() ?? '';
    final agentName = '$agentFirst $agentLast'.trim();
    final agentPhone = _track['agent_phone']?.toString() ?? '';
    final orderNumber = _track['order_number']?.toString() ?? widget.deliveryId;

    return Scaffold(
      backgroundColor: AVRColors.backgroundLight,
      appBar: AppBar(
        title: Text('Track #$orderNumber', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 17)),
        backgroundColor: Colors.white,
        foregroundColor: AVRColors.textPrimary,
        elevation: 0,
        leading: IconButton(icon: const Icon(Icons.arrow_back), onPressed: () => context.pop()),
        actions: [
          IconButton(icon: const Icon(Icons.refresh, color: AVRColors.forestGreen), onPressed: _loadTracking),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator(color: AVRColors.forestGreen))
          : _error != null
              ? Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(_error!, textAlign: TextAlign.center),
                      const SizedBox(height: 12),
                      ElevatedButton(onPressed: _loadTracking, child: const Text('Retry')),
                    ],
                  ),
                )
              : SingleChildScrollView(
                  child: Column(
                    children: [
                      Container(
                        height: 220,
                        width: double.infinity,
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                            colors: [AVRColors.forestGreenSurface, AVRColors.sageSurface],
                          ),
                        ),
                        child: Stack(
                          alignment: Alignment.center,
                          children: [
                            CustomPaint(size: const Size(double.infinity, 220), painter: _RoutePainter()),
                            Positioned(
                              left: 36,
                              top: 64,
                              child: Column(
                                children: [
                                  Container(
                                    padding: const EdgeInsets.all(8),
                                    decoration: const BoxDecoration(color: AVRColors.forestGreen, shape: BoxShape.circle),
                                    child: const Icon(Icons.storefront, color: Colors.white, size: 20),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(ref.tr('nursery_branch'), style: const TextStyle(fontSize: 10, fontWeight: FontWeight.bold)),
                                ],
                              ),
                            ),
                            Positioned(
                              left: stage >= 4 ? null : (stage >= 2 ? 170 : 90),
                              right: stage >= 4 ? 46 : null,
                              top: stage >= 4 ? 96 : 92,
                              child: Column(
                                children: [
                                  Container(
                                    padding: const EdgeInsets.all(10),
                                    decoration: BoxDecoration(
                                      color: AVRColors.terracotta,
                                      shape: BoxShape.circle,
                                      boxShadow: [
                                        BoxShadow(color: AVRColors.terracotta.withValues(alpha: 0.35), blurRadius: 12, spreadRadius: 3),
                                      ],
                                    ),
                                    child: const Icon(Icons.local_shipping, color: Colors.white, size: 22),
                                  ),
                                  const SizedBox(height: 4),
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                    decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(4)),
                                    child: Text(
                                      deliveryStatus.toUpperCase().replaceAll('_', ' '),
                                      style: const TextStyle(fontSize: 10, fontWeight: FontWeight.bold),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            Positioned(
                              right: 36,
                              bottom: 48,
                              child: Column(
                                children: [
                                  Container(
                                    padding: const EdgeInsets.all(8),
                                    decoration: const BoxDecoration(color: AVRColors.success, shape: BoxShape.circle),
                                    child: const Icon(Icons.home, color: Colors.white, size: 20),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(ref.tr('customer_home'), style: const TextStyle(fontSize: 10, fontWeight: FontWeight.bold)),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Container(
                              padding: const EdgeInsets.all(16),
                              decoration: BoxDecoration(
                                color: Colors.white,
                                borderRadius: BorderRadius.circular(16),
                                border: Border.all(color: Colors.grey.shade200),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'Order Status: ${orderStatus.toUpperCase()}',
                                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: AVRColors.forestGreen),
                                  ),
                                  if (_liveLat != null && _liveLng != null) ...[
                                    const SizedBox(height: 4),
                                    Text(
                                      'Latest GPS: ${_liveLat!.toStringAsFixed(5)}, ${_liveLng!.toStringAsFixed(5)}',
                                      style: TextStyle(fontSize: 12, color: Colors.grey.shade700),
                                    ),
                                  ],
                                  const Divider(height: 20),
                                  Row(
                                    children: [
                                      const CircleAvatar(
                                        backgroundColor: AVRColors.forestGreenSurface,
                                        child: Icon(Icons.person, color: AVRColors.forestGreen),
                                      ),
                                      const SizedBox(width: 12),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment: CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              agentName.isEmpty ? 'Rider assignment pending' : agentName,
                                              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                                            ),
                                            Text(
                                              agentPhone.isEmpty ? 'AVR Green Dispatch Team' : agentPhone,
                                              style: TextStyle(color: Colors.grey.shade600, fontSize: 12),
                                            ),
                                          ],
                                        ),
                                      ),
                                      if (agentPhone.isNotEmpty)
                                        IconButton(
                                          style: IconButton.styleFrom(backgroundColor: AVRColors.forestGreenSurface),
                                          icon: const Icon(Icons.phone, color: AVRColors.forestGreen),
                                          onPressed: () => launchUrl(Uri.parse('tel:${agentPhone.replaceAll(' ', '')}')),
                                        ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 18),
                            const Text('Delivery Milestones', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
                            const SizedBox(height: 10),
                            Container(
                              padding: const EdgeInsets.all(16),
                              decoration: BoxDecoration(
                                color: Colors.white,
                                borderRadius: BorderRadius.circular(16),
                                border: Border.all(color: Colors.grey.shade200),
                              ),
                              child: Column(
                                children: [
                                  _buildMilestone('Order Confirmed', stage >= 1),
                                  _buildMilestone('Packed & Quality Checked', stage >= 1),
                                  _buildMilestone('Dispatched from Nursery', stage >= 2),
                                  _buildMilestone('Out for Delivery', stage >= 3),
                                  _buildMilestone('Delivered to Customer', stage >= 4, isLast: true),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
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
              decoration: BoxDecoration(color: done ? AVRColors.success : Colors.grey.shade300, shape: BoxShape.circle),
              child: Icon(done ? Icons.check : Icons.circle, size: 11, color: Colors.white),
            ),
            if (!isLast) Container(width: 2, height: 28, color: done ? AVRColors.success : Colors.grey.shade300),
          ],
        ),
        const SizedBox(width: 12),
        Padding(
          padding: const EdgeInsets.only(top: 1),
          child: Text(
            title,
            style: TextStyle(
              fontWeight: done ? FontWeight.bold : FontWeight.normal,
              color: done ? AVRColors.textPrimary : Colors.grey.shade600,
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
      ..color = AVRColors.forestGreen.withValues(alpha: 0.35)
      ..strokeWidth = 3
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;

    final path = Path()
      ..moveTo(60, 86)
      ..quadraticBezierTo(size.width * 0.48, 175, size.width - 60, size.height - 72);

    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
