import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:image_picker/image_picker.dart';
import 'package:zim_herbs_repo/core/components/app_page_header.dart';
import 'package:zim_herbs_repo/core/utils/enums.dart';
import 'package:zim_herbs_repo/core/utils/responsive.dart';
import 'package:zim_herbs_repo/core/utils/responsive_sizes.dart';
import 'package:zim_herbs_repo/features/auth/domain/user_model.dart';
import 'package:zim_herbs_repo/features/marketplace/store/data/models/product_model.dart';
import 'package:zim_herbs_repo/features/marketplace/store/data/repository/store_repository.dart';
import 'package:zim_herbs_repo/features/repository/herbs/domain/entities/herb.dart';
import 'package:zim_herbs_repo/features/repository/herbs/presentation/cubit/herb_cubit.dart';
import 'package:zim_herbs_repo/features/repository/herbs/presentation/cubit/herb_state.dart';

class AddEditProductPage extends StatefulWidget {
  final ProductModel? product;
  final UserModel? currentUser;
  final bool isSupplierMode;

  const AddEditProductPage({
    super.key,
    this.product,
    this.currentUser,
    this.isSupplierMode = false,
  });

  @override
  State<AddEditProductPage> createState() => _AddEditProductPageState();
}

class _AddEditProductPageState extends State<AddEditProductPage> {
  final _formKey = GlobalKey<FormState>();
  final _repo = StoreRepository();

  late final TextEditingController _nameController;
  late final TextEditingController _priceController;
  late final TextEditingController _unitController;
  late final TextEditingController _stockController;
  late final TextEditingController _supplierNameController;
  late final TextEditingController _supplierLocationController;
  late final TextEditingController _imageUrlController;
  late final TextEditingController _descriptionController;

  late String _selectedCategory;
  final Set<String> _selectedHerbIds = {};
  final Set<String> _selectedRemedyIds = {};
  String? _selectedSupplierId;
  late bool _publishNow;

  List<VerifiedSupplierOption> _verifiedSuppliers = const [];
  List<({String id, String name})> _remedyOptions = const [];
  bool _isLoadingSuppliers = true;

  XFile? _pickedImage;
  Uint8List? _pickedImageBytes;
  bool _isSaving = false;

  bool get _isEditing => widget.product != null;

  static final List<String> _categories = StoreRepository.defaultCategories
      .where((c) => c != 'All')
      .toList();

  @override
  void initState() {
    super.initState();
    final p = widget.product;
    _nameController = TextEditingController(text: p?.name ?? '');
    _priceController = TextEditingController(
      text: p != null ? p.priceUsd.toStringAsFixed(2) : '',
    );
    _unitController = TextEditingController(text: p?.unit ?? '100g');
    _stockController = TextEditingController(
      text: p != null ? p.stockQty.toString() : '10',
    );
    _supplierNameController = TextEditingController(
      text: p?.supplierName ?? widget.currentUser?.name ?? '',
    );
    _supplierLocationController = TextEditingController(
      text: p?.supplierLocation ?? widget.currentUser?.location ?? 'Zimbabwe',
    );
    _imageUrlController = TextEditingController(text: p?.primaryImageUrl ?? '');
    _descriptionController = TextEditingController(text: p?.description ?? '');

    _selectedCategory = (p != null && _categories.contains(p.category))
        ? p.category
        : _categories.first;
    if (p != null) {
      _selectedHerbIds.addAll(p.herbIds);
      if (p.herbIds.isEmpty && p.herbId != null) {
        _selectedHerbIds.add(p.herbId!);
      }
      _selectedRemedyIds.addAll(p.remedyIds);
    }
    _selectedSupplierId = p?.supplierId ??
        (widget.isSupplierMode ? widget.currentUser?.id : null);
    _publishNow = widget.isSupplierMode ? false : (p?.isPublished ?? true);

    _loadInitialLookups();
  }

