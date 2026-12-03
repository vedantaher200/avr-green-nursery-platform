import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/data/avr_repositories.dart';
import '../../../../core/theme/app_theme.dart';

class SuppliersScreen extends ConsumerStatefulWidget {
  const SuppliersScreen({super.key});

  @override
  ConsumerState<SuppliersScreen> createState() => _SuppliersScreenState();
}

class _SuppliersScreenState extends ConsumerState<SuppliersScreen> {
  bool _isLoading = true;
  String? _error;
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
        content: Form(
          key: formKey,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextFormField(
                  controller: nameCtrl,
                  decoration: const InputDecoration(labelText: 'Supplier Business Name *'),
                  validator: (v) => (v?.trim().length ?? 0) < 2 ? 'Required' : null,
                ),
                const SizedBox(height: 8),
                TextFormField(controller: contactCtrl, decoration: const InputDecoration(labelText: 'Contact Person')),
                const SizedBox(height: 8),
                TextFormField(controller: phoneCtrl, keyboardType: TextInputType.phone, decoration: const InputDecoration(labelText: 'Phone')),
                const SizedBox(height: 8),
                TextFormField(controller: emailCtrl, keyboardType: TextInputType.emailAddress, decoration: const InputDecoration(labelText: 'Email')),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          ElevatedButton(
            onPressed: () {
              if (formKey.currentState!.validate()) Navigator.pop(ctx, true);
            },
            child: const Text('Save Supplier'),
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
            SnackBar(content: Text('Failed: $e'), backgroundColor: AVRColors.danger),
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
          content: Form(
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
                  const SizedBox(height: 8),
                  DropdownButtonFormField<String>(
                    value: locationId,
                    isExpanded: true,
                    decoration: const InputDecoration(labelText: 'Receiving Location'),
                    items: _locations.map((l) => DropdownMenuItem(value: l['id'].toString(), child: Text(l['name'].toString()))).toList(),
                    onChanged: (v) => setDialogState(() => locationId = v ?? locationId),
                  ),
                  const SizedBox(height: 8),
                  DropdownButtonFormField<String>(
                    value: productId,
                    isExpanded: true,
                    decoration: const InputDecoration(labelText: 'Plant / Input'),
                    items: _products
                        .map((p) => DropdownMenuItem(value: p['id'].toString(), child: Text(p['common_name'].toString(), overflow: TextOverflow.ellipsis)))
                        .toList(),
                    onChanged: (v) => setDialogState(() => productId = v ?? productId),
                  ),
                  const SizedBox(height: 8),
                  TextFormField(
                    controller: qtyCtrl,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(labelText: 'Quantity *'),
                    validator: (v) => (int.tryParse(v ?? '') ?? 0) <= 0 ? 'Positive integer' : null,
                  ),
                  const SizedBox(height: 8),
                  TextFormField(
                    controller: costCtrl,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(labelText: 'Unit Cost (₹) *'),
                    validator: (v) => (double.tryParse(v ?? '') ?? 0) <= 0 ? 'Positive amount' : null,
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
            ElevatedButton(
              onPressed: () {
                if (formKey.currentState!.validate()) Navigator.pop(ctx, true);
              },
              child: const Text('Create PO'),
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
            SnackBar(content: Text('Failed: $e'), backgroundColor: AVRColors.danger),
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
          content: Form(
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
                  const SizedBox(height: 8),
                  DropdownButtonFormField<String>(
                    value: sourceId,
                    isExpanded: true,
                    decoration: const InputDecoration(labelText: 'From Location'),
                    items: _locations.map((l) => DropdownMenuItem(value: l['id'].toString(), child: Text(l['name'].toString()))).toList(),
                    onChanged: (v) => setDialogState(() => sourceId = v ?? sourceId),
                  ),
                  const SizedBox(height: 8),
                  DropdownButtonFormField<String>(
                    value: destId,
                    isExpanded: true,
                    decoration: const InputDecoration(labelText: 'To Location'),
                    items: _locations.map((l) => DropdownMenuItem(value: l['id'].toString(), child: Text(l['name'].toString()))).toList(),
                    onChanged: (v) => setDialogState(() => destId = v ?? destId),
                  ),
                  const SizedBox(height: 8),
                  TextFormField(
                    controller: qtyCtrl,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(labelText: 'Quantity *'),
                    validator: (v) => (int.tryParse(v ?? '') ?? 0) <= 0 ? 'Positive quantity required' : null,
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
            ElevatedButton(
              onPressed: () {
                if (sourceId == destId) {
                  ScaffoldMessenger.of(ctx).showSnackBar(const SnackBar(content: Text('Source and destination must differ')));
                  return;
                }
                if (formKey.currentState!.validate()) Navigator.pop(ctx, true);
              },
              child: const Text('Request Transfer'),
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
            SnackBar(content: Text('Transfer failed: $e'), backgroundColor: AVRColors.danger),
          );
        }
      }
    }
    qtyCtrl.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 4,
      child: Scaffold(
        backgroundColor: AVRColors.backgroundLight,
        appBar: AppBar(
          title: const Text('Suppliers, Purchases & Transfers', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 17)),
          backgroundColor: Colors.white,
          elevation: 0,
          actions: [
            IconButton(icon: const Icon(Icons.refresh, color: AVRColors.forestGreen), onPressed: _loadAll),
          ],
          bottom: TabBar(
            isScrollable: true,
            labelColor: AVRColors.forestGreen,
            indicatorColor: AVRColors.forestGreen,
            tabs: [
              Tab(text: 'Suppliers (${_suppliers.length})'),
              Tab(text: 'Purchases (${_purchases.length})'),
              Tab(text: 'Transfers (${_transfers.length})'),
              Tab(text: 'Low Stock (${_lowStock.length})'),
            ],
          ),
        ),
        body: _isLoading
            ? const Center(child: CircularProgressIndicator(color: AVRColors.forestGreen))
            : _error != null
                ? Center(child: Text(_error!))
                : TabBarView(
                    children: [
                      // 1. Suppliers
                      Scaffold(
                        backgroundColor: Colors.transparent,
                        floatingActionButton: FloatingActionButton.extended(
                          backgroundColor: AVRColors.forestGreen,
                          foregroundColor: Colors.white,
                          onPressed: _showAddSupplierDialog,
                          icon: const Icon(Icons.add),
                          label: const Text('Add Supplier'),
                        ),
                        body: _suppliers.isEmpty
                            ? const Center(child: Text('No suppliers added yet.'))
                            : ListView.builder(
                                padding: const EdgeInsets.fromLTRB(16, 12, 16, 80),
                                itemCount: _suppliers.length,
                                itemBuilder: (ctx, i) {
                                  final s = _suppliers[i];
                                  return Card(
                                    margin: const EdgeInsets.only(bottom: 10),
                                    child: ListTile(
                                      leading: const CircleAvatar(
                                        backgroundColor: AVRColors.forestGreenSurface,
                                        child: Icon(Icons.store_outlined, color: AVRColors.forestGreen),
                                      ),
                                      title: Text(s['name']?.toString() ?? '', style: const TextStyle(fontWeight: FontWeight.bold)),
                                      subtitle: Text('${s['contact_name'] ?? '-'} • ${s['phone'] ?? '-'}\n${s['email'] ?? ''}'),
                                      isThreeLine: true,
                                      trailing: Chip(label: Text('★ ${s['rating'] ?? 5}')),
                                    ),
                                  );
                                },
                              ),
                      ),

                      // 2. Purchase Orders
                      Scaffold(
                        backgroundColor: Colors.transparent,
                        floatingActionButton: FloatingActionButton.extended(
                          backgroundColor: AVRColors.forestGreen,
                          foregroundColor: Colors.white,
                          onPressed: _showCreatePurchaseOrderDialog,
                          icon: const Icon(Icons.add_shopping_cart),
                          label: const Text('New PO'),
                        ),
                        body: _purchases.isEmpty
                            ? const Center(child: Text('No purchase orders yet.'))
                            : ListView.builder(
                                padding: const EdgeInsets.fromLTRB(16, 12, 16, 80),
                                itemCount: _purchases.length,
                                itemBuilder: (ctx, i) {
                                  final po = _purchases[i];
                                  final received = po['status'] == 'goods_received';
                                  return Card(
                                    margin: const EdgeInsets.only(bottom: 10),
                                    child: ListTile(
                                      title: Text('${po['supplier_name'] ?? 'Supplier'} (${po['po_number'] ?? 'PO'})',
                                          style: const TextStyle(fontWeight: FontWeight.bold)),
                                      subtitle: Text(
                                          'Branch: ${po['location_name'] ?? ''}\nTotal: ₹${po['total_amount'] ?? 0} • ${po['status']?.toString().toUpperCase()}'),
                                      isThreeLine: true,
                                      trailing: received
                                          ? const Icon(Icons.check_circle, color: AVRColors.success)
                                          : ElevatedButton(
                                              style: ElevatedButton.styleFrom(backgroundColor: AVRColors.forestGreen, foregroundColor: Colors.white),
                                              onPressed: () async {
                                                await ref.read(managementRepositoryProvider).receivePurchase(po['id'].toString());
                                                ref.invalidate(inventoryProvider);
                                                await _loadAll();
                                              },
                                              child: const Text('Receive Goods'),
                                            ),
                                    ),
                                  );
                                },
                              ),
                      ),

                      // 3. Inter-Location Stock Transfers
                      Scaffold(
                        backgroundColor: Colors.transparent,
                        floatingActionButton: FloatingActionButton.extended(
                          backgroundColor: AVRColors.forestGreen,
                          foregroundColor: Colors.white,
                          onPressed: _showCreateTransferDialog,
                          icon: const Icon(Icons.swap_horiz),
                          label: const Text('New Transfer'),
                        ),
                        body: _transfers.isEmpty
                            ? const Center(child: Text('No stock transfers requested yet.'))
                            : ListView.builder(
                                padding: const EdgeInsets.fromLTRB(16, 12, 16, 80),
                                itemCount: _transfers.length,
                                itemBuilder: (ctx, i) {
                                  final t = _transfers[i];
                                  final st = (t['status'] ?? 'requested').toString();
                                  return Card(
                                    margin: const EdgeInsets.only(bottom: 10),
                                    child: Padding(
                                      padding: const EdgeInsets.all(12),
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Text('${t['common_name'] ?? ''} (${t['quantity']} units)',
                                              style: const TextStyle(fontWeight: FontWeight.bold)),
                                          Text('${t['source_location_name']} → ${t['destination_location_name']}',
                                              style: const TextStyle(fontSize: 12)),
                                          const SizedBox(height: 6),
                                          Row(
                                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                            children: [
                                              Chip(label: Text(st.toUpperCase(), style: const TextStyle(fontSize: 10))),
                                              if (st != 'received' && st != 'cancelled')
                                                Row(
                                                  children: [
                                                    if (st == 'requested')
                                                      TextButton(
                                                        onPressed: () async {
                                                          await ref.read(inventoryRepositoryProvider).updateTransferStatus(t['id'].toString(), 'approved');
                                                          await _loadAll();
                                                        },
                                                        child: const Text('Approve'),
                                                      ),
                                                    if (st == 'approved' || st == 'requested')
                                                      TextButton(
                                                        onPressed: () async {
                                                          await ref.read(inventoryRepositoryProvider).updateTransferStatus(t['id'].toString(), 'dispatched');
                                                          await _loadAll();
                                                        },
                                                        child: const Text('Dispatch'),
                                                      ),
                                                    ElevatedButton(
                                                      style: ElevatedButton.styleFrom(backgroundColor: AVRColors.forestGreen, foregroundColor: Colors.white),
                                                      onPressed: () async {
                                                        await ref.read(inventoryRepositoryProvider).updateTransferStatus(t['id'].toString(), 'received');
                                                        ref.invalidate(inventoryProvider);
                                                        await _loadAll();
                                                      },
                                                      child: const Text('Receive'),
                                                    ),
                                                  ],
                                                ),
                                            ],
                                          ),
                                        ],
                                      ),
                                    ),
                                  );
                                },
                              ),
                      ),

                      // 4. Low Stock Alerts
                      _lowStock.isEmpty
                          ? const Center(child: Text('All stock levels are healthy.'))
                          : ListView.builder(
                              padding: const EdgeInsets.all(16),
                              itemCount: _lowStock.length,
                              itemBuilder: (ctx, i) {
                                final item = _lowStock[i];
                                return Card(
                                  color: Colors.orange.shade50,
                                  margin: const EdgeInsets.only(bottom: 10),
                                  child: ListTile(
                                    leading: const Icon(Icons.warning_amber_rounded, color: AVRColors.warning),
                                    title: Text(item['common_name']?.toString() ?? '', style: const TextStyle(fontWeight: FontWeight.bold)),
                                    subtitle: Text('${item['location_name'] ?? ''} • Available: ${item['quantity_available']} (Min: ${item['low_stock_threshold']})'),
                                  ),
                                );
                              },
                            ),
                    ],
                  ),
      ),
    );
  }
}
