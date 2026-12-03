import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/data/avr_repositories.dart';
import '../../../../core/theme/app_theme.dart';

class NotificationsScreen extends ConsumerStatefulWidget {
  const NotificationsScreen({super.key});

  @override
  ConsumerState<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends ConsumerState<NotificationsScreen> {
  Future<void> _markRead(String id) async {
    try {
      await ref.read(managementRepositoryProvider).markNotificationRead(id);
      ref.invalidate(notificationsProvider);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed: $e'), backgroundColor: AVRColors.danger),
        );
      }
    }
  }

  IconData _iconForType(String type) {
    switch (type.toLowerCase()) {
      case 'low_stock':
      case 'low_stock_alert':
        return Icons.warning_amber_rounded;
      case 'order':
        return Icons.receipt_long;
      case 'payment':
        return Icons.payments_outlined;
      default:
        return Icons.notifications_active_outlined;
    }
  }

  @override
  Widget build(BuildContext context) {
    final asyncNotifs = ref.watch(notificationsProvider);

    return Scaffold(
      backgroundColor: AVRColors.backgroundLight,
      appBar: AppBar(
        title: const Text('Notifications & Alerts', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18)),
        backgroundColor: Colors.white,
        elevation: 0,
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh, color: AVRColors.forestGreen),
            onPressed: () => ref.invalidate(notificationsProvider),
          ),
        ],
      ),
      body: asyncNotifs.when(
        loading: () => const Center(child: CircularProgressIndicator(color: AVRColors.forestGreen)),
        error: (e, _) => Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text('Error loading notifications: $e'),
              const SizedBox(height: 8),
              ElevatedButton(onPressed: () => ref.invalidate(notificationsProvider), child: const Text('Retry')),
            ],
          ),
        ),
        data: (items) {
          if (items.isEmpty) {
            return const Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.notifications_none, size: 54, color: Colors.grey),
                  SizedBox(height: 8),
                  Text('No notifications yet', style: TextStyle(fontWeight: FontWeight.w600)),
                ],
              ),
            );
          }

          return RefreshIndicator(
            onRefresh: () async => ref.invalidate(notificationsProvider),
            child: ListView.builder(
              padding: const EdgeInsets.all(16),
              itemCount: items.length,
              itemBuilder: (ctx, i) {
                final n = items[i];
                final isRead = n['is_read'] == true;
                final type = (n['event_type'] ?? n['type'] ?? 'system').toString();
                final isLowStock = type == 'low_stock' || type == 'low_stock_alert';
                return Card(
                  color: isRead ? Colors.white : const Color(0xFFF3FAF3),
                  margin: const EdgeInsets.only(bottom: 10),
                  child: ListTile(
                    leading: CircleAvatar(
                      backgroundColor: isLowStock ? Colors.orange.shade50 : AVRColors.forestGreenSurface,
                      child: Icon(
                        _iconForType(type),
                        color: isLowStock ? AVRColors.warning : AVRColors.forestGreen,
                      ),
                    ),
                    title: Text(
                      n['title']?.toString() ?? 'Alert',
                      style: TextStyle(fontWeight: isRead ? FontWeight.w500 : FontWeight.bold),
                    ),
                    subtitle: Text(
                      '${n['body'] ?? ''}\n${(n['created_at'] ?? '').toString().split('.').first}',
                      style: const TextStyle(fontSize: 12),
                    ),
                    isThreeLine: true,
                    trailing: isRead
                        ? const Icon(Icons.done_all, size: 18, color: Colors.grey)
                        : TextButton(
                            onPressed: () => _markRead(n['id'].toString()),
                            child: const Text('Mark Read'),
                          ),
                  ),
                );
              },
            ),
          );
        },
      ),
    );
  }
}
