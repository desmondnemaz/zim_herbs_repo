import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:zim_herbs_repo/core/components/app_error_view.dart';
import 'package:zim_herbs_repo/core/components/app_page_header.dart';
import 'package:zim_herbs_repo/core/components/app_search_bar.dart';
import 'package:zim_herbs_repo/core/components/validation_status_chip.dart';
import 'package:zim_herbs_repo/core/utils/enums.dart';
import 'package:zim_herbs_repo/core/utils/responsive.dart';
import 'package:zim_herbs_repo/core/utils/responsive_sizes.dart';
import 'package:zim_herbs_repo/features/auth/domain/user_model.dart';
import 'package:zim_herbs_repo/features/marketplace/store/bloc/store_bloc.dart';
import 'package:zim_herbs_repo/features/marketplace/store/bloc/store_event.dart';
import 'package:zim_herbs_repo/features/marketplace/store/data/models/order_model.dart';
import 'package:zim_herbs_repo/features/marketplace/store/data/models/product_model.dart';
import 'package:zim_herbs_repo/features/marketplace/store/data/repository/store_repository.dart';
import 'add_edit_product_page.dart';

class MarketplaceManagementScreen extends StatefulWidget {
  final VoidCallback? onBack;
  final UserModel? user;

  const MarketplaceManagementScreen({
    super.key,
    this.onBack,
    this.user,
  });

  @override
  State<MarketplaceManagementScreen> createState() =>
      _MarketplaceManagementScreenState();
}