  Future<void> _loadInitialLookups() async {
    try {
      final remediesFuture = _repo.getRemediesForLinking();
      if (widget.isSupplierMode && widget.currentUser != null) {
        final me =
            await _repo.getVerifiedSupplierById(widget.currentUser!.id);
        final remedies = await remediesFuture;
        if (mounted) {
          setState(() {
            _remedyOptions = remedies;
            if (me != null) {
              _verifiedSuppliers = [me];
              _selectedSupplierId = me.id;
              _supplierNameController.text = me.supplierName;
              _supplierLocationController.text = me.location;
            }
            _isLoadingSuppliers = false;
          });
        }
      } else {
        final list = await _repo.getVerifiedSuppliers();
        final remedies = await remediesFuture;
        if (mounted) {
          setState(() {
            _remedyOptions = remedies;
            _verifiedSuppliers = list;
            if (_selectedSupplierId == null && list.isNotEmpty) {
              _selectedSupplierId = list.first.id;
              if (!_isEditing) {
                _supplierNameController.text = list.first.supplierName;
                _supplierLocationController.text = list.first.location;
              }
            }
            _isLoadingSuppliers = false;
          });
        }
      }
    } catch (_) {
      if (mounted) setState(() => _isLoadingSuppliers = false);
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _priceController.dispose();
    _unitController.dispose();
    _stockController.dispose();
    _supplierNameController.dispose();
    _supplierLocationController.dispose();
    _imageUrlController.dispose();
    _descriptionController.dispose();
    super.dispose();
  }

  Future<void> _pickImage() async {
    final picker = ImagePicker();
    final file = await picker.pickImage(
      source: ImageSource.gallery,
      imageQuality: 85,
    );
    if (file == null) return;
    final bytes = await file.readAsBytes();
    if (!mounted) return;
    setState(() {
      _pickedImage = file;
      _pickedImageBytes = bytes;
    });
  }

  Future<void> _saveProduct() async {
    if (_selectedSupplierId == null || _selectedSupplierId!.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          backgroundColor: Color(0xFFDC2626),
          content: Text(
            'An approved & verified supplier is required to register a product.',
          ),
        ),
      );
      return;
    }
    if (_selectedHerbIds.isEmpty && _selectedRemedyIds.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          backgroundColor: Color(0xFFDC2626),
          content: Text(
            'Please link at least one Herb or Remedy to this product.',
          ),
        ),
      );
      return;
    }
    if (!_formKey.currentState!.validate() || _isSaving) return;
    setState(() => _isSaving = true);

    try {
      String finalImageUrl = _imageUrlController.text.trim();
      if (_pickedImage != null) {
        finalImageUrl = await _repo.uploadProductImage(
          _pickedImage!,
          folderId: widget.product?.id ?? 'products',
        );
      }

      final priceUsd = double.tryParse(_priceController.text.trim()) ?? 0.0;
      final stockQty = int.tryParse(_stockController.text.trim()) ?? 0;

      final effectiveStatus = widget.isSupplierMode
          ? RecordValidationStatus.submitted
          : (_publishNow
              ? RecordValidationStatus.published
              : RecordValidationStatus.submitted);

      final model = ProductModel(
        id: widget.product?.id ?? '',
        supplierId: _selectedSupplierId,
        herbId: _selectedHerbIds.isNotEmpty ? _selectedHerbIds.first : null,
        herbIds: _selectedHerbIds.toList(),
        remedyIds: _selectedRemedyIds.toList(),
        name: _nameController.text.trim(),
        priceUsd: priceUsd,
        unit: _unitController.text.trim().isEmpty
            ? '100g'
            : _unitController.text.trim(),
        stockQty: stockQty,
        imageUrl: finalImageUrl,
        imageUrls: finalImageUrl.isNotEmpty ? [finalImageUrl] : const [],
        description: _descriptionController.text.trim(),
        category: _selectedCategory,
        supplierName: _supplierNameController.text.trim(),
        supplierLocation: _supplierLocationController.text.trim(),
        validationStatus: effectiveStatus,
      );

      if (_isEditing) {
        await _repo.updateProduct(model);
      } else {
        await _repo.createProduct(model);
      }

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: const Color(0xFF1B5E20),
          content: Text(
            widget.isSupplierMode
                ? 'Product "${model.name}" submitted for admin approval!'
                : (_isEditing
                    ? 'Product "${model.name}" updated!'
                    : 'Product "${model.name}" created!'),
          ),
        ),
      );
      Navigator.pop(context, true);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: const Color(0xFFDC2626),
          content: Text('Failed to save product: $e'),
        ),
      );
      setState(() => _isSaving = false);
    }
  }

  Future<void> _openMultiSelectDialog({
    required String title,
    required List<({String id, String name})> options,
    required Set<String> selectedIds,
  }) async {
    final tempSelected = Set<String>.from(selectedIds);
    String query = '';

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setDialogState) {
          final filtered = options
              .where(
                (o) =>
                    query.isEmpty ||
                    o.name.toLowerCase().contains(query.toLowerCase()),
              )
              .toList();

          return AlertDialog(
            title: Text(title),
            content: SizedBox(
              width: 420,
              height: 380,
              child: Column(
                children: [
                  TextField(
                    decoration: const InputDecoration(
                      hintText: 'Search...',
                      prefixIcon: Icon(Icons.search_rounded),
                      isDense: true,
                      border: OutlineInputBorder(),
                    ),
                    onChanged: (v) => setDialogState(() => query = v),
                  ),
                  const SizedBox(height: 10),
                  Expanded(
                    child: filtered.isEmpty
                        ? const Center(child: Text('No matches found'))
                        : ListView.builder(
                            itemCount: filtered.length,
                            itemBuilder: (_, index) {
                              final item = filtered[index];
                              final checked = tempSelected.contains(item.id);
                              return CheckboxListTile(
                                dense: true,
                                value: checked,
                                title: Text(item.name),
                                onChanged: (val) {
                                  setDialogState(() {
                                    if (val == true) {
                                      tempSelected.add(item.id);
                                    } else {
                                      tempSelected.remove(item.id);
                                    }
                                  });
                                },
                              );
                            },
                          ),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text('Cancel'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(ctx, true),
                child: Text('Done (${tempSelected.length})'),
              ),
            ],
          );
        },
      ),
    );

    if (confirmed == true) {
      setState(() {
        selectedIds
          ..clear()
          ..addAll(tempSelected);
      });
    }
  }

  Widget _buildLinksSection(List<Herb> herbs) {
    final herbOptions =
        herbs.map((h) => (id: h.id, name: h.nameEn)).toList();
    final hasAnyLink =
        _selectedHerbIds.isNotEmpty || _selectedRemedyIds.isNotEmpty;

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: hasAnyLink
              ? const Color(0xFFCBD5E1)
              : const Color(0xFFFCA5A5),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Icons.link_rounded,
                size: 18,
                color: Color(0xFF1B5E20),
              ),
              const SizedBox(width: 8),
              const Expanded(
                child: Text(
                  'Linked Herbs & Remedies *',
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 13.5,
                  ),
                ),
              ),
              if (!hasAnyLink)
                const Text(
                  'Select at least 1',
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                    color: Color(0xFFDC2626),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 10,
            runSpacing: 8,
            children: [
              OutlinedButton.icon(
                onPressed: () => _openMultiSelectDialog(
                  title: 'Select Linked Herbs',
                  options: herbOptions,
                  selectedIds: _selectedHerbIds,
                ),
                icon: const Icon(Icons.local_florist_rounded, size: 16),
                label: Text('Link Herbs (${_selectedHerbIds.length})'),
              ),
              OutlinedButton.icon(
                onPressed: () => _openMultiSelectDialog(
                  title: 'Select Linked Remedies',
                  options: _remedyOptions,
                  selectedIds: _selectedRemedyIds,
                ),
                icon: const Icon(Icons.healing_rounded, size: 16),
                label: Text('Link Remedies (${_selectedRemedyIds.length})'),
              ),
            ],
          ),
          if (hasAnyLink) ...[
            const SizedBox(height: 10),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                ..._selectedHerbIds.map((hid) {
                  final match = herbOptions.where((h) => h.id == hid);
                  final label =
                      match.isNotEmpty ? match.first.name : 'Herb';
                  return InputChip(
                    avatar: const Icon(
                      Icons.local_florist_rounded,
                      size: 14,
                      color: Color(0xFF1B5E20),
                    ),
                    label: Text(label, style: const TextStyle(fontSize: 12)),
                    backgroundColor: const Color(0xFFEAF5EB),
                    onDeleted: () =>
                        setState(() => _selectedHerbIds.remove(hid)),
                  );
                }),
                ..._selectedRemedyIds.map((rid) {
                  final match = _remedyOptions.where((r) => r.id == rid);
                  final label =
                      match.isNotEmpty ? match.first.name : 'Remedy';
                  return InputChip(
                    avatar: const Icon(
                      Icons.healing_rounded,
                      size: 14,
                      color: Color(0xFF295CA2),
                    ),
                    label: Text(label, style: const TextStyle(fontSize: 12)),
                    backgroundColor: const Color(0xFFEBF3FC),
                    onDeleted: () =>
                        setState(() => _selectedRemedyIds.remove(rid)),
                  );
                }),
              ],
            ),
          ],
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDesktop = Responsive.isDesktop(context);
    final rs = ResponsiveSize(context);

    List<Herb> herbs = const [];
    try {
      final herbState = context.watch<HerbCubit>().state;
      if (herbState is HerbLoaded) {
        herbs = herbState.herbs;
      }
    } catch (_) {}

    return Scaffold(
      backgroundColor: const Color(0xFFF3F8F2),
      appBar: isDesktop
          ? null
          : AppPageAppBar(
              title: _isEditing ? 'Edit Product' : 'Add Product',
              onBack: () => Navigator.pop(context),
            ),
      body: SafeArea(
        child: Column(
          children: [
            AppPageHeader(
              icon: Icons.inventory_2_rounded,
              iconColor: const Color(0xFFA85B18),
              title: _isEditing ? 'Edit Store Product' : 'Add Store Product',
              subtitle: widget.isSupplierMode
                  ? 'Submit your herbal product for moderation review before it appears in the public store'
                  : 'Configure product pricing, stock level, verified supplier, and publication status',
              onBack: () => Navigator.pop(context),
            ),
            Expanded(
              child: SingleChildScrollView(
                padding: EdgeInsets.all(rs.defaultPadding),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 820),
                    child: Form(
                      key: _formKey,
                      child: Material(
                        color: Colors.white,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                          side: const BorderSide(color: Color(0xFFE2E8F0)),
                        ),
                        child: Padding(
                          padding: const EdgeInsets.all(22),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            // Image Upload Preview
                            Row(
                              children: [
                                Container(
                                  width: 96,
                                  height: 96,
                                  decoration: BoxDecoration(
                                    color: const Color(0xFFF8FAFC),
                                    borderRadius: BorderRadius.circular(12),
                                    border: Border.all(
                                      color: const Color(0xFFCBD5E1),
                                    ),
                                  ),
                                  clipBehavior: Clip.antiAlias,
                                  child: _pickedImageBytes != null
                                      ? Image.memory(
                                          _pickedImageBytes!,
                                          fit: BoxFit.cover,
                                        )
                                      : (_imageUrlController.text
                                              .trim()
                                              .isNotEmpty
                                          ? Image.network(
                                              _imageUrlController.text.trim(),
                                              fit: BoxFit.cover,
                                              errorBuilder: (_, _, _) =>
                                                  const Icon(
                                                Icons.broken_image_outlined,
                                                color: Colors.grey,
                                              ),
                                            )
                                          : const Icon(
                                              Icons.image_outlined,
                                              size: 36,
                                              color: Color(0xFF94A3B8),
                                            )),
                                ),
                                const SizedBox(width: 16),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      OutlinedButton.icon(
                                        onPressed: _pickImage,
                                        icon: const Icon(
                                          Icons.upload_rounded,
                                          size: 18,
                                        ),
                                        label: const Text('Upload Photo'),
                                      ),
                                      const SizedBox(height: 8),
                                      TextFormField(
                                        controller: _imageUrlController,
                                        decoration: const InputDecoration(
                                          labelText:
                                              'Or paste Image URL (optional)',
                                          isDense: true,
                                          border: OutlineInputBorder(),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 18),

                            TextFormField(
                              controller: _nameController,
                              decoration: const InputDecoration(
                                labelText: 'Product Name *',
                                hintText: 'e.g. Organic Moringa Leaf Powder',
                                border: OutlineInputBorder(),
                              ),
                              validator: (v) =>
                                  v == null || v.trim().isEmpty
                                      ? 'Product name is required'
                                      : null,
                            ),
                            const SizedBox(height: 14),

                            DropdownButtonFormField<String>(
                              initialValue: _selectedCategory,
                              isExpanded: true,
                              decoration: const InputDecoration(
                                labelText: 'Category *',
                                border: OutlineInputBorder(),
                              ),
                              items: _categories
                                  .map(
                                    (c) => DropdownMenuItem(
                                      value: c,
                                      child: Text(
                                        c,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                  )
                                  .toList(),
                              onChanged: (val) {
                                if (val != null) {
                                  setState(() => _selectedCategory = val);
                                }
                              },
                            ),
                            const SizedBox(height: 14),
                            _buildLinksSection(herbs),
                            const SizedBox(height: 14),

                            Row(
                              children: [
                                Expanded(
                                  child: TextFormField(
                                    controller: _priceController,
                                    keyboardType:
                                        const TextInputType.numberWithOptions(
                                      decimal: true,
                                    ),
                                    decoration: const InputDecoration(
                                      labelText: 'Price (USD) *',
                                      prefixText: '\$ ',
                                      border: OutlineInputBorder(),
                                    ),
                                    validator: (v) {
                                      final val =
                                          double.tryParse((v ?? '').trim());
                                      if (val == null || val < 0) {
                                        return 'Enter valid price';
                                      }
                                      return null;
                                    },
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: TextFormField(
                                    controller: _unitController,
                                    decoration: const InputDecoration(
                                      labelText: 'Pack Unit *',
                                      hintText: 'e.g. 100g, 50ml',
                                      border: OutlineInputBorder(),
                                    ),
                                    validator: (v) =>
                                        v == null || v.trim().isEmpty
                                            ? 'Required'
                                            : null,
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: TextFormField(
                                    controller: _stockController,
                                    keyboardType: TextInputType.number,
                                    decoration: const InputDecoration(
                                      labelText: 'Stock Qty *',
                                      border: OutlineInputBorder(),
                                    ),
                                    validator: (v) {
                                      final val =
                                          int.tryParse((v ?? '').trim());
                                      if (val == null || val < 0) {
                                        return 'Valid qty';
                                      }
                                      return null;
                                    },
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 14),

                            // Verified Supplier Selector (Strict Requirement)
                            if (!_isLoadingSuppliers && _verifiedSuppliers.isEmpty)
                              Container(
                                margin: const EdgeInsets.only(bottom: 14),
                                padding: const EdgeInsets.all(14),
                                decoration: BoxDecoration(
                                  color: const Color(0xFFFEF2F2),
                                  borderRadius: BorderRadius.circular(10),
                                  border: Border.all(
                                    color: const Color(0xFFFECACA),
                                  ),
                                ),
                                child: const Row(
                                  children: [
                                    Icon(
                                      Icons.gpp_bad_outlined,
                                      color: Color(0xFFDC2626),
                                      size: 20,
                                    ),
                                    SizedBox(width: 10),
                                    Expanded(
                                      child: Text(
                                        'No approved suppliers found. A supplier must register and be approved in Moderation Hub before products can be registered.',
                                        style: TextStyle(
                                          fontSize: 12.5,
                                          fontWeight: FontWeight.w600,
                                          color: Color(0xFF991B1B),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              )
                            else if (!widget.isSupplierMode &&
                                !_isLoadingSuppliers)
                              Padding(
                                padding: const EdgeInsets.only(bottom: 14),
                                child: DropdownButtonFormField<String>(
                                  initialValue: _verifiedSuppliers.any(
                                    (s) => s.id == _selectedSupplierId,
                                  )
                                      ? _selectedSupplierId
                                      : null,
                                  isExpanded: true,
                                  decoration: const InputDecoration(
                                    labelText: 'Verified Supplier *',
                                    helperText:
                                        'Only registered & approved suppliers can list products.',
                                    border: OutlineInputBorder(),
                                  ),
                                  items: _verifiedSuppliers
                                      .map(
                                        (s) => DropdownMenuItem<String>(
                                          value: s.id,
                                          child: Text(
                                            '${s.supplierName} (${s.location})',
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                        ),
                                      )
                                      .toList(),
                                  validator: (val) => val == null || val.isEmpty
                                      ? 'Please select an approved supplier'
                                      : null,
                                  onChanged: (val) {
                                    setState(() {
                                      _selectedSupplierId = val;
                                      if (val != null) {
                                        final match =
                                            _verifiedSuppliers.firstWhere(
                                          (s) => s.id == val,
                                        );
                                        _supplierNameController.text =
                                            match.supplierName;
                                        _supplierLocationController.text =
                                            match.location;
                                      }
                                    });
                                  },
                                ),
                              ),

                            Row(
                              children: [
                                Expanded(
                                  child: TextFormField(
                                    controller: _supplierNameController,
                                    readOnly: true,
                                    decoration: const InputDecoration(
                                      labelText: 'Supplier Name *',
                                      border: OutlineInputBorder(),
                                    ),
                                    validator: (v) =>
                                        v == null || v.trim().isEmpty
                                            ? 'Required'
                                            : null,
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: TextFormField(
                                    controller: _supplierLocationController,
                                    readOnly: true,
                                    decoration: const InputDecoration(
                                      labelText: 'Supplier Location *',
                                      border: OutlineInputBorder(),
                                    ),
                                    validator: (v) =>
                                        v == null || v.trim().isEmpty
                                            ? 'Required'
                                            : null,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 14),

                            TextFormField(
                              controller: _descriptionController,
                              maxLines: 3,
                              decoration: const InputDecoration(
                                labelText: 'Product Description *',
                                border: OutlineInputBorder(),
                              ),
                              validator: (v) =>
                                  v == null || v.trim().isEmpty
                                      ? 'Description is required'
                                      : null,
                            ),
                            const SizedBox(height: 12),

                            if (!widget.isSupplierMode)
                              SwitchListTile(
                                contentPadding: EdgeInsets.zero,
                                title: const Text(
                                  'Publish immediately to Public Storefront',
                                  style: TextStyle(fontWeight: FontWeight.w600),
                                ),
                                subtitle: const Text(
                                  'Turn off to save as Submitted for moderation review',
                                  style: TextStyle(fontSize: 12),
                                ),
                                value: _publishNow,
                                onChanged: (v) =>
                                    setState(() => _publishNow = v),
                              ),
                            const SizedBox(height: 18),

                            SizedBox(
                              height: 50,
                              child: FilledButton.icon(
                                onPressed: (_isSaving ||
                                        _isLoadingSuppliers ||
                                        _verifiedSuppliers.isEmpty)
                                    ? null
                                    : _saveProduct,
                                icon: _isSaving
                                    ? const SizedBox(
                                        width: 18,
                                        height: 18,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2,
                                          color: Colors.white,
                                        ),
                                      )
                                    : const Icon(Icons.save_rounded),
                                label: Text(
                                  _isSaving
                                      ? 'Saving Product...'
                                      : (widget.isSupplierMode
                                          ? 'Submit for Approval'
                                          : (_isEditing
                                              ? 'Update Product'
                                              : 'Create Product')),
                                  style: const TextStyle(
                                    fontSize: 15,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                                style: FilledButton.styleFrom(
                                  backgroundColor: const Color(0xFF1B5E20),
                                ),
                              ),
                            ),
                          ],
                        ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
