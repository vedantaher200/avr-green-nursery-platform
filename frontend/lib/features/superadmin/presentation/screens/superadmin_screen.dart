import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/data/avr_repositories.dart';
import '../../../../core/localization/app_strings.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/language_selector_dialog.dart';
import '../../../auth/data/providers/auth_provider.dart';

class SuperAdminScreen extends ConsumerStatefulWidget {
  const SuperAdminScreen({super.key});

  @override
  ConsumerState<SuperAdminScreen> createState() => _SuperAdminScreenState();
}

class _SuperAdminScreenState extends ConsumerState<SuperAdminScreen> {
  bool _isLoading = true;
  String? _error;
  List<Map<String, dynamic>> _tenants = [];
  List<Map<String, dynamic>> _plans = [];
  List<Map<String, dynamic>> _auditLogs = [];

  @override
  void initState() {
    super.initState();
    Future.microtask(_loadPlatformData);
  }

  Future<void> _loadPlatformData() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });
    try {
      final repo = ref.read(managementRepositoryProvider);
      final results = await Future.wait([
        repo.adminTenants(),
        repo.adminPlans(),
        repo.adminAuditLogs(),
      ]);
      if (!mounted) return;
      setState(() {
        _tenants = results[0];
        _plans = results[1];
        _auditLogs = results[2];
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString().replaceFirst('Exception: ', '');
        _isLoading = false;
      });
    }
  }

  Future<void> _toggleTenantStatus(Map<String, dynamic> tenant) async {
    final current = tenant['status']?.toString() ?? 'active';
    final nextStatus = current == 'active' ? 'suspended' : 'active';
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('${nextStatus == 'active' ? 'Activate' : 'Suspend'} Tenant?'),
        content: Text('Set ${tenant['name']} status to $nextStatus?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          ElevatedButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Confirm')),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      await ref.read(managementRepositoryProvider).updateTenantStatus(tenant['id'].toString(), nextStatus);
      await _loadPlatformData();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to update status: $e'), backgroundColor: AVRColors.danger),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    ref.watch(appLanguageProvider);
    final activeTenants = _tenants.where((t) => t['status'] == 'active').toList();
    final totalArr = activeTenants.fold<double>(
      0.0,
      (sum, t) => sum + (double.tryParse((t['price_monthly'] ?? 0).toString()) ?? 0.0),
    );

    return DefaultTabController(
      length: 3,
      child: Scaffold(
        backgroundColor: AVRColors.backgroundLight,
        appBar: AppBar(
          title: Text(ref.tr('superadmin_title'), style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 18)),
          actions: [
            IconButton(
              icon: const Icon(Icons.refresh),
              tooltip: 'Refresh',
              onPressed: _loadPlatformData,
            ),
            const LanguageSelectorButton(color: Colors.white),
            IconButton(
              icon: const Icon(Icons.logout),
              tooltip: 'Sign out',
              onPressed: () => ref.read(authStateProvider.notifier).logout(),
            ),
          ],
          backgroundColor: AVRColors.forestGreenDark,
          foregroundColor: Colors.white,
          elevation: 0,
          bottom: const TabBar(
            indicatorColor: Colors.white,
            labelColor: Colors.white,
            unselectedLabelColor: Colors.white70,
            tabs: [
              Tab(text: 'Tenants'),
              Tab(text: 'Plans'),
              Tab(text: 'Audit Logs'),
            ],
          ),
        ),
        body: _isLoading
            ? const Center(child: CircularProgressIndicator(color: AVRColors.forestGreen))
            : _error != null
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(Icons.error_outline, size: 42, color: AVRColors.danger),
                          const SizedBox(height: 8),
                          Text(_error!, textAlign: TextAlign.center),
                          const SizedBox(height: 12),
                          ElevatedButton(onPressed: _loadPlatformData, child: const Text('Retry')),
                        ],
                      ),
                    ),
                  )
                : TabBarView(
                    children: [
                      RefreshIndicator(
                        onRefresh: _loadPlatformData,
                        child: ListView(
                          padding: const EdgeInsets.all(16),
                          children: [
                            Container(
                              padding: const EdgeInsets.all(18),
                              decoration: BoxDecoration(
                                gradient: const LinearGradient(
                                  colors: [AVRColors.forestGreenDark, AVRColors.forestGreen],
                                  begin: Alignment.topLeft,
                                  end: Alignment.bottomRight,
                                ),
                                borderRadius: BorderRadius.circular(16),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(ref.tr('saas_platform_control'), style: const TextStyle(color: Colors.white70, fontSize: 12)),
                                  const SizedBox(height: 6),
                                  Text(
                                    'Multi-Tenant Platform: ${_tenants.length} Registered Nurseries',
                                    style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 16),
                                  ),
                                  const SizedBox(height: 14),
                                  Row(
                                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                    children: [
                                      _buildHeaderStat('Active Nurseries', '${activeTenants.length} / ${_tenants.length}'),
                                      _buildHeaderStat('Monthly MRR', '₹${totalArr.toStringAsFixed(0)}/mo'),
                                      _buildHeaderStat('Audit Events', '${_auditLogs.length}'),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 20),
                            if (_tenants.isEmpty)
                              const Text('No nursery tenants found.')
                            else
                              ..._tenants.map(_buildTenantCard),
                          ],
                        ),
                      ),
                      RefreshIndicator(
                        onRefresh: _loadPlatformData,
                        child: ListView.builder(
                          padding: const EdgeInsets.all(16),
                          itemCount: _plans.length,
                          itemBuilder: (ctx, i) {
                            final p = _plans[i];
                            return Padding(
                              padding: const EdgeInsets.only(bottom: 10),
                              child: _buildPlanCard(
                                p['name']?.toString() ?? 'Plan',
                                '₹${double.tryParse((p['price_monthly'] ?? 0).toString())?.toStringAsFixed(0) ?? '0'} / mo',
                                '${p['max_branches'] ?? 1} Branches • Up to ${p['max_users'] ?? 3} Staff',
                              ),
                            );
                          },
                        ),
                      ),
                      RefreshIndicator(
                        onRefresh: _loadPlatformData,
                        child: _auditLogs.isEmpty
                            ? const Center(child: Text('No platform audit events recorded yet.'))
                            : ListView.builder(
                                padding: const EdgeInsets.all(16),
                                itemCount: _auditLogs.length,
                                itemBuilder: (ctx, i) {
                                  final log = _auditLogs[i];
                                  return Card(
                                    margin: const EdgeInsets.only(bottom: 8),
                                    child: ListTile(
                                      leading: const Icon(Icons.security_outlined, color: AVRColors.forestGreen),
                                      title: Text(log['action']?.toString() ?? 'EVENT', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                                      subtitle: Text(
                                        '${log['entity_type'] ?? ''} • ${log['email'] ?? 'system'} • ${(log['created_at'] ?? '').toString().split('.').first}',
                                        style: const TextStyle(fontSize: 11.5),
                                      ),
                                    ),
                                  );
                                },
                              ),
                      ),
                    ],
                  ),
      ),
    );
  }

  Widget _buildHeaderStat(String title, String val) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title, style: const TextStyle(color: Colors.white60, fontSize: 11)),
        const SizedBox(height: 2),
        Text(val, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 13)),
      ],
    );
  }

  Widget _buildTenantCard(Map<String, dynamic> t) {
    final isActive = t['status'] == 'active';
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.grey.shade200),
        boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.03), blurRadius: 8)],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              CircleAvatar(
                backgroundColor: isActive ? AVRColors.forestGreenSurface : Colors.red.shade50,
                child: Icon(Icons.business, color: isActive ? AVRColors.forestGreen : AVRColors.danger),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(t['name']?.toString() ?? '', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
                    Text(
                      '${t['plan_name'] ?? 'Custom'} • ${t['user_count'] ?? 0} users • ${t['branch_count'] ?? 0} branches',
                      style: TextStyle(fontSize: 11.5, color: Colors.grey.shade600),
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: isActive ? AVRColors.forestGreenSurface : Colors.red.shade50,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  isActive ? 'ACTIVE' : 'SUSPENDED',
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.bold,
                    color: isActive ? AVRColors.forestGreen : AVRColors.danger,
                  ),
                ),
              ),
            ],
          ),
          const Divider(height: 20),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text('Slug: ${t['slug'] ?? ''}', style: TextStyle(fontSize: 11.5, color: Colors.grey.shade600)),
              TextButton.icon(
                icon: Icon(isActive ? Icons.pause_circle_outline : Icons.play_circle_outline, size: 16),
                label: Text(isActive ? 'Suspend' : 'Activate'),
                onPressed: () => _toggleTenantStatus(t),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildPlanCard(String name, String price, String features) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(color: AVRColors.forestGreenSurface, borderRadius: BorderRadius.circular(10)),
            child: const Icon(Icons.layers_outlined, color: AVRColors.forestGreen),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(name, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
                Text(features, style: TextStyle(fontSize: 11.5, color: Colors.grey.shade600)),
              ],
            ),
          ),
          Text(price, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13.5, color: AVRColors.forestGreen)),
        ],
      ),
    );
  }
}