class _MarketplaceManagementScreenState
    extends State<MarketplaceManagementScreen>
    with SingleTickerProviderStateMixin {
  final StoreRepository _repo = StoreRepository();
  late final TabController _tabController;

  bool _isLoading = true;
  String? _error;

  List<ProductModel> _products = [];
  List<OrderModel> _orders = [];

  String _searchQuery = '';
  String _statusFilter = 'All';

  bool get _isStaff => widget.user?.canModerate ?? false;
  bool get _isSupplierOnly => !_isStaff && (widget.user?.isSupplier ?? false);

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    _loadData();
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  Future<void> _loadData() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });

    final supplierFilter = _isSupplierOnly ? widget.user?.id : null;

    try {
      final results = await Future.wait([
        _repo.getAllProductsForManagement(supplierId: supplierFilter),
        _repo.getAllOrders(supplierId: supplierFilter),
      ]);

      if (mounted) {
        setState(() {
          _products = results[0] as List<ProductModel>;
          _orders = results[1] as List<OrderModel>;
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = e.toString();
          _isLoading = false;
        });
      }
    }
  }

  void _refreshPublicStore() {
    try {
      context.read<StoreBloc>().add(FetchProducts());
    } catch (_) {}
  }

  Future<void> _openAddEditProduct([ProductModel? product]) async {
    final saved = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) => AddEditProductPage(
          product: product,
          currentUser: widget.user,
          isSupplierMode: _isSupplierOnly,
        ),
      ),
    );
    if (saved == true) {
      await _loadData();
      _refreshPublicStore();
    }
  }

  Future<void> _togglePublish(ProductModel product) async {
    final target = product.isPublished
        ? RecordValidationStatus.validated
        : RecordValidationStatus.published;
    try {
      await _repo.updateProductValidationStatus(product.id, target);
      await _loadData();
      _refreshPublicStore();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: const Color(0xFFDC2626),
          content: Text('Status update failed: $e'),
        ),
      );
    }
  }

  Future<void> _deleteProduct(ProductModel product) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete Product'),
        content: Text('Remove "${product.name}" from the marketplace?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );

    if (confirmed != true) return;
    try {
      await _repo.deleteProduct(product.id);
      await _loadData();
      _refreshPublicStore();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: const Color(0xFFDC2626),
          content: Text('Delete failed: $e'),
        ),
      );
    }
  }

  List<ProductModel> get _filteredProducts {
    return _products.where((p) {
      final matchesQuery = _searchQuery.isEmpty ||
          p.name.toLowerCase().contains(_searchQuery.toLowerCase()) ||
          p.category.toLowerCase().contains(_searchQuery.toLowerCase()) ||
          p.supplierName.toLowerCase().contains(_searchQuery.toLowerCase());

      final matchesStatus = _statusFilter == 'All' ||
          p.validationStatus.label.toLowerCase() ==
              _statusFilter.toLowerCase();

      return matchesQuery && matchesStatus;
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    final isDesktop = Responsive.isDesktop(context);
    final rs = ResponsiveSize(context);
    final canDelete = widget.user?.canManageUsers ?? false;

    return Scaffold(
      backgroundColor: const Color(0xFFF3F8F2),
      appBar: isDesktop
          ? null
          : AppPageAppBar(
              title: 'Marketplace Management',
              onBack: widget.onBack,
            ),
      body: SafeArea(
        child: Column(
          children: [
            AppPageHeader(
              icon: Icons.storefront_rounded,
              iconColor: const Color(0xFFA85B18),
              title: _isSupplierOnly
                  ? 'My Supplier Store'
                  : 'Marketplace Management',
              subtitle: _isSupplierOnly
                  ? 'Submit herbal products for verification and track incoming customer orders'
                  : 'Manage store products, stock levels, publication status, and customer orders',
              onBack: widget.onBack ?? () => Navigator.pop(context),
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  IconButton(
                    tooltip: 'Refresh Data',
                    icon: const Icon(Icons.refresh_rounded),
                    onPressed: _loadData,
                  ),
                  const SizedBox(width: 6),
                  FilledButton.icon(
                    onPressed: () => _openAddEditProduct(),
                    icon: const Icon(Icons.add_rounded, size: 18),
                    label: const Text('Add Product'),
                    style: FilledButton.styleFrom(
                      backgroundColor: const Color(0xFF1B5E20),
                    ),
                  ),
                ],
              ),
            ),

            // Tabs
            Container(
              color: Colors.white,
              child: TabBar(
                controller: _tabController,
                labelColor: const Color(0xFF1B5E20),
                indicatorColor: const Color(0xFF1B5E20),
                tabs: [
                  Tab(text: 'Products DataTable (${_products.length})'),
                  Tab(text: 'Orders DataTable (${_orders.length})'),
                ],
              ),
            ),

            Expanded(
              child: _isLoading
                  ? const Center(child: CircularProgressIndicator())
                  : _error != null
                      ? AppErrorView(message: _error!, onRetry: _loadData)
                      : TabBarView(
                          controller: _tabController,
                          children: [
                            _buildProductsTab(rs, canDelete),
                            _buildOrdersTab(rs),
                          ],
                        ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildProductsTab(ResponsiveSize rs, bool canDelete) {
    final rows = _filteredProducts;
    final statuses = ['All', 'Published', 'Submitted', 'Rejected'];

    return Padding(
      padding: EdgeInsets.all(rs.defaultPadding),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            spacing: 12,
            runSpacing: 10,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              SizedBox(
                width: 320,
                child: AppSearchBar(
                  hintText: 'Search products, categories, suppliers...',
                  onChanged: (q) => setState(() => _searchQuery = q),
                ),
              ),
              Wrap(
                spacing: 8,
                children: statuses.map((status) {
                  final selected = _statusFilter == status;
                  return ChoiceChip(
                    label: Text(status),
                    selected: selected,
                    onSelected: (_) => setState(() => _statusFilter = status),
                  );
                }).toList(),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Expanded(
            child: rows.isEmpty
                ? Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.inventory_2_outlined,
                          size: 56,
                          color: Colors.grey.shade400,
                        ),
                        const SizedBox(height: 10),
                        const Text(
                          'No products match your filter',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 10),
                        FilledButton.icon(
                          onPressed: () => _openAddEditProduct(),
                          icon: const Icon(Icons.add_rounded),
                          label: const Text('Add First Product'),
                        ),
                      ],
                    ),
                  )
                : Container(
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: const Color(0xFFE2E8F0)),
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: SingleChildScrollView(
                      scrollDirection: Axis.vertical,
                      child: SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: DataTable(
                          headingRowColor: WidgetStateProperty.all(
                            const Color(0xFFF8FAFC),
                          ),
                          columns: const [
                            DataColumn(label: Text('Product')),
                            DataColumn(label: Text('Category')),
                            DataColumn(label: Text('Price (USD)'), numeric: true),
                            DataColumn(label: Text('Unit')),
                            DataColumn(label: Text('Stock'), numeric: true),
                            DataColumn(label: Text('Supplier')),
                            DataColumn(label: Text('Status')),
                            DataColumn(label: Text('Actions')),
                          ],
                          rows: rows.map((p) {
                            return DataRow(
                              cells: [
                                DataCell(
                                  Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      ClipRRect(
                                        borderRadius: BorderRadius.circular(6),
                                        child: p.primaryImageUrl.isNotEmpty
                                            ? Image.network(
                                                p.primaryImageUrl,
                                                width: 34,
                                                height: 34,
                                                fit: BoxFit.cover,
                                                errorBuilder: (_, _, _) =>
                                                    const Icon(
                                                  Icons.eco_outlined,
                                                  size: 20,
                                                ),
                                              )
                                            : const Icon(
                                                Icons.eco_outlined,
                                                size: 20,
                                              ),
                                      ),
                                      const SizedBox(width: 10),
                                      ConstrainedBox(
                                        constraints:
                                            const BoxConstraints(maxWidth: 190),
                                        child: Text(
                                          p.name,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                DataCell(Text(p.category)),
                                DataCell(
                                  Text(
                                    p.price,
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w700,
                                      color: Color(0xFF1B5E20),
                                    ),
                                  ),
                                ),
                                DataCell(Text(p.unit)),
                                DataCell(
                                  Text(
                                    '${p.stockQty}',
                                    style: TextStyle(
                                      fontWeight: FontWeight.w700,
                                      color: p.stockQty > 0
                                          ? const Color(0xFF1E293B)
                                          : const Color(0xFFDC2626),
                                    ),
                                  ),
                                ),
                                DataCell(Text(p.supplierName)),
                                DataCell(
                                  ValidationStatusChip(
                                    status: p.validationStatus,
                                    isOutlined: false,
                                  ),
                                ),
                                DataCell(
                                  Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      IconButton(
                                        tooltip: 'Edit Product',
                                        icon: const Icon(
                                          Icons.edit_outlined,
                                          size: 19,
                                        ),
                                        onPressed: () =>
                                            _openAddEditProduct(p),
                                      ),
                                      if (_isStaff)
                                        IconButton(
                                          tooltip: p.isPublished
                                              ? 'Unpublish'
                                              : 'Publish',
                                          icon: Icon(
                                            p.isPublished
                                                ? Icons.unpublished_outlined
                                                : Icons.publish_rounded,
                                            size: 19,
                                            color: p.isPublished
                                                ? Colors.orange
                                                : const Color(0xFF059669),
                                          ),
                                          onPressed: () => _togglePublish(p),
                                        ),
                                      if (canDelete)
                                        IconButton(
                                          tooltip: 'Delete Product',
                                          icon: const Icon(
                                            Icons.delete_outline_rounded,
                                            size: 19,
                                            color: Color(0xFFDC2626),
                                          ),
                                          onPressed: () => _deleteProduct(p),
                                        ),
                                    ],
                                  ),
                                ),
                              ],
                            );
                          }).toList(),
                        ),
                      ),
                    ),
                  ),
          ),
        ],
      ),
    );
  }

  Widget _buildOrdersTab(ResponsiveSize rs) {
    if (_orders.isEmpty) {
      return const Center(
        child: Text(
          'No customer orders have been placed yet.',
          style: TextStyle(fontSize: 15, color: Color(0xFF64748B)),
        ),
      );
    }

    const orderStatuses = [
      'pending',
      'confirmed',
      'dispatched',
      'delivered',
      'cancelled',
    ];

    return Padding(
      padding: EdgeInsets.all(rs.defaultPadding),
      child: Container(
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: const Color(0xFFE2E8F0)),
        ),
        clipBehavior: Clip.antiAlias,
        child: SingleChildScrollView(
          scrollDirection: Axis.vertical,
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: DataTable(
              headingRowColor: WidgetStateProperty.all(
                const Color(0xFFF8FAFC),
              ),
              columns: const [
                DataColumn(label: Text('Order #')),
                DataColumn(label: Text('Recipient')),
                DataColumn(label: Text('Phone')),
                DataColumn(label: Text('City')),
                DataColumn(label: Text('Items'), numeric: true),
                DataColumn(label: Text('Total (USD)'), numeric: true),
                DataColumn(label: Text('Payment')),
                DataColumn(label: Text('Order Status')),
              ],
              rows: _orders.map((order) {
                return DataRow(
                  cells: [
                    DataCell(
                      Text(
                        order.orderNumber,
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                    ),
                    DataCell(Text(order.deliveryName)),
                    DataCell(Text(order.deliveryPhone)),
                    DataCell(Text(order.deliveryCity)),
                    DataCell(Text('${order.items.length}')),
                    DataCell(
                      Text(
                        '\$${order.totalUsd.toStringAsFixed(2)}',
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          color: Color(0xFF1B5E20),
                        ),
                      ),
                    ),
                    DataCell(Text(order.paymentStatus.toUpperCase())),
                    DataCell(
                      DropdownButton<String>(
                        value: orderStatuses.contains(order.orderStatus)
                            ? order.orderStatus
                            : 'pending',
                        underline: const SizedBox.shrink(),
                        items: orderStatuses
                            .map(
                              (s) => DropdownMenuItem(
                                value: s,
                                child: Text(s.toUpperCase()),
                              ),
                            )
                            .toList(),
                        onChanged: (newStatus) async {
                          if (newStatus == null) return;
                          await _repo.updateOrderStatus(order.id, newStatus);
                          await _loadData();
                        },
                      ),
                    ),
                  ],
                );
              }).toList(),
            ),
          ),
        ),
      ),
    );
  }
}
