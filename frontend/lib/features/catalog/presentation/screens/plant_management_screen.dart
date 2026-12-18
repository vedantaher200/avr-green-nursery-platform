import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/data/avr_repositories.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/product_image_resolver.dart';
import '../../../../core/widgets/app_product_image.dart';
import '../../../../core/widgets/enterprise_components.dart';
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
  String _sortBy = 'name'; // 'name' | 'price_asc' | 'price_desc' | 'stock_asc'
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
        catalog.products(
          search: _searchCtrl.text.trim().isEmpty ? null : _searchCtrl.text.trim(),
          includeInactive: true,
          limit: 100,
        ),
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
          child: CustomTextField(
            controller: nameCtrl,
            label: 'Category Name *',
            hint: 'e.g. Fruit Grafts',
            prefixIcon: Icons.category_outlined,
            validator: (v) => (v?.trim().length ?? 0) < 2 ? 'Enter category name' : null,
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          PrimaryButton(
            label: 'Create Category',
            onPressed: () {
              if (formKey.currentState!.validate()) Navigator.pop(ctx, true);
            },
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
            SnackBar(content: Text('Failed: $e'), backgroundColor: AVRColors.error),
          );
        }
      }
    }
    nameCtrl.dispose();
  }

  void _showPlantDetailSheet(Map<String, dynamic> p) {
    final stock = int.tryParse((p['available_stock'] ?? p['total_stock'] ?? 0).toString()) ?? 0;
    final status = (p['status'] ?? 'active').toString();
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Row(
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(10),
              child: SizedBox(
                width: 44,
                height: 44,
                child: AppProductImage.thumbnail(
                  imageUrl: ProductImageResolver.resolve(
                    images: (p['images'] is List)
                        ? (p['images'] as List).map((e) => e.toString()).toList()
                        : const [],
                    sku: p['sku']?.toString() ?? '',
                    commonName: p['common_name']?.toString() ?? '',
                    crop: p['crop']?.toString() ?? '',
                    variety: p['variety']?.toString() ?? '',
                    categoryName: p['category_name']?.toString() ?? '',
                  ).imagePath,
                  cropName: (p['crop'] ?? p['common_name'] ?? 'Plant').toString(),
                  size: 44,
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(p['common_name']?.toString() ?? '', style: AVRTextStyles.titleMedium),
                  if ((p['scientific_name'] ?? '').toString().isNotEmpty)
                    Text(
                      p['scientific_name'].toString(),
                      style: AVRTextStyles.bodySmall.copyWith(fontStyle: FontStyle.italic),
                    ),
                ],
              ),
            ),
          ],
        ),
        content: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 440),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  StatusBadge(status: status),
                  Chip(label: Text('SKU: ${p['sku'] ?? '-'}')),
                  Chip(label: Text(p['category_name']?.toString() ?? 'Uncategorized')),
                ],
              ),
              const SizedBox(height: 12),
              Text('Selling Price: ₹${p['price'] ?? 0}', style: AVRTextStyles.titleSmall),
              Text('Cost Price: ₹${p['cost_price'] ?? 0}', style: AVRTextStyles.bodySmall),
              Text('Available Stock: $stock units', style: AVRTextStyles.bodySmall),
              if ((p['description'] ?? '').toString().isNotEmpty) ...[
                const SizedBox(height: 12),
                Text('Description', style: AVRTextStyles.labelLarge),
                const SizedBox(height: 4),
                Text(p['description'].toString(), style: AVRTextStyles.bodySmall),
              ],
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Close')),
        ],
      ),
    );
  }

  Future<void> _showPlantDialog({Map<String, dynamic>? existing}) async {
    final isEdit = existing != null;
    final formKey = GlobalKey<FormState>();
    final nameCtrl = TextEditingController(text: existing?['common_name']?.toString() ?? '');
    final sciCtrl = TextEditingController(text: existing?['scientific_name']?.toString() ?? '');
    final skuCtrl = TextEditingController(
      text: existing?['sku']?.toString() ?? 'PLT-${DateTime.now().millisecondsSinceEpoch % 100000}',
    );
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
            width: 440,
            child: Form(
              key: formKey,
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    CustomTextField(
                      controller: nameCtrl,
                      label: 'Common Name *',
                      validator: (v) => (v?.trim().length ?? 0) < 2 ? 'Required' : null,
                    ),
                    const SizedBox(height: 10),
                    CustomTextField(controller: sciCtrl, label: 'Scientific Name'),
                    const SizedBox(height: 10),
                    CustomTextField(
                      controller: skuCtrl,
                      label: 'SKU *',
                      validator: (v) => (v?.trim().length ?? 0) < 2 ? 'Required' : null,
                    ),
                    const SizedBox(height: 10),
                    if (_categories.isNotEmpty)
                      DropdownButtonFormField<String>(
                        value: _categories.any((c) => c['id'].toString() == selectedCategoryId)
                            ? selectedCategoryId
                            : null,
                        isExpanded: true,
                        decoration: const InputDecoration(labelText: 'Category'),
                        items: _categories
                            .map((c) => DropdownMenuItem(value: c['id'].toString(), child: Text(c['name'].toString())))
                            .toList(),
                        onChanged: (v) => setDialogState(() => selectedCategoryId = v),
                      ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: CustomTextField(
                            controller: priceCtrl,
                            label: 'Selling Price (₹) *',
                            keyboardType: TextInputType.number,
                            validator: (v) => (double.tryParse(v ?? '') ?? 0) <= 0 ? 'Invalid' : null,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: CustomTextField(
                            controller: costCtrl,
                            label: 'Cost Price (₹) *',
                            keyboardType: TextInputType.number,
                            validator: (v) => (double.tryParse(v ?? '') ?? -1) < 0 ? 'Invalid' : null,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    DropdownButtonFormField<String>(
                      value: ['active', 'out_of_stock', 'discontinued'].contains(selectedStatus)
                          ? selectedStatus
                          : 'active',
                      decoration: const InputDecoration(labelText: 'Availability Status'),
                      items: const [
                        DropdownMenuItem(value: 'active', child: Text('Active / Available')),
                        DropdownMenuItem(value: 'out_of_stock', child: Text('Out of Stock')),
                        DropdownMenuItem(value: 'discontinued', child: Text('Discontinued')),
                      ],
                      onChanged: (v) => setDialogState(() => selectedStatus = v ?? 'active'),
                    ),
                    if (!isEdit) ...[
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Expanded(
                            child: CustomTextField(
                              controller: stockCtrl,
                              label: 'Initial Stock Qty',
                              keyboardType: TextInputType.number,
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
                                    .map((l) => DropdownMenuItem(
                                          value: l['id'].toString(),
                                          child: Text(l['name'].toString(), overflow: TextOverflow.ellipsis),
                                        ))
                                    .toList(),
                                onChanged: (v) => setDialogState(() => selectedLocationId = v),
                              ),
                            ),
                        ],
                      ),
                    ],
                    const SizedBox(height: 10),
                    CustomTextField(controller: imageCtrl, label: 'Image URL (optional)'),
                    const SizedBox(height: 10),
                    CustomTextField(controller: descCtrl, label: 'Description', maxLines: 2),
                  ],
                ),
              ),
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
            PrimaryButton(
              label: isEdit ? 'Save Changes' : 'Create Plant',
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
            SnackBar(content: Text(isEdit ? 'Plant updated' : 'Plant added'), backgroundColor: AVRColors.primaryGreen),
          );
        }
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Save failed: $e'), backgroundColor: AVRColors.error),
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
    final confirmed = await ConfirmationDialog.show(
      context,
      title: 'Delete Plant Variety?',
      message: 'Remove "${plant['common_name']}" from the active nursery catalog? Historical orders will remain intact.',
      confirmLabel: 'Delete Plant',
      destructive: true,
    );
    if (!confirmed) return;
    try {
      await ref.read(catalogRepositoryProvider).deleteProduct(plant['id'].toString());
      ref.invalidate(productsProvider);
      await _loadData();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Delete failed: $e'), backgroundColor: AVRColors.error),
        );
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

    filtered.sort((a, b) {
      switch (_sortBy) {
        case 'price_asc':
          return (double.tryParse((a['price'] ?? 0).toString()) ?? 0)
              .compareTo(double.tryParse((b['price'] ?? 0).toString()) ?? 0);
        case 'price_desc':
          return (double.tryParse((b['price'] ?? 0).toString()) ?? 0)
              .compareTo(double.tryParse((a['price'] ?? 0).toString()) ?? 0);
        case 'stock_asc':
          return (int.tryParse((a['available_stock'] ?? a['total_stock'] ?? 0).toString()) ?? 0)
              .compareTo(int.tryParse((b['available_stock'] ?? b['total_stock'] ?? 0).toString()) ?? 0);
        case 'name':
        default:
          return (a['common_name'] ?? '').toString().compareTo((b['common_name'] ?? '').toString());
      }
    });

    return RefreshIndicator(
      color: AVRColors.primaryGreen,
      onRefresh: _loadData,
      child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        child: EnterprisePageContainer(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SectionHeader(
                title: 'Plant & Catalog Management',
                subtitle: '${filtered.length} varieties shown • Scientific metadata, pricing & stock',
                trailing: Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    if (canManage)
                      OutlinedButton.icon(
                        onPressed: _showCreateCategoryDialog,
                        icon: const Icon(Icons.category_outlined, size: 17),
                        label: const Text('Add Category'),
                      ),
                    if (canManage)
                      PrimaryButton(
                        label: 'Add Plant',
                        icon: Icons.add_rounded,
                        onPressed: () => _showPlantDialog(),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 16),

              // Search & Filter Card
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: SearchField(
                              controller: _searchCtrl,
                              hint: 'Search plant by common name, scientific name, or SKU...',
                              onSubmitted: (_) => _loadData(),
                              onClear: _loadData,
                            ),
                          ),
                          const SizedBox(width: 10),
                          OutlinedButton(
                            onPressed: _loadData,
                            child: const Text('Search'),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      FilterBar<String>(
                        selected: _statusFilter,
                        options: const [
                          FilterOption(value: 'all', label: 'All Status'),
                          FilterOption(value: 'active', label: 'Active'),
                          FilterOption(value: 'out_of_stock', label: 'Out of Stock'),
                          FilterOption(value: 'discontinued', label: 'Discontinued'),
                        ],
                        onSelected: (v) => setState(() => _statusFilter = v),
                        trailing: Wrap(
                          spacing: 8,
                          children: [
                            if (_categories.isNotEmpty)
                              DropdownButton<String>(
                                value: _categoryFilter,
                                underline: const SizedBox(),
                                items: [
                                  const DropdownMenuItem(value: 'all', child: Text('All Categories', style: TextStyle(fontSize: 12.5))),
                                  ..._categories.map(
                                    (c) => DropdownMenuItem(
                                      value: c['id'].toString(),
                                      child: Text(c['name'].toString(), style: const TextStyle(fontSize: 12.5)),
                                    ),
                                  ),
                                ],
                                onChanged: (v) => setState(() => _categoryFilter = v ?? 'all'),
                              ),
                            DropdownButton<String>(
                              value: _sortBy,
                              underline: const SizedBox(),
                              items: const [
                                DropdownMenuItem(value: 'name', child: Text('Sort: Name A–Z', style: TextStyle(fontSize: 12.5))),
                                DropdownMenuItem(value: 'price_asc', child: Text('Price: Low–High', style: TextStyle(fontSize: 12.5))),
                                DropdownMenuItem(value: 'price_desc', child: Text('Price: High–Low', style: TextStyle(fontSize: 12.5))),
                                DropdownMenuItem(value: 'stock_asc', child: Text('Lowest Stock First', style: TextStyle(fontSize: 12.5))),
                              ],
                              onChanged: (v) => setState(() => _sortBy = v ?? 'name'),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),

              if (_isLoading)
                const Padding(
                  padding: EdgeInsets.all(40),
                  child: LoadingStateWidget(message: 'Loading plant catalog...'),
                )
              else if (_error != null)
                ErrorStateWidget(message: _error!, onRetry: _loadData)
              else
                DataTableWidget<Map<String, dynamic>>(
                  items: filtered,
                  emptyIcon: Icons.local_florist_outlined,
                  emptyTitle: 'No plant varieties found',
                  emptySubtitle: 'Adjust search/filters or add a new plant variety.',
                  onRowTap: _showPlantDetailSheet,
                  columns: [
                    EnterpriseColumn<Map<String, dynamic>>(
                      label: 'PLANT VARIETY',
                      cellBuilder: (p) => Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          ClipRRect(
                            borderRadius: BorderRadius.circular(8),
                            child: SizedBox(
                              width: 36,
                              height: 36,
                              child: AppProductImage.thumbnail(
                                imageUrl: ProductImageResolver.resolve(
                                  images: (p['images'] is List)
                                      ? (p['images'] as List).map((e) => e.toString()).toList()
                                      : const [],
                                  sku: p['sku']?.toString() ?? '',
                                  commonName: p['common_name']?.toString() ?? '',
                                  crop: p['crop']?.toString() ?? '',
                                  variety: p['variety']?.toString() ?? '',
                                  categoryName: p['category_name']?.toString() ?? '',
                                ).imagePath,
                                cropName: (p['crop'] ?? p['common_name'] ?? 'Plant').toString(),
                                size: 36,
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Text(p['common_name']?.toString() ?? '', style: AVRTextStyles.titleSmall),
                              if ((p['scientific_name'] ?? '').toString().isNotEmpty)
                                Text(
                                  p['scientific_name'].toString(),
                                  style: AVRTextStyles.bodySmall.copyWith(fontStyle: FontStyle.italic),
                                ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    EnterpriseColumn<Map<String, dynamic>>(
                      label: 'SKU / CATEGORY',
                      cellBuilder: (p) => Text('${p['sku'] ?? ''}\n${p['category_name'] ?? 'Uncategorized'}'),
                    ),
                    EnterpriseColumn<Map<String, dynamic>>(
                      label: 'STOCK',
                      numeric: true,
                      cellBuilder: (p) {
                        final stock = int.tryParse((p['available_stock'] ?? p['total_stock'] ?? 0).toString()) ?? 0;
                        return Text(
                          '$stock',
                          style: AVRTextStyles.titleSmall.copyWith(
                            color: stock <= 10 ? AVRColors.warning : AVRColors.primaryGreen,
                          ),
                        );
                      },
                    ),
                    EnterpriseColumn<Map<String, dynamic>>(
                      label: 'PRICE',
                      numeric: true,
                      cellBuilder: (p) => Text('₹${p['price'] ?? 0}', style: AVRTextStyles.titleSmall),
                    ),
                    EnterpriseColumn<Map<String, dynamic>>(
                      label: 'STATUS',
                      cellBuilder: (p) => StatusBadge(status: (p['status'] ?? 'active').toString()),
                    ),
                    if (canManage)
                      EnterpriseColumn<Map<String, dynamic>>(
                        label: 'ACTIONS',
                        cellBuilder: (p) => Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            IconButton(
                              icon: const Icon(Icons.visibility_outlined, size: 18),
                              tooltip: 'View Details',
                              onPressed: () => _showPlantDetailSheet(p),
                            ),
                            IconButton(
                              icon: const Icon(Icons.edit_outlined, size: 18),
                              tooltip: 'Edit Plant',
                              onPressed: () => _showPlantDialog(existing: p),
                            ),
                            IconButton(
                              icon: const Icon(Icons.delete_outline, size: 18, color: AVRColors.error),
                              tooltip: 'Delete Plant',
                              onPressed: () => _confirmDeletePlant(p),
                            ),
                          ],
                        ),
                      ),
                  ],
                  mobileCardBuilder: (ctx, p) {
                    final stock = int.tryParse((p['available_stock'] ?? p['total_stock'] ?? 0).toString()) ?? 0;
                    final status = (p['status'] ?? 'active').toString();
                    return Card(
                      child: ListTile(
                        onTap: () => _showPlantDetailSheet(p),
                        leading: ClipRRect(
                          borderRadius: BorderRadius.circular(10),
                          child: SizedBox(
                            width: 44,
                            height: 44,
                            child: AppProductImage.thumbnail(
                              imageUrl: ProductImageResolver.resolve(
                                images: (p['images'] is List)
                                    ? (p['images'] as List).map((e) => e.toString()).toList()
                                    : const [],
                                sku: p['sku']?.toString() ?? '',
                                commonName: p['common_name']?.toString() ?? '',
                                crop: p['crop']?.toString() ?? '',
                                variety: p['variety']?.toString() ?? '',
                                categoryName: p['category_name']?.toString() ?? '',
                              ).imagePath,
                              cropName: (p['crop'] ?? p['common_name'] ?? 'Plant').toString(),
                              size: 44,
                            ),
                          ),
                        ),
                        title: Text(p['common_name']?.toString() ?? '', style: AVRTextStyles.titleSmall),
                        subtitle: Text(
                          '${p['category_name'] ?? 'Uncategorized'} • Stock: $stock • ₹${p['price'] ?? 0}',
                        ),
                        trailing: canManage
                            ? PopupMenuButton<String>(
                                onSelected: (v) {
                                  if (v == 'view') _showPlantDetailSheet(p);
                                  if (v == 'edit') _showPlantDialog(existing: p);
                                  if (v == 'delete') _confirmDeletePlant(p);
                                },
                                itemBuilder: (_) => const [
                                  PopupMenuItem(value: 'view', child: Text('View Details')),
                                  PopupMenuItem(value: 'edit', child: Text('Edit Plant')),
                                  PopupMenuItem(value: 'delete', child: Text('Delete')),
                                ],
                              )
                            : StatusBadge(status: status),
                      ),
                    );
                  },
                ),
            ],
          ),
        ),
      ),
    );
  }
}
