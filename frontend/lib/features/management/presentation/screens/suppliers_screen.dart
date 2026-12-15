import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/data/avr_repositories.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/enterprise_components.dart';

class SuppliersScreen extends ConsumerStatefulWidget {
  const SuppliersScreen({super.key});

  @override
  ConsumerState<SuppliersScreen> createState() => _SuppliersScreenState();
}

class _SuppliersScreenState extends ConsumerState<SuppliersScreen> {
  bool _isLoading = true;
  String? _error;
  final _searchCtrl = TextEditingController();
  String _query = '';
  List<Map<String, dynamic>> _suppliers = [];
  List<Map<String, dynamic>> _purchases = [];
  List<Map<String, dynamic>> _transfers = [];
  List<Map<String, dynamic>> _products = [];
  List<Map<String, dynamic>> _locations = [];
  List<Map<String, dynamic>> _lowStock = [];

  @override
  void initState() {
    super.initState();
    Future.microtask(_loadAll);
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadAll() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });
    try {
      final mgmt = ref.read(managementRepositoryProvider);
      final inv = ref.read(inventoryRepositoryProvider);
      final cat = ref.read(catalogRepositoryProvider);
      final results = await Future.wait([
        mgmt.suppliers(),
        mgmt.purchases(),
        inv.transfers(),
        cat.products(limit: 100),
        mgmt.locations(),
        inv.lowStock(),
      ]);
      if (!mounted) return;
      setState(() {
        _suppliers = results[0];
        _purchases = results[1];
        _transfers = results[2];
        _products = results[3];
        _locations = results[4];
        _lowStock = results[5];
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

  void _showSupplierDetail(Map<String, dynamic> supplier) {
    final supplierPOs = _purchases
        .where((po) => po['supplier_id']?.toString() == supplier['id']?.toString())
        .toList();
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(supplier['name']?.toString() ?? 'Supplier Details', style: AVRTextStyles.titleMedium),
        content: SizedBox(
          width: 480,
          height: 320,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Contact: ${supplier['contact_name'] ?? 'Not specified'}', style: AVRTextStyles.bodyMedium),
              Text('Phone: ${supplier['phone'] ?? 'Not specified'}', style: AVRTextStyles.bodySmall),
              Text('Email: ${supplier['email'] ?? 'Not specified'}', style: AVRTextStyles.bodySmall),
              const SizedBox(height: 8),
              Chip(label: Text('Supplier Rating: ★ ${supplier['rating'] ?? 5.0}')),
              const Divider(height: 20),
              Text('Purchase History (${supplierPOs.length})', style: AVRTextStyles.titleSmall),
              const SizedBox(height: 8),
              Expanded(
                child: supplierPOs.isEmpty
                    ? const EmptyStateWidget(
                        icon: Icons.shopping_cart_outlined,
                        title: 'No Purchase Orders',
                        subtitle: 'Purchase orders linked to this supplier will appear here.',
                      )
                    : ListView.separated(
                        itemCount: supplierPOs.length,
                        separatorBuilder: (_, __) => const Divider(height: 1),
                        itemBuilder: (_, i) {
                          final po = supplierPOs[i];
                          return ListTile(
                            dense: true,
                            contentPadding: EdgeInsets.zero,
                            title: Text(po['po_number']?.toString() ?? 'PO', style: AVRTextStyles.titleSmall),
                            subtitle: Text('Branch: ${po['location_name'] ?? ''}'),
                            trailing: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                StatusBadge(status: (po['status'] ?? 'ordered').toString()),
                                const SizedBox(width: 8),
                                Text('₹${po['total_amount'] ?? 0}', style: AVRTextStyles.titleSmall),
                              ],
                            ),
                          );
                        },
                      ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Close')),
        ],
      ),
    );
  }

  Future<void> _showAddSupplierDialog() async {
    final formKey = GlobalKey<FormState>();
    final nameCtrl = TextEditingController();
    final contactCtrl = TextEditingController();
    final phoneCtrl = TextEditingController();
    final emailCtrl = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Add Supplier'),
        content: SizedBox(
          width: 420,
          child: Form(
            key: formKey,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  CustomTextField(
                    controller: nameCtrl,
                    label: 'Supplier Business Name *',
                    validator: (v) => (v?.trim().length ?? 0) < 2 ? 'Required' : null,
                  ),
                  const SizedBox(height: 10),
                  CustomTextField(controller: contactCtrl, label: 'Contact Person'),
                  const SizedBox(height: 10),
                  CustomTextField(controller: phoneCtrl, label: 'Phone', keyboardType: TextInputType.phone),
                  const SizedBox(height: 10),
                  CustomTextField(controller: emailCtrl, label: 'Email', keyboardType: TextInputType.emailAddress),
                ],
              ),
            ),
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          PrimaryButton(
            label: 'Save Supplier',
            onPressed: () {
              if (formKey.currentState!.validate()) Navigator.pop(ctx, true);
            },
          ),
        ],
      ),
    );

    if (ok == true) {
      try {
        await ref.read(managementRepositoryProvider).createSupplier({
          'name': nameCtrl.text.trim(),
          if (contactCtrl.text.trim().isNotEmpty) 'contactName': contactCtrl.text.trim(),
          if (phoneCtrl.text.trim().isNotEmpty) 'phone': phoneCtrl.text.trim(),
          if (emailCtrl.text.trim().isNotEmpty) 'email': emailCtrl.text.trim(),
        });
        await _loadAll();
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Failed: $e'), backgroundColor: AVRColors.error),
          );
        }
      }
    }
    nameCtrl.dispose();
    contactCtrl.dispose();
    phoneCtrl.dispose();
    emailCtrl.dispose();
  }

  Future<void> _showCreatePurchaseOrderDialog() async {
    if (_suppliers.isEmpty || _locations.isEmpty || _products.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Need at least one supplier, branch location, and plant product.')),
      );
      return;
    }
    String supplierId = _suppliers.first['id'].toString();
    String locationId = _locations.first['id'].toString();
    String productId = _products.first['id'].toString();
    final qtyCtrl = TextEditingController(text: '25');
    final costCtrl = TextEditingController(text: _products.first['cost_price']?.toString() ?? '100');
    final formKey = GlobalKey<FormState>();

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: const Text('New Purchase Order'),
          content: SizedBox(
            width: 420,
            child: Form(
              key: formKey,
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    DropdownButtonFormField<String>(
                      value: supplierId,
                      isExpanded: true,
                      decoration: const InputDecoration(labelText: 'Supplier'),
                      items: _suppliers.map((s) => DropdownMenuItem(value: s['id'].toString(), child: Text(s['name'].toString()))).toList(),
                      onChanged: (v) => setDialogState(() => supplierId = v ?? supplierId),
                    ),
                    const SizedBox(height: 10),
                    DropdownButtonFormField<String>(
                      value: locationId,
                      isExpanded: true,
                      decoration: const InputDecoration(labelText: 'Receiving Location'),
                      items: _locations.map((l) => DropdownMenuItem(value: l['id'].toString(), child: Text(l['name'].toString()))).toList(),
                      onChanged: (v) => setDialogState(() => locationId = v ?? locationId),
                    ),
                    const SizedBox(height: 10),
                    DropdownButtonFormField<String>(
                      value: productId,
                      isExpanded: true,
                      decoration: const InputDecoration(labelText: 'Plant / Input'),
                      items: _products
                          .map((p) => DropdownMenuItem(value: p['id'].toString(), child: Text(p['common_name'].toString(), overflow: TextOverflow.ellipsis)))
                          .toList(),
                      onChanged: (v) => setDialogState(() => productId = v ?? productId),
                    ),
                    const SizedBox(height: 10),
                    CustomTextField(
                      controller: qtyCtrl,
                      label: 'Quantity *',
                      keyboardType: TextInputType.number,
                      validator: (v) => (int.tryParse(v ?? '') ?? 0) <= 0 ? 'Positive integer' : null,
                    ),
                    const SizedBox(height: 10),
                    CustomTextField(
                      controller: costCtrl,
                      label: 'Unit Cost (₹) *',
                      keyboardType: TextInputType.number,
                      validator: (v) => (double.tryParse(v ?? '') ?? 0) <= 0 ? 'Positive amount' : null,
                    ),
                  ],
                ),
              ),
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
            PrimaryButton(
              label: 'Create PO',
              onPressed: () {
                if (formKey.currentState!.validate()) Navigator.pop(ctx, true);
              },
            ),
          ],
        ),
      ),
    );

    if (ok == true) {
      try {
        await ref.read(managementRepositoryProvider).createPurchase({
          'supplierId': supplierId,
          'locationId': locationId,
          'items': [
            {
              'productId': productId,
              'quantity': int.parse(qtyCtrl.text.trim()),
              'unitPrice': double.parse(costCtrl.text.trim()),
            },
          ],
        });
        await _loadAll();
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Failed: $e'), backgroundColor: AVRColors.error),
          );
        }
      }
    }
    qtyCtrl.dispose();
    costCtrl.dispose();
  }

  Future<void> _showCreateTransferDialog() async {
    if (_locations.length < 2 || _products.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Need at least 2 branch locations and 1 plant to create a stock transfer.')),
      );
      return;
    }
    String sourceId = _locations.first['id'].toString();
    String destId = _locations[1]['id'].toString();
    String productId = _products.first['id'].toString();
    final qtyCtrl = TextEditingController(text: '10');
    final formKey = GlobalKey<FormState>();

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: const Text('New Stock Transfer'),
          content: SizedBox(
            width: 420,
            child: Form(
              key: formKey,
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    DropdownButtonFormField<String>(
                      value: productId,
                      isExpanded: true,
                      decoration: const InputDecoration(labelText: 'Plant Variety'),
                      items: _products.map((p) => DropdownMenuItem(value: p['id'].toString(), child: Text(p['common_name'].toString()))).toList(),
                      onChanged: (v) => setDialogState(() => productId = v ?? productId),
                    ),
                    const SizedBox(height: 10),
                    DropdownButtonFormField<String>(
                      value: sourceId,
                      isExpanded: true,
                      decoration: const InputDecoration(labelText: 'From Location'),
                      items: _locations.map((l) => DropdownMenuItem(value: l['id'].toString(), child: Text(l['name'].toString()))).toList(),
                      onChanged: (v) => setDialogState(() => sourceId = v ?? sourceId),
                    ),
                    const SizedBox(height: 10),
                    DropdownButtonFormField<String>(
                      value: destId,
                      isExpanded: true,
                      decoration: const InputDecoration(labelText: 'To Location'),
                      items: _locations.map((l) => DropdownMenuItem(value: l['id'].toString(), child: Text(l['name'].toString()))).toList(),
                      onChanged: (v) => setDialogState(() => destId = v ?? destId),
                    ),
                    const SizedBox(height: 10),
                    CustomTextField(
                      controller: qtyCtrl,
                      label: 'Quantity *',
                      keyboardType: TextInputType.number,
                      validator: (v) => (int.tryParse(v ?? '') ?? 0) <= 0 ? 'Positive quantity required' : null,
                    ),
                  ],
                ),
              ),
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
            PrimaryButton(
              label: 'Request Transfer',
              onPressed: () {
                if (sourceId == destId) {
                  ScaffoldMessenger.of(ctx).showSnackBar(const SnackBar(content: Text('Source and destination must differ')));
                  return;
                }
                if (formKey.currentState!.validate()) Navigator.pop(ctx, true);
              },
            ),
          ],
        ),
      ),
    );

    if (ok == true) {
      try {
        await ref.read(inventoryRepositoryProvider).transfer({
          'productId': productId,
          'sourceLocationId': sourceId,
          'destinationLocationId': destId,
          'quantity': int.parse(qtyCtrl.text.trim()),
        });
        await _loadAll();
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Transfer failed: $e'), backgroundColor: AVRColors.error),
          );
        }
      }
    }
    qtyCtrl.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final filteredSuppliers = _suppliers.where((s) {
      if (_query.isEmpty) return true;
      final hay = '${s['name']} ${s['contact_name']} ${s['phone']} ${s['email']}'.toLowerCase();
      return hay.contains(_query);
    }).toList();

    return DefaultTabController(
      length: 4,
      child: Column(
        children: [
          Container(
            color: Theme.of(context).colorScheme.surface,
            padding: const EdgeInsets.fromLTRB(20, 14, 20, 0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SectionHeader(
                  title: 'Suppliers, Procurement & Transfers',
                  subtitle: 'Vendor directory, purchase orders, inter-branch stock transfers & low-stock triggers',
                  trailing: OutlinedButton.icon(
                    onPressed: _loadAll,
                    icon: const Icon(Icons.refresh_rounded, size: 17),
                    label: const Text('Refresh'),
                  ),
                ),
                const SizedBox(height: 8),
                TabBar(
                  isScrollable: true,
                  tabs: [
                    Tab(text: 'Suppliers (${_suppliers.length})'),
                    Tab(text: 'Purchases (${_purchases.length})'),
                    Tab(text: 'Transfers (${_transfers.length})'),
                    Tab(text: 'Low Stock (${_lowStock.length})'),
                  ],
                ),
              ],
            ),
          ),
          Expanded(
            child: _isLoading
                ? const LoadingStateWidget(message: 'Loading procurement & stock data...')
                : _error != null
                    ? ErrorStateWidget(message: _error!, onRetry: _loadAll)
                    : TabBarView(
                        children: [
                          // 1. Suppliers Directory
                          SingleChildScrollView(
                            child: EnterprisePageContainer(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Expanded(
                                        child: SearchField(
                                          controller: _searchCtrl,
                                          hint: 'Search suppliers by name, contact, phone...',
                                          onChanged: (v) => setState(() => _query = v.trim().toLowerCase()),
                                          onClear: () => setState(() => _query = ''),
                                        ),
                                      ),
                                      const SizedBox(width: 10),
                                      PrimaryButton(
                                        label: 'Add Supplier',
                                        icon: Icons.add_rounded,
                                        onPressed: _showAddSupplierDialog,
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 16),
                                  DataTableWidget<Map<String, dynamic>>(
                                    items: filteredSuppliers,
                                    emptyIcon: Icons.store_outlined,
                                    emptyTitle: 'No suppliers added',
                                    emptySubtitle: 'Add seed, graft, or fertilizer suppliers to manage purchase orders.',
                                    onRowTap: _showSupplierDetail,
                                    columns: [
                                      EnterpriseColumn<Map<String, dynamic>>(
                                        label: 'SUPPLIER',
                                        cellBuilder: (s) => Text(s['name']?.toString() ?? '', style: AVRTextStyles.titleSmall),
                                      ),
                                      EnterpriseColumn<Map<String, dynamic>>(
                                        label: 'CONTACT PERSON',
                                        cellBuilder: (s) => Text(s['contact_name']?.toString() ?? '-'),
                                      ),
                                      EnterpriseColumn<Map<String, dynamic>>(
                                        label: 'PHONE / EMAIL',
                                        cellBuilder: (s) => Text('${s['phone'] ?? '-'}\n${s['email'] ?? ''}'),
                                      ),
                                      EnterpriseColumn<Map<String, dynamic>>(
                                        label: 'RATING',
                                        cellBuilder: (s) => Chip(label: Text('★ ${s['rating'] ?? 5}')),
                                      ),
                                    ],
                                    mobileCardBuilder: (_, s) => Card(
                                      child: ListTile(
                                        onTap: () => _showSupplierDetail(s),
                                        leading: const CircleAvatar(
                                          backgroundColor: AVRColors.enterpriseGreenSurface,
                                          child: Icon(Icons.store_outlined, color: AVRColors.primaryGreen),
                                        ),
                                        title: Text(s['name']?.toString() ?? '', style: AVRTextStyles.titleSmall),
                                        subtitle: Text('${s['contact_name'] ?? '-'} • ${s['phone'] ?? '-'}'),
                                        trailing: Chip(label: Text('★ ${s['rating'] ?? 5}')),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),

                          // 2. Purchase Orders
                          SingleChildScrollView(
                            child: EnterprisePageContainer(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  SectionHeader(
                                    title: 'Purchase Orders',
                                    trailing: PrimaryButton(
                                      label: 'New PO',
                                      icon: Icons.add_shopping_cart_rounded,
                                      onPressed: _showCreatePurchaseOrderDialog,
                                    ),
                                  ),
                                  const SizedBox(height: 16),
                                  DataTableWidget<Map<String, dynamic>>(
                                    items: _purchases,
                                    emptyIcon: Icons.shopping_cart_outlined,
                                    emptyTitle: 'No purchase orders yet',
                                    emptySubtitle: 'Create a purchase order to replenish nursery inventory.',
                                    columns: [
                                      EnterpriseColumn<Map<String, dynamic>>(
                                        label: 'PO #',
                                        cellBuilder: (po) => Text(po['po_number']?.toString() ?? 'PO', style: AVRTextStyles.titleSmall),
                                      ),
                                      EnterpriseColumn<Map<String, dynamic>>(
                                        label: 'SUPPLIER',
                                        cellBuilder: (po) => Text(po['supplier_name']?.toString() ?? ''),
                                      ),
                                      EnterpriseColumn<Map<String, dynamic>>(
                                        label: 'LOCATION',
                                        cellBuilder: (po) => Text(po['location_name']?.toString() ?? ''),
                                      ),
                                      EnterpriseColumn<Map<String, dynamic>>(
                                        label: 'AMOUNT',
                                        numeric: true,
                                        cellBuilder: (po) => Text('₹${po['total_amount'] ?? 0}', style: AVRTextStyles.titleSmall),
                                      ),
                                      EnterpriseColumn<Map<String, dynamic>>(
                                        label: 'STATUS',
                                        cellBuilder: (po) => StatusBadge(status: (po['status'] ?? 'ordered').toString()),
                                      ),
                                      EnterpriseColumn<Map<String, dynamic>>(
                                        label: 'ACTION',
                                        cellBuilder: (po) => po['status'] == 'goods_received'
                                            ? const Icon(Icons.check_circle_rounded, color: AVRColors.success)
                                            : PrimaryButton(
                                                label: 'Receive Goods',
                                                onPressed: () async {
                                                  final ok = await ConfirmationDialog.show(
                                                    context,
                                                    title: 'Receive Purchase Order?',
                                                    message: 'Add items from ${po['po_number']} into branch inventory?',
                                                    confirmLabel: 'Confirm Receipt',
                                                  );
                                                  if (!ok) return;
                                                  await ref.read(managementRepositoryProvider).receivePurchase(po['id'].toString());
                                                  ref.invalidate(inventoryProvider);
                                                  await _loadAll();
                                                },
                                              ),
                                      ),
                                    ],
                                    mobileCardBuilder: (_, po) {
                                      final received = po['status'] == 'goods_received';
                                      return Card(
                                        child: ListTile(
                                          title: Text('${po['supplier_name'] ?? 'Supplier'} (${po['po_number'] ?? 'PO'})', style: AVRTextStyles.titleSmall),
                                          subtitle: Text('Branch: ${po['location_name'] ?? ''} • ₹${po['total_amount'] ?? 0}'),
                                          trailing: received
                                              ? const Icon(Icons.check_circle, color: AVRColors.success)
                                              : ElevatedButton(
                                                  onPressed: () async {
                                                    await ref.read(managementRepositoryProvider).receivePurchase(po['id'].toString());
                                                    ref.invalidate(inventoryProvider);
                                                    await _loadAll();
                                                  },
                                                  child: const Text('Receive'),
                                                ),
                                        ),
                                      );
                                    },
                                  ),
                                ],
                              ),
                            ),
                          ),

                          // 3. Transfers
                          SingleChildScrollView(
                            child: EnterprisePageContainer(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  SectionHeader(
                                    title: 'Inter-Location Stock Transfers',
                                    trailing: PrimaryButton(
                                      label: 'New Transfer',
                                      icon: Icons.swap_horiz_rounded,
                                      onPressed: _showCreateTransferDialog,
                                    ),
                                  ),
                                  const SizedBox(height: 16),
                                  if (_transfers.isEmpty)
                                    const EmptyStateWidget(
                                      icon: Icons.swap_horiz_rounded,
                                      title: 'No Stock Transfers',
                                      subtitle: 'Move healthy stock across greenhouse, warehouse, and branch locations.',
                                    )
                                  else
                                    Column(
                                      children: _transfers.map((t) {
                                        final st = (t['status'] ?? 'requested').toString();
                                        return Card(
                                          margin: const EdgeInsets.only(bottom: 10),
                                          child: Padding(
                                            padding: const EdgeInsets.all(14),
                                            child: Row(
                                              children: [
                                                Expanded(
                                                  child: Column(
                                                    crossAxisAlignment: CrossAxisAlignment.start,
                                                    children: [
                                                      Text('${t['common_name'] ?? ''} (${t['quantity']} units)', style: AVRTextStyles.titleSmall),
                                                      Text(
                                                        '${t['source_location_name']} → ${t['destination_location_name']}',
                                                        style: AVRTextStyles.bodySmall.copyWith(color: AVRColors.enterpriseTextSecondary),
                                                      ),
                                                    ],
                                                  ),
                                                ),
                                                Wrap(
                                                  spacing: 8,
                                                  crossAxisAlignment: WrapCrossAlignment.center,
                                                  children: [
                                                    StatusBadge(status: st),
                                                    if (st == 'requested')
                                                      OutlinedButton(
                                                        onPressed: () async {
                                                          await ref.read(inventoryRepositoryProvider).updateTransferStatus(t['id'].toString(), 'approved');
                                                          await _loadAll();
                                                        },
                                                        child: const Text('Approve'),
                                                      ),
                                                    if (st == 'approved' || st == 'requested')
                                                      OutlinedButton(
                                                        onPressed: () async {
                                                          await ref.read(inventoryRepositoryProvider).updateTransferStatus(t['id'].toString(), 'dispatched');
                                                          await _loadAll();
                                                        },
                                                        child: const Text('Dispatch'),
                                                      ),
                                                    if (st != 'received' && st != 'cancelled')
                                                      PrimaryButton(
                                                        label: 'Receive',
                                                        onPressed: () async {
                                                          await ref.read(inventoryRepositoryProvider).updateTransferStatus(t['id'].toString(), 'received');
                                                          ref.invalidate(inventoryProvider);
                                                          await _loadAll();
                                                        },
                                                      ),
                                                  ],
                                                ),
                                              ],
                                            ),
                                          ),
                                        );
                                      }).toList(),
                                    ),
                                ],
                              ),
                            ),
                          ),

                          // 4. Low Stock
                          SingleChildScrollView(
                            child: EnterprisePageContainer(
                              child: DataTableWidget<Map<String, dynamic>>(
                                items: _lowStock,
                                emptyIcon: Icons.check_circle_outline_rounded,
                                emptyTitle: 'All stock levels are healthy',
                                emptySubtitle: 'No inventory items are currently below their reorder threshold.',
                                columns: [
                                  EnterpriseColumn<Map<String, dynamic>>(
                                    label: 'PLANT VARIETY',
                                    cellBuilder: (item) => Text(item['common_name']?.toString() ?? '', style: AVRTextStyles.titleSmall),
                                  ),
                                  EnterpriseColumn<Map<String, dynamic>>(
                                    label: 'LOCATION',
                                    cellBuilder: (item) => Text(item['location_name']?.toString() ?? ''),
                                  ),
                                  EnterpriseColumn<Map<String, dynamic>>(
                                    label: 'AVAILABLE',
                                    numeric: true,
                                    cellBuilder: (item) => Text('${item['quantity_available'] ?? 0}', style: AVRTextStyles.titleSmall.copyWith(color: AVRColors.error)),
                                  ),
                                  EnterpriseColumn<Map<String, dynamic>>(
                                    label: 'THRESHOLD',
                                    numeric: true,
                                    cellBuilder: (item) => Text('${item['low_stock_threshold'] ?? 0}'),
                                  ),
                                ],
                                mobileCardBuilder: (_, item) => Card(
                                  child: ListTile(
                                    leading: const Icon(Icons.warning_amber_rounded, color: AVRColors.warning),
                                    title: Text(item['common_name']?.toString() ?? '', style: AVRTextStyles.titleSmall),
                                    subtitle: Text('${item['location_name'] ?? ''} • Available: ${item['quantity_available']} (Min: ${item['low_stock_threshold']})'),
                                    trailing: const StatusBadge(status: 'low_stock'),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
          ),
        ],
      ),
    );
  }
}
