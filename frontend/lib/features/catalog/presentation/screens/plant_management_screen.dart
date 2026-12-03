import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/data/avr_repositories.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../auth/data/providers/auth_provider.dart';

class PlantManagementScreen extends ConsumerStatefulWidget {
  const PlantManagementScreen({super.key});

  @override
  ConsumerState<PlantManagementScreen> createState() => _PlantManagementScreenState();
}

class _PlantManagementScreenState extends ConsumerState<PlantManagementScreen> {
  final _searchCtrl = TextEditingController();
  bool _isLoading = true;
  String? _error;
  String _statusFilter = 'all';
  String _categoryFilter = 'all';
  List<Map<String, dynamic>> _products = [];
  List<Map<String, dynamic>> _categories = [];
  List<Map<String, dynamic>> _locations = [];

  @override
  void initState() {
    super.initState();
    Future.microtask(_loadData);
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadData() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });
    try {
      final catalog = ref.read(catalogRepositoryProvider);
      final mgmt = ref.read(managementRepositoryProvider);
      final results = await Future.wait([
        catalog.products(search: _searchCtrl.text.trim().isEmpty ? null : _searchCtrl.text.trim(), includeInactive: true, limit: 100),
        catalog.categories(),
        mgmt.locations(),
      ]);
      if (!mounted) return;
      setState(() {
        _products = results[0];
        _categories = results[1];
        _locations = results[2];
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

  Future<void> _showCreateCategoryDialog() async {
    final nameCtrl = TextEditingController();
    final formKey = GlobalKey<FormState>();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Add Plant Category'),
        content: Form(
          key: formKey,
          child: TextFormField(
            controller: nameCtrl,
            decoration: const InputDecoration(labelText: 'Category Name *'),
            validator: (v) => (v?.trim().length ?? 0) < 2 ? 'Enter category name' : null,
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          ElevatedButton(
            onPressed: () {
              if (formKey.currentState!.validate()) Navigator.pop(ctx, true);
            },
            child: const Text('Create'),
          ),
        ],
      ),
    );
    if (ok == true) {
      try {
        await ref.read(catalogRepositoryProvider).createCategory({'name': nameCtrl.text.trim()});
        ref.invalidate(categoriesProvider);
        await _loadData();
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Failed: $e'), backgroundColor: AVRColors.danger),
          );
        }
      }
    }
    nameCtrl.dispose();
  }

  Future<void> _showPlantDialog({Map<String, dynamic>? existing}) async {
    final isEdit = existing != null;
    final formKey = GlobalKey<FormState>();
    final nameCtrl = TextEditingController(text: existing?['common_name']?.toString() ?? '');
    final sciCtrl = TextEditingController(text: existing?['scientific_name']?.toString() ?? '');
    final skuCtrl = TextEditingController(text: existing?['sku']?.toString() ?? 'PLT-${DateTime.now().millisecondsSinceEpoch % 100000}');
    final priceCtrl = TextEditingController(text: existing?['price']?.toString() ?? '');
    final costCtrl = TextEditingController(text: existing?['cost_price']?.toString() ?? '');
    final descCtrl = TextEditingController(text: existing?['description']?.toString() ?? '');
    final stockCtrl = TextEditingController(text: '0');
    final imageCtrl = TextEditingController(
      text: (existing?['images'] is List && (existing?['images'] as List).isNotEmpty)
          ? (existing?['images'] as List).first.toString()
          : '',
    );

    String? selectedCategoryId = existing?['category_id']?.toString();
    String? selectedLocationId = _locations.isNotEmpty ? _locations.first['id']?.toString() : null;
    String selectedStatus = (existing?['status'] ?? 'active').toString();

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: Text(isEdit ? 'Edit Plant Variety' : 'Add New Plant Variety'),
          content: SizedBox(
            width: 420,
            child: Form(
              key: formKey,
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    TextFormField(
                      controller: nameCtrl,
                      decoration: const InputDecoration(labelText: 'Common Name *'),
                      validator: (v) => (v?.trim().length ?? 0) < 2 ? 'Required' : null,
                    ),
                    const SizedBox(height: 8),
                    TextFormField(
                      controller: sciCtrl,
                      decoration: const InputDecoration(labelText: 'Scientific Name'),
                    ),
                    const SizedBox(height: 8),
                    TextFormField(
                      controller: skuCtrl,
                      decoration: const InputDecoration(labelText: 'SKU *'),
                      validator: (v) => (v?.trim().length ?? 0) < 2 ? 'Required' : null,
                    ),
                    const SizedBox(height: 8),
                    if (_categories.isNotEmpty)
                      DropdownButtonFormField<String>(
                        value: _categories.any((c) => c['id'].toString() == selectedCategoryId) ? selectedCategoryId : null,
                        isExpanded: true,
                        decoration: const InputDecoration(labelText: 'Category'),
                        items: _categories
                            .map((c) => DropdownMenuItem(value: c['id'].toString(), child: Text(c['name'].toString())))
                            .toList(),
                        onChanged: (v) => setDialogState(() => selectedCategoryId = v),
                      ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(
                          child: TextFormField(
                            controller: priceCtrl,
                            keyboardType: TextInputType.number,
                            decoration: const InputDecoration(labelText: 'Price (₹) *'),
                            validator: (v) => (double.tryParse(v ?? '') ?? 0) <= 0 ? 'Invalid' : null,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: TextFormField(
                            controller: costCtrl,
                            keyboardType: TextInputType.number,
                            decoration: const InputDecoration(labelText: 'Cost Price (₹) *'),
                            validator: (v) => (double.tryParse(v ?? '') ?? -1) < 0 ? 'Invalid' : null,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    DropdownButtonFormField<String>(
                      value: ['active', 'out_of_stock', 'discontinued'].contains(selectedStatus) ? selectedStatus : 'active',
                      decoration: const InputDecoration(labelText: 'Availability Status'),
                      items: const [
                        DropdownMenuItem(value: 'active', child: Text('Active / Available')),
                        DropdownMenuItem(value: 'out_of_stock', child: Text('Out of Stock')),
                        DropdownMenuItem(value: 'discontinued', child: Text('Discontinued')),
                      ],
                      onChanged: (v) => setDialogState(() => selectedStatus = v ?? 'active'),
                    ),
                    if (!isEdit) ...[
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Expanded(
                            child: TextFormField(
                              controller: stockCtrl,
                              keyboardType: TextInputType.number,
                              decoration: const InputDecoration(labelText: 'Initial Stock Qty'),
                            ),
                          ),
                          const SizedBox(width: 10),
                          if (_locations.isNotEmpty)
                            Expanded(
                              child: DropdownButtonFormField<String>(
                                value: selectedLocationId,
                                isExpanded: true,
                                decoration: const InputDecoration(labelText: 'Branch'),
                                items: _locations
                                    .map((l) => DropdownMenuItem(value: l['id'].toString(), child: Text(l['name'].toString(), overflow: TextOverflow.ellipsis)))
                                    .toList(),
                                onChanged: (v) => setDialogState(() => selectedLocationId = v),
                              ),
                            ),
                        ],
                      ),
                    ],
                    const SizedBox(height: 8),
                    TextFormField(
                      controller: imageCtrl,
                      decoration: const InputDecoration(labelText: 'Image URL (optional)'),
                    ),
                    const SizedBox(height: 8),
                    TextFormField(
                      controller: descCtrl,
                      maxLines: 2,
                      decoration: const InputDecoration(labelText: 'Description'),
                    ),
                  ],
                ),
              ),
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
            ElevatedButton(
              onPressed: () {
                if (formKey.currentState!.validate()) Navigator.pop(ctx, true);
              },
              child: Text(isEdit ? 'Save Changes' : 'Create Plant'),
            ),
          ],
        ),
      ),
    );

    if (ok == true) {
      try {
        final payload = <String, dynamic>{
          'sku': skuCtrl.text.trim(),
          'commonName': nameCtrl.text.trim(),
          'scientificName': sciCtrl.text.trim().isEmpty ? null : sciCtrl.text.trim(),
          'categoryId': selectedCategoryId,
          'price': double.parse(priceCtrl.text.trim()),
          'costPrice': double.parse(costCtrl.text.trim()),
          'description': descCtrl.text.trim(),
          'status': selectedStatus,
          if (imageCtrl.text.trim().isNotEmpty) 'images': [imageCtrl.text.trim()],
          if (!isEdit) 'initialStock': int.tryParse(stockCtrl.text.trim()) ?? 0,
          if (!isEdit && selectedLocationId != null) 'locationId': selectedLocationId,
        };
        final repo = ref.read(catalogRepositoryProvider);
        if (isEdit) {
          await repo.updateProduct(existing['id'].toString(), payload);
        } else {
          await repo.createProduct(payload);
        }
        ref.invalidate(productsProvider);
        ref.invalidate(inventoryProvider);
        await _loadData();
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(isEdit ? 'Plant updated' : 'Plant added'), backgroundColor: AVRColors.forestGreen),
          );
        }
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Save failed: $e'), backgroundColor: AVRColors.danger),
          );
        }
      }
    }
    nameCtrl.dispose();
    sciCtrl.dispose();
    skuCtrl.dispose();
    priceCtrl.dispose();
    costCtrl.dispose();
    descCtrl.dispose();
    stockCtrl.dispose();
    imageCtrl.dispose();
  }

  Future<void> _confirmDeletePlant(Map<String, dynamic> plant) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete Plant Variety?'),
        content: Text('Remove "${plant['common_name']}" from active nursery catalog?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: AVRColors.danger, foregroundColor: Colors.white),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (ok == true) {
      try {
        await ref.read(catalogRepositoryProvider).deleteProduct(plant['id'].toString());
        ref.invalidate(productsProvider);
        await _loadData();
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Delete failed: $e'), backgroundColor: AVRColors.danger),
          );
        }
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final auth = ref.watch(authStateProvider);
    final canManage = auth.isOwner || auth.isManager || auth.isStaff;

    final filtered = _products.where((p) {
      if (_statusFilter != 'all' && p['status']?.toString() != _statusFilter) return false;
      if (_categoryFilter != 'all' && p['category_id']?.toString() != _categoryFilter) return false;
      return true;
    }).toList();

    return Scaffold(
      backgroundColor: AVRColors.backgroundLight,
      appBar: AppBar(
        title: const Text('Plant Catalog Management', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18)),
        backgroundColor: Colors.white,
        elevation: 0,
        actions: [
          if (canManage)
            IconButton(
              icon: const Icon(Icons.category_outlined, color: AVRColors.forestGreen),
              tooltip: 'Add Category',
              onPressed: _showCreateCategoryDialog,
            ),
          IconButton(
            icon: const Icon(Icons.refresh, color: AVRColors.forestGreen),
            onPressed: _loadData,
          ),
        ],
      ),
      floatingActionButton: canManage
          ? FloatingActionButton.extended(
              backgroundColor: AVRColors.forestGreen,
              foregroundColor: Colors.white,
              onPressed: () => _showPlantDialog(),
              icon: const Icon(Icons.add),
              label: const Text('Add Plant'),
            )
          : null,
      body: Column(
        children: [
          Container(
            color: Colors.white,
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
            child: Column(
              children: [
                TextField(
                  controller: _searchCtrl,
                  onSubmitted: (_) => _loadData(),
                  decoration: InputDecoration(
                    hintText: 'Search common or scientific name...',
                    prefixIcon: const Icon(Icons.search),
                    suffixIcon: IconButton(icon: const Icon(Icons.arrow_forward), onPressed: _loadData),
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                    contentPadding: const EdgeInsets.symmetric(horizontal: 12),
                  ),
                ),
                const SizedBox(height: 8),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      for (final st in const ['all', 'active', 'out_of_stock', 'discontinued']) ...[
                        ChoiceChip(
                          label: Text(st.toUpperCase().replaceAll('_', ' '), style: const TextStyle(fontSize: 11)),
                          selected: _statusFilter == st,
                          selectedColor: AVRColors.forestGreenSurface,
                          onSelected: (_) => setState(() => _statusFilter = st),
                        ),
                        const SizedBox(width: 6),
                      ],
                      if (_categories.isNotEmpty) ...[
                        const SizedBox(width: 8),
                        DropdownButton<String>(
                          value: _categoryFilter,
                          underline: const SizedBox(),
                          items: [
                            const DropdownMenuItem(value: 'all', child: Text('All Categories', style: TextStyle(fontSize: 12))),
                            ..._categories.map(
                              (c) => DropdownMenuItem(
                                value: c['id'].toString(),
                                child: Text(c['name'].toString(), style: const TextStyle(fontSize: 12)),
                              ),
                            ),
                          ],
                          onChanged: (v) => setState(() => _categoryFilter = v ?? 'all'),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: _isLoading
                ? const Center(child: CircularProgressIndicator(color: AVRColors.forestGreen))
                : _error != null
                    ? Center(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(_error!),
                            const SizedBox(height: 8),
                            ElevatedButton(onPressed: _loadData, child: const Text('Retry')),
                          ],
                        ),
                      )
                    : filtered.isEmpty
                        ? const Center(child: Text('No matching plant varieties found.'))
                        : RefreshIndicator(
                            onRefresh: _loadData,
                            child: ListView.builder(
                              padding: const EdgeInsets.fromLTRB(16, 12, 16, 80),
                              itemCount: filtered.length,
                              itemBuilder: (ctx, i) {
                                final p = filtered[i];
                                final stock = int.tryParse((p['available_stock'] ?? p['total_stock'] ?? 0).toString()) ?? 0;
                                final status = (p['status'] ?? 'active').toString();
                                return Card(
                                  margin: const EdgeInsets.only(bottom: 10),
                                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                                  child: ListTile(
                                    contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                                    leading: CircleAvatar(
                                      backgroundColor: AVRColors.forestGreenSurface,
                                      child: const Icon(Icons.eco, color: AVRColors.forestGreen),
                                    ),
                                    title: Text(p['common_name']?.toString() ?? '', style: const TextStyle(fontWeight: FontWeight.bold)),
                                    subtitle: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        if ((p['scientific_name'] ?? '').toString().isNotEmpty)
                                          Text(
                                            p['scientific_name'].toString(),
                                            style: const TextStyle(fontStyle: FontStyle.italic, fontSize: 12),
                                          ),
                                        Text(
                                          'SKU: ${p['sku']} • ${p['category_name'] ?? 'Uncategorized'} • Stock: $stock',
                                          style: const TextStyle(fontSize: 12),
                                        ),
                                        Text(
                                          'Price: ₹${p['price']} • Cost: ₹${p['cost_price'] ?? 0} • ${status.toUpperCase()}',
                                          style: const TextStyle(fontSize: 12, color: AVRColors.forestGreen, fontWeight: FontWeight.w600),
                                        ),
                                      ],
                                    ),
                                    trailing: canManage
                                        ? PopupMenuButton<String>(
                                            onSelected: (v) {
                                              if (v == 'edit') _showPlantDialog(existing: p);
                                              if (v == 'delete') _confirmDeletePlant(p);
                                            },
                                            itemBuilder: (ctx) => const [
                                              PopupMenuItem(value: 'edit', child: Text('Edit')),
                                              PopupMenuItem(value: 'delete', child: Text('Delete')),
                                            ],
                                          )
                                        : null,
                                  ),
                                );
                              },
                            ),
                          ),
          ),
        ],
      ),
    );
  }
}
