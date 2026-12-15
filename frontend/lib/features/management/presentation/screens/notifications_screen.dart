import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/data/avr_repositories.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/enterprise_components.dart';
import '../../../auth/data/providers/auth_provider.dart';

class NotificationsScreen extends ConsumerStatefulWidget {
  const NotificationsScreen({super.key});

  @override
  ConsumerState<NotificationsScreen> createState() =>
      _NotificationsScreenState();
}

class _NotificationsScreenState extends ConsumerState<NotificationsScreen> {
  String _selectedFilter = 'all';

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
    final lower = type.toLowerCase();
    if (lower.contains('stock')) return Icons.warning_amber_rounded;
    if (lower.contains('order')) return Icons.receipt_long_outlined;
    if (lower.contains('payment') || lower.contains('invoice')) {
      return Icons.payments_outlined;
    }
    return Icons.notifications_active_outlined;
  }

  String _categoryLabel(String type) {
    final lower = type.toLowerCase();
    if (lower.contains('stock')) return 'Low Stock';
    if (lower.contains('order')) return 'Order';
    if (lower.contains('payment') || lower.contains('invoice')) return 'Payment';
    return 'System';
  }

  bool _matchesFilter(Map<String, dynamic> item) {
    final isRead = item['is_read'] == true;
    final type = (item['event_type'] ?? item['type'] ?? 'system')
        .toString()
        .toLowerCase();
    switch (_selectedFilter) {
      case 'unread':
        return !isRead;
      case 'stock':
        return type.contains('stock');
      case 'order':
        return type.contains('order');
      case 'payment':
        return type.contains('payment') || type.contains('invoice');
      case 'system':
        return !type.contains('stock') &&
            !type.contains('order') &&
            !type.contains('payment') &&
            !type.contains('invoice');
      default:
        return true;
    }
  }

  @override
  Widget build(BuildContext context) {
    final asyncNotifs = ref.watch(notificationsProvider);
    final auth = ref.watch(authStateProvider);
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    final bodyContent = asyncNotifs.when(
      loading: () => const LoadingStateWidget(
        message: 'Loading notifications & operational alerts...',
      ),
      error: (e, _) => ErrorStateWidget(
        message: 'Error loading notifications: $e',
        onRetry: () => ref.invalidate(notificationsProvider),
      ),
      data: (items) {
        final unreadCount = items.where((n) => n['is_read'] != true).length;
        final filtered = items.where(_matchesFilter).toList();

        return RefreshIndicator(
          color: AVRColors.primaryGreen,
          onRefresh: () async => ref.invalidate(notificationsProvider),
          child: SingleChildScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            child: EnterprisePageContainer(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SectionHeader(
                    title: 'Notifications & Alerts',
                    subtitle:
                        'Real-time low stock warnings, order milestones, and payment activity',
                    trailing: Wrap(
                      spacing: 8,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        StatusBadge(
                          label: '$unreadCount Unread',
                          color: unreadCount > 0
                              ? AVRColors.warning
                              : AVRColors.primaryGreen,
                        ),
                        IconButton(
                          tooltip: 'Refresh notifications',
                          onPressed: () =>
                              ref.invalidate(notificationsProvider),
                          icon: const Icon(Icons.refresh),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                  FilterBar(
                    options: [
                      FilterOption(label: 'All (${items.length})', value: 'all'),
                      FilterOption(label: 'Unread ($unreadCount)', value: 'unread'),
                      const FilterOption(label: 'Low Stock', value: 'stock'),
                      const FilterOption(label: 'Orders', value: 'order'),
                      const FilterOption(label: 'Payments', value: 'payment'),
                      const FilterOption(label: 'System', value: 'system'),
                    ],
                    selected: _selectedFilter,
                    onSelected: (v) => setState(() => _selectedFilter = v),
                  ),
                  const SizedBox(height: 16),
                  if (filtered.isEmpty)
                    const Card(
                      child: EmptyStateWidget(
                        icon: Icons.notifications_none_outlined,
                        title: 'No matching notifications',
                        subtitle:
                            'Alerts for low inventory, new orders, and payment confirmations appear here.',
                      ),
                    )
                  else
                    ...filtered.map((n) {
                      final isRead = n['is_read'] == true;
                      final type =
                          (n['event_type'] ?? n['type'] ?? 'system').toString();
                      final isLowStock = type.toLowerCase().contains('stock');
                      final catLabel = _categoryLabel(type);
                      final badgeColor = isLowStock
                          ? AVRColors.warning
                          : type.toLowerCase().contains('payment')
                              ? AVRColors.success
                              : AVRColors.primaryGreen;

                      return Container(
                        margin: const EdgeInsets.only(bottom: 10),
                        decoration: BoxDecoration(
                          color: isRead
                              ? (isDark
                                  ? AVRColors.cardDark
                                  : AVRColors.whiteSurface)
                              : (isDark
                                  ? AVRColors.primaryGreen.withValues(alpha: 0.14)
                                  : AVRColors.enterpriseGreenSurface),
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: isRead
                                ? (isDark
                                    ? AVRColors.borderDark
                                    : AVRColors.enterpriseBorder)
                                : AVRColors.primaryGreen.withValues(alpha: 0.35),
                          ),
                        ),
                        child: ListTile(
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 8,
                          ),
                          leading: Container(
                            width: 42,
                            height: 42,
                            decoration: BoxDecoration(
                              color: badgeColor.withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Icon(_iconForType(type), color: badgeColor),
                          ),
                          title: Row(
                            children: [
                              Expanded(
                                child: Text(
                                  n['title']?.toString() ?? 'Notification',
                                  style: TextStyle(
                                    fontWeight: isRead
                                        ? FontWeight.w500
                                        : FontWeight.w700,
                                    fontSize: 14,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              StatusBadge(label: catLabel, color: badgeColor),
                            ],
                          ),
                          subtitle: Padding(
                            padding: const EdgeInsets.only(top: 6),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  (n['body'] ?? '').toString(),
                                  style: theme.textTheme.bodyMedium?.copyWith(
                                    fontSize: 13,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  (n['created_at'] ?? '')
                                      .toString()
                                      .replaceFirst('T', ' ')
                                      .split('.')
                                      .first,
                                  style: theme.textTheme.bodySmall?.copyWith(
                                    color: AVRColors.enterpriseTextSecondary,
                                    fontSize: 11,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          trailing: isRead
                              ? const Icon(
                                  Icons.done_all,
                                  size: 18,
                                  color: AVRColors.enterpriseTextSecondary,
                                )
                              : TextButton(
                                  onPressed: () =>
                                      _markRead(n['id'].toString()),
                                  child: const Text('Mark Read'),
                                ),
                        ),
                      );
                    }),
                ],
              ),
            ),
          ),
        );
      },
    );

    if (auth.isCustomer) {
      return Scaffold(
        backgroundColor: theme.scaffoldBackgroundColor,
        appBar: AppBar(
          title: const Text('Notifications & Alerts'),
          actions: [
            IconButton(
              icon: const Icon(Icons.refresh),
              onPressed: () => ref.invalidate(notificationsProvider),
            ),
          ],
        ),
        body: bodyContent,
      );
    }

    return Container(
      color: theme.scaffoldBackgroundColor,
      child: bodyContent,
    );
  }
}
