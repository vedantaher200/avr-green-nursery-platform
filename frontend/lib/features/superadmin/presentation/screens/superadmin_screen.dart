import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/data/avr_repositories.dart';
import '../../../../core/localization/app_strings.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/enterprise_components.dart';

class SuperAdminScreen extends ConsumerStatefulWidget {
  const SuperAdminScreen({super.key});

  @override
  ConsumerState<SuperAdminScreen> createState() => _SuperAdminScreenState();
}

class _SuperAdminScreenState extends ConsumerState<SuperAdminScreen> {
  final _searchCtrl = TextEditingController();
  String _activeTab = 'tenants';
  String _searchQuery = '';
  bool _isLoading = true;
  String? _error;

  List<Map<String, dynamic>> _tenants = [];
  List<Map<String, dynamic>> _plans = [];
  List<Map<String, dynamic>> _auditLogs = [];
  List<Map<String, dynamic>> _roles = [];

  @override
  void initState() {
    super.initState();
    Future.microtask(_loadPlatformData);
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadPlatformData() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });
    try {
      final repo = ref.read(managementRepositoryProvider);
      final coreResults = await Future.wait([
        repo.adminTenants(),
        repo.adminPlans(),
        repo.adminAuditLogs(),
      ]);
      List<Map<String, dynamic>> roles = [];
      try {
        roles = await repo.roles();
      } catch (_) {
        roles = [];
      }
      if (!mounted) return;
      setState(() {
        _tenants = coreResults[0];
        _plans = coreResults[1];
        _auditLogs = coreResults[2];
        _roles = roles;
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
    final confirmed = await ConfirmationDialog.show(
      context,
      title: '${nextStatus == 'active' ? 'Activate' : 'Suspend'} Tenant?',
      message: 'Set ${tenant['name']} status to ${nextStatus.toUpperCase()}?',
      confirmLabel: nextStatus == 'active' ? 'Activate' : 'Suspend',
      destructive: nextStatus == 'suspended',
    );
    if (!confirmed) return;
    try {
      await ref
          .read(managementRepositoryProvider)
          .updateTenantStatus(tenant['id'].toString(), nextStatus);
      await _loadPlatformData();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Failed to update status: $e'),
            backgroundColor: AVRColors.danger,
          ),
        );
      }
    }
  }

  Widget _buildTenantsSection() {
    final q = _searchQuery.trim().toLowerCase();
    final filtered = _tenants.where((t) {
      if (q.isEmpty) return true;
      return (t['name'] ?? '').toString().toLowerCase().contains(q) ||
          (t['slug'] ?? '').toString().toLowerCase().contains(q) ||
          (t['plan_name'] ?? '').toString().toLowerCase().contains(q);
    }).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SearchField(
          controller: _searchCtrl,
          hint: 'Search nursery tenants by name, slug, or subscription plan...',
          onChanged: (v) => setState(() => _searchQuery = v),
        ),
        const SizedBox(height: 14),
        DataTableWidget<Map<String, dynamic>>(
          items: filtered,
          emptyTitle: 'No tenants matched',
          emptySubtitle: 'Registered multi-tenant nurseries appear here.',
          emptyIcon: Icons.business_outlined,
          columns: [
            EnterpriseColumn(
              label: 'Nursery Tenant',
              cellBuilder: (t) => Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    (t['name'] ?? '').toString(),
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  Text(
                    '/${t['slug'] ?? ''}',
                    style: const TextStyle(
                      fontSize: 11.5,
                      color: AVRColors.enterpriseTextSecondary,
                    ),
                  ),
                ],
              ),
            ),
            EnterpriseColumn(
              label: 'Plan',
              cellBuilder: (t) => Text((t['plan_name'] ?? 'Custom').toString()),
            ),
            EnterpriseColumn(
              label: 'Users',
              numeric: true,
              cellBuilder: (t) => Text('${t['user_count'] ?? 0}'),
            ),
            EnterpriseColumn(
              label: 'Branches',
              numeric: true,
              cellBuilder: (t) => Text('${t['branch_count'] ?? 0}'),
            ),
            EnterpriseColumn(
              label: 'Status',
              cellBuilder: (t) {
                final isActive = t['status'] == 'active';
                return StatusBadge(
                  label: isActive ? 'ACTIVE' : 'SUSPENDED',
                  color: isActive ? AVRColors.primaryGreen : AVRColors.danger,
                );
              },
            ),
            EnterpriseColumn(
              label: 'Control',
              cellBuilder: (t) {
                final isActive = t['status'] == 'active';
                return TextButton.icon(
                  icon: Icon(
                    isActive
                        ? Icons.pause_circle_outline
                        : Icons.play_circle_outline,
                    size: 16,
                    color:
                        isActive ? AVRColors.danger : AVRColors.primaryGreen,
                  ),
                  label: Text(
                    isActive ? 'Suspend' : 'Activate',
                    style: TextStyle(
                      color:
                          isActive ? AVRColors.danger : AVRColors.primaryGreen,
                    ),
                  ),
                  onPressed: () => _toggleTenantStatus(t),
                );
              },
            ),
          ],
          mobileCardBuilder: (ctx, t) {
            final isActive = t['status'] == 'active';
            return Card(
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            (t['name'] ?? '').toString(),
                            style: const TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 15,
                            ),
                          ),
                        ),
                        StatusBadge(
                          label: isActive ? 'ACTIVE' : 'SUSPENDED',
                          color: isActive
                              ? AVRColors.primaryGreen
                              : AVRColors.danger,
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      '${t['plan_name'] ?? 'Custom'} • ${t['user_count'] ?? 0} users • ${t['branch_count'] ?? 0} branches',
                      style: const TextStyle(
                        fontSize: 12,
                        color: AVRColors.enterpriseTextSecondary,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'Slug: ${t['slug'] ?? ''}',
                          style: const TextStyle(
                            fontSize: 11.5,
                            color: AVRColors.enterpriseTextSecondary,
                          ),
                        ),
                        TextButton.icon(
                          icon: Icon(
                            isActive
                                ? Icons.pause_circle_outline
                                : Icons.play_circle_outline,
                            size: 16,
                          ),
                          label: Text(isActive ? 'Suspend' : 'Activate'),
                          onPressed: () => _toggleTenantStatus(t),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            );
          },
        ),
      ],
    );
  }

  Widget _buildPlansSection() {
    if (_plans.isEmpty) {
      return const EmptyStateWidget(
        icon: Icons.layers_outlined,
        title: 'No subscription plans configured',
        subtitle: 'SaaS subscription tiers will display here once provisioned.',
      );
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        final cols = constraints.maxWidth >= 900
            ? 3
            : constraints.maxWidth >= 600
                ? 2
                : 1;
        return GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: _plans.length,
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: cols,
            mainAxisSpacing: 12,
            crossAxisSpacing: 12,
            childAspectRatio: cols == 1 ? 2.5 : 1.7,
          ),
          itemBuilder: (ctx, i) {
            final p = _plans[i];
            final price = double.tryParse(
                  (p['price_monthly'] ?? 0).toString(),
                )?.toStringAsFixed(0) ??
                '0';
            return Card(
              child: Padding(
                padding: const EdgeInsets.all(18),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        StatusBadge(
                          label: (p['name'] ?? 'Plan').toString().toUpperCase(),
                          color: AVRColors.primaryGreen,
                        ),
                        const Icon(
                          Icons.layers_outlined,
                          color: AVRColors.primaryGreen,
                        ),
                      ],
                    ),
                    Text(
                      '₹$price / mo',
                      style: Theme.of(context).textTheme.headlineSmall,
                    ),
                    Text(
                      'Up to ${p['max_branches'] ?? 1} Branches • ${p['max_users'] ?? 3} Staff Members',
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                            color: AVRColors.enterpriseTextSecondary,
                          ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildRolesSection() {
    if (_roles.isEmpty) {
      return const EmptyStateWidget(
        icon: Icons.admin_panel_settings_outlined,
        title: 'Role matrix unavailable',
        subtitle: 'RBAC role definitions are managed at the tenant boundary.',
      );
    }

    return Column(
      children: _roles.map((r) {
        final perms = (r['permissions'] is List)
            ? List<dynamic>.from(r['permissions'] as List)
            : <dynamic>[];
        return Card(
          margin: const EdgeInsets.only(bottom: 12),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      (r['name'] ?? r['role_name'] ?? 'Role').toString(),
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 15,
                      ),
                    ),
                    StatusBadge(
                      label: '${perms.length} Permissions',
                      color: AVRColors.primaryGreen,
                    ),
                  ],
                ),
                if ((r['description'] ?? '').toString().isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text(
                    r['description'].toString(),
                    style: const TextStyle(
                      fontSize: 12,
                      color: AVRColors.enterpriseTextSecondary,
                    ),
                  ),
                ],
                if (perms.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: perms
                        .take(12)
                        .map(
                          (p) => StatusBadge(
                            label: p is Map
                                ? (p['code'] ?? p['name'] ?? '').toString()
                                : p.toString(),
                            color: AVRColors.info,
                          ),
                        )
                        .toList(),
                  ),
                ],
              ],
            ),
          ),
        );
      }).toList(),
    );
  }

  Widget _buildAuditLogsSection() {
    final q = _searchQuery.trim().toLowerCase();
    final filtered = _auditLogs.where((l) {
      if (q.isEmpty) return true;
      return (l['action'] ?? '').toString().toLowerCase().contains(q) ||
          (l['entity_type'] ?? '').toString().toLowerCase().contains(q) ||
          (l['email'] ?? '').toString().toLowerCase().contains(q);
    }).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SearchField(
          controller: _searchCtrl,
          hint: 'Filter audit events by action, entity type, or actor email...',
          onChanged: (v) => setState(() => _searchQuery = v),
        ),
        const SizedBox(height: 14),
        DataTableWidget<Map<String, dynamic>>(
          items: filtered,
          emptyTitle: 'No audit events found',
          emptySubtitle: 'Platform-wide governance events appear here.',
          emptyIcon: Icons.security_outlined,
          columns: [
            EnterpriseColumn(
              label: 'Action',
              cellBuilder: (l) => StatusBadge(
                label: (l['action'] ?? 'EVENT').toString(),
                color: AVRColors.primaryGreen,
              ),
            ),
            EnterpriseColumn(
              label: 'Entity',
              cellBuilder: (l) => Text((l['entity_type'] ?? '—').toString()),
            ),
            EnterpriseColumn(
              label: 'Actor Email',
              cellBuilder: (l) =>
                  Text((l['email'] ?? 'system').toString()),
            ),
            EnterpriseColumn(
              label: 'Timestamp',
              cellBuilder: (l) => Text(
                (l['created_at'] ?? '')
                    .toString()
                    .replaceFirst('T', ' ')
                    .split('.')
                    .first,
              ),
            ),
          ],
          mobileCardBuilder: (ctx, log) => Card(
            child: ListTile(
              leading: const Icon(
                Icons.security_outlined,
                color: AVRColors.primaryGreen,
              ),
              title: Text(
                log['action']?.toString() ?? 'EVENT',
                style: const TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 13,
                ),
              ),
              subtitle: Text(
                '${log['entity_type'] ?? ''} • ${log['email'] ?? 'system'} • ${(log['created_at'] ?? '').toString().replaceFirst('T', ' ').split('.').first}',
                style: const TextStyle(fontSize: 11.5),
              ),
            ),
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    ref.watch(appLanguageProvider);
    final activeTenants =
        _tenants.where((t) => t['status'] == 'active').toList();
    final totalArr = activeTenants.fold<double>(
      0.0,
      (sum, t) =>
          sum + (double.tryParse((t['price_monthly'] ?? 0).toString()) ?? 0.0),
    );
    final theme = Theme.of(context);

    if (_isLoading) {
      return const LoadingStateWidget(
        message: 'Loading SaaS governance & platform telemetry...',
      );
    }

    if (_error != null) {
      return ErrorStateWidget(message: _error!, onRetry: _loadPlatformData);
    }

    return Container(
      color: theme.scaffoldBackgroundColor,
      child: RefreshIndicator(
        color: AVRColors.primaryGreen,
        onRefresh: _loadPlatformData,
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          child: EnterprisePageContainer(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SectionHeader(
                  title: ref.tr('superadmin_title'),
                  subtitle: ref.tr('saas_platform_control'),
                  trailing: IconButton(
                    tooltip: 'Refresh Platform Data',
                    icon: const Icon(Icons.refresh_rounded),
                    onPressed: _loadPlatformData,
                  ),
                ),
                const SizedBox(height: 16),
                LayoutBuilder(
                  builder: (context, constraints) {
                    final cols = constraints.maxWidth >= 1060
                        ? 4
                        : constraints.maxWidth >= 600
                            ? 2
                            : 1;
                    return GridView.count(
                      crossAxisCount: cols,
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      mainAxisSpacing: 12,
                      crossAxisSpacing: 12,
                      childAspectRatio: cols == 4 ? 1.8 : 2.1,
                      children: [
                        DashboardStatCard(
                          title: 'Registered Nurseries',
                          value: '${_tenants.length}',
                          subtitle: 'Multi-tenant accounts',
                          icon: Icons.business_outlined,
                          accentColor: AVRColors.deepEmerald,
                        ),
                        DashboardStatCard(
                          title: 'Active Nurseries',
                          value: '${activeTenants.length}',
                          subtitle:
                              '${_tenants.length - activeTenants.length} suspended',
                          icon: Icons.verified_outlined,
                          accentColor: AVRColors.primaryGreen,
                        ),
                        DashboardStatCard(
                          title: 'Monthly MRR',
                          value: '₹${totalArr.toStringAsFixed(0)}',
                          subtitle: '${_plans.length} active plans',
                          icon: Icons.payments_outlined,
                          accentColor: AVRColors.success,
                        ),
                        DashboardStatCard(
                          title: 'Audit Events',
                          value: '${_auditLogs.length}',
                          subtitle: 'Platform security logs',
                          icon: Icons.security_outlined,
                          accentColor: AVRColors.info,
                        ),
                      ],
                    );
                  },
                ),
                const SizedBox(height: 20),
                FilterBar<String>(
                  options: [
                    FilterOption(
                      value: 'tenants',
                      label: 'Tenants (${_tenants.length})',
                      icon: Icons.business_outlined,
                    ),
                    FilterOption(
                      value: 'plans',
                      label: 'Plans (${_plans.length})',
                      icon: Icons.layers_outlined,
                    ),
                    FilterOption(
                      value: 'roles',
                      label: 'Roles (${_roles.length})',
                      icon: Icons.admin_panel_settings_outlined,
                    ),
                    FilterOption(
                      value: 'audit',
                      label: 'System Activity (${_auditLogs.length})',
                      icon: Icons.security_outlined,
                    ),
                  ],
                  selected: _activeTab,
                  onSelected: (v) {
                    _searchCtrl.clear();
                    setState(() {
                      _activeTab = v;
                      _searchQuery = '';
                    });
                  },
                ),
                const SizedBox(height: 16),
                if (_activeTab == 'tenants') _buildTenantsSection(),
                if (_activeTab == 'plans') _buildPlansSection(),
                if (_activeTab == 'roles') _buildRolesSection(),
                if (_activeTab == 'audit') _buildAuditLogsSection(),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
