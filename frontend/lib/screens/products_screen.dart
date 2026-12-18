import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/utils/ui_feedback.dart';
import '../models/product.dart';
import '../repositories/product_repository.dart';
import '../state/app_state.dart';
import '../theme/colors.dart';
import '../theme/typography.dart';
import 'product_listing_screen.dart';
import 'product_selector_screen.dart';
import 'reverse_track_selector_screen.dart';
import 'rubber_pad_selector_screen.dart';

class ProductsScreen extends StatefulWidget {
  final ProductRepository? repository;

  const ProductsScreen({super.key, this.repository});

  @override
  State<ProductsScreen> createState() => _ProductsScreenState();
}

class _ProductsScreenState extends State<ProductsScreen> {
  List<Map<String, dynamic>> _categories = [];
  List<Product> _products = [];
  int _totalProducts = 0;
  bool _isLoading = true;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  ProductRepository get _repo =>
      widget.repository ?? context.read<AppState>().productRepository;

  Future<void> _loadData() async {
    if (!mounted) return;
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final results = await Future.wait([
        _repo.getCategories(),
        _repo.getProducts(pageSize: 100),
      ]);

      if (!mounted) return;

      final cats = results[0] as List<Map<String, dynamic>>;
      final prods = results[1] as List<Product>;

      setState(() {
        _categories = cats;
        _products = prods;
        _totalProducts = prods.length;
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _errorMessage = CamsoFeedback.sanitizeError(e);
        _isLoading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();

    return Scaffold(
      backgroundColor: const Color(0xFFF2F4F8),
      body: SafeArea(
        child: Column(
          children: [
            // ============================================================
            // HEADER
            // ============================================================
            Container(
              width: double.infinity,
              padding: const EdgeInsets.fromLTRB(28, 20, 20, 20),
              color: const Color(0xFF203F99),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          state.tr('header_products'),
                          style: AppTypography.heading(28).copyWith(
                            color: Colors.white,
                            letterSpacing: 1.5,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          state.tr('prod_subtitle'),
                          style: AppTypography.body(
                            12,
                            color: Colors.white.withValues(alpha: 0.6),
                          ),
                        ),
                      ],
                    ),
                  ),

                  // Search button triggers search tab
                  GestureDetector(
                    onTap: () {
                      state.setTab(2);
                    },
                    child: Container(
                      width: 54,
                      height: 54,
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.15),
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        Icons.search,
                        color: Colors.white,
                        size: 27,
                      ),
                    ),
                  ),
                ],
              ),
            ),

            // ============================================================
            // ORANGE STRIP
            // ============================================================
            Container(
              height: 4,
              width: double.infinity,
              color: const Color(0xFFF5822D),
            ),

            // ============================================================
            // MAIN CONTENT
            // ============================================================
            Expanded(
              child: RefreshIndicator(
                color: const Color(0xFF203F99),
                onRefresh: _loadData,
                child: SingleChildScrollView(
                  physics: const AlwaysScrollableScrollPhysics(
                    parent: ClampingScrollPhysics(),
                  ),
                  padding: const EdgeInsets.fromLTRB(20, 28, 20, 30),
                  child: Column(
                    children: [
                      // STATISTICS
                      Row(
                        children: [
                          Expanded(
                            child: _statCard(
                              value: _isLoading ? '...' : '$_totalProducts',
                              label: 'Total Products',
                            ),
                          ),
                          const SizedBox(width: 16),
                          Expanded(
                            child: _statCard(
                              value: _isLoading ? '...' : '${_categories.length}',
                              label: 'Categories',
                            ),
                          ),
                        ],
                      ),

                      const SizedBox(height: 32),

                      // CONDITIONAL STATE BODY
                      if (_isLoading) ...[
                        _buildLoadingState(),
                      ] else if (_errorMessage != null) ...[
                        _buildErrorState(),
                      ] else if (_categories.isEmpty) ...[
                        _buildEmptyState(),
                      ] else ...[
                        // QUICK BROWSE: ALL / TIRES / TRACKS
                        _buildRangeQuickBrowse(context),
                        const SizedBox(height: 20),

                        // CATEGORY LIST
                        Column(
                          children: List.generate(
                            _categories.length,
                            (index) {
                              final category = _categories[index];
                              return Padding(
                                padding: EdgeInsets.only(
                                  bottom: index == _categories.length - 1 ? 0 : 14,
                                ),
                                child: _categoryCard(context, category),
                              );
                            },
                          ),
                        ),
                      ],

                      const SizedBox(height: 28),
                      _buildDiscoveryToolsSection(context),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildRangeQuickBrowse(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: _quickRangeButton(
            context,
            label: 'All Products',
            icon: Icons.apps_outlined,
            onTap: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => ProductListingScreen(
                    categoryId: 'all',
                    categoryName: 'All Products',
                    repository: widget.repository,
                    initialQuickFilter: 'All',
                  ),
                ),
              );
            },
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: _quickRangeButton(
            context,
            label: 'Tires',
            icon: Icons.tire_repair_outlined,
            onTap: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => ProductListingScreen(
                    categoryId: 'all',
                    categoryName: 'Compact Construction Tires',
                    repository: widget.repository,
                    initialQuickFilter: 'Tires',
                  ),
                ),
              );
            },
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: _quickRangeButton(
            context,
            label: 'Tracks',
            icon: Icons.linear_scale_outlined,
            onTap: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => ProductListingScreen(
                    categoryId: 'all',
                    categoryName: 'Tracks',
                    repository: widget.repository,
                    initialQuickFilter: 'Tracks',
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _quickRangeButton(
    BuildContext context, {
    required String label,
    required IconData icon,
    required VoidCallback onTap,
  }) {
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: AppColors.border),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, size: 16, color: AppColors.blue),
              const SizedBox(width: 6),
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.body(
                    12,
                    color: AppColors.blue,
                    weight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildDiscoveryToolsSection(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Align(
          alignment: Alignment.centerLeft,
          child: Text(
            'PRODUCT DISCOVERY & SELECTORS',
            style: AppTypography.heading(18, color: AppColors.blue),
          ),
        ),
        const SizedBox(height: 12),
        _selectorTile(
          context,
          title: 'Product Selector',
          subtitle: 'Step-by-step tire & track finder by equipment and application',
          icon: Icons.manage_search_outlined,
          accent: AppColors.blue,
          onTap: () {
            Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => ProductSelectorScreen(
                  repository: widget.repository,
                ),
              ),
            );
          },
        ),
        const SizedBox(height: 10),
        _selectorTile(
          context,
          title: 'Reverse Track Selector',
          subtitle: 'Find replacement tracks by equipment, size, or track dimensions',
          icon: Icons.swap_horiz_outlined,
          accent: AppColors.orange,
          onTap: () {
            Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => ReverseTrackSelectorScreen(
                  repository: widget.repository,
                ),
              ),
            );
          },
        ),
        const SizedBox(height: 10),
        _selectorTile(
          context,
          title: 'Rubber Pad Selector',
          subtitle: 'Identify compatible rubber pads by machine and shoe attributes',
          icon: Icons.layers_outlined,
          accent: AppColors.navy,
          onTap: () {
            Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => RubberPadSelectorScreen(
                  repository: widget.repository,
                ),
              ),
            );
          },
        ),
      ],
    );
  }

  Widget _selectorTile(
    BuildContext context, {
    required String title,
    required String subtitle,
    required IconData icon,
    required Color accent,
    required VoidCallback onTap,
  }) {
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: AppColors.border),
          ),
          child: Row(
            children: [
              Container(
                width: 46,
                height: 46,
                decoration: BoxDecoration(
                  color: accent.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(icon, color: accent, size: 24),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: AppTypography.body(
                        14,
                        color: AppColors.text,
                        weight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      subtitle,
                      style: AppTypography.body(12, color: AppColors.body),
                    ),
                  ],
                ),
              ),
              const Icon(Icons.chevron_right, color: AppColors.muted),
            ],
          ),
        ),
      ),
    );
  }

  // ======================================================================
  // LOADING STATE
  // ======================================================================

  Widget _buildLoadingState() {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 48),
      alignment: Alignment.center,
      child: Column(
        children: [
          const SizedBox(
            width: 32,
            height: 32,
            child: CircularProgressIndicator(
              strokeWidth: 3,
              color: Color(0xFF203F99),
            ),
          ),
          const SizedBox(height: 16),
          Text(
            'Loading categories...',
            style: AppTypography.body(
              13,
              color: const Color(0xFF6B7280),
              weight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }

  // ======================================================================
  // ERROR STATE
  // ======================================================================

  Widget _buildErrorState() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        children: [
          Container(
            width: 56,
            height: 56,
            decoration: BoxDecoration(
              color: const Color(0xFFFEF2F2),
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.cloud_off_outlined,
              color: Color(0xFFDC2626),
              size: 28,
            ),
          ),
          const SizedBox(height: 14),
          Text(
            'Unable to Load Catalogue',
            style: AppTypography.heading(18).copyWith(
              color: const Color(0xFF1F2937),
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            _errorMessage ?? 'A network or server error occurred.',
            textAlign: TextAlign.center,
            style: AppTypography.body(
              13,
              color: const Color(0xFF6B7280),
            ),
          ),
          const SizedBox(height: 20),
          ElevatedButton.icon(
            onPressed: _loadData,
            icon: const Icon(Icons.refresh, size: 18),
            label: const Text('Retry'),
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF203F99),
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
              elevation: 0,
            ),
          ),
        ],
      ),
    );
  }

  // ======================================================================
  // EMPTY STATE
  // ======================================================================

  Widget _buildEmptyState() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(28),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        children: [
          const Icon(
            Icons.inventory_2_outlined,
            color: Color(0xFF9CA3AF),
            size: 40,
          ),
          const SizedBox(height: 12),
          Text(
            'No Categories Available',
            style: AppTypography.heading(17).copyWith(
              color: const Color(0xFF1F2937),
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'Check back soon or pull down to refresh.',
            textAlign: TextAlign.center,
            style: AppTypography.body(
              13,
              color: const Color(0xFF9CA3AF),
            ),
          ),
        ],
      ),
    );
  }

  // ======================================================================
  // STAT CARD
  // ======================================================================

  Widget _statCard({
    required String value,
    required String label,
  }) {
    return Container(
      height: 123,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: AppColors.border,
        ),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(
            value,
            style: AppTypography.heading(30).copyWith(
              color: const Color(0xFF203F99),
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            label,
            style: AppTypography.body(
              11,
              color: const Color(0xFF9CA3AF),
              weight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }

  // ======================================================================
  // CATEGORY CARD
  // ======================================================================

  Widget _categoryCard(
    BuildContext context,
    Map<String, dynamic> category,
  ) {
    final catId = category['id']?.toString().isNotEmpty == true
        ? category['id'].toString()
        : category['slug']?.toString() ?? '';
    final catSlug = category['slug']?.toString() ?? '';
    final catName = category['name']?.toString() ?? 'Category';
    final imageUrl = category['image']?.toString() ??
        category['icon_url']?.toString() ??
        '';
    final hasNetworkImage =
        imageUrl.startsWith('http://') || imageUrl.startsWith('https://');

    final matchingProducts = _products.where((p) {
      return p.category == catId ||
          (catSlug.isNotEmpty && p.category == catSlug) ||
          p.categoryName.toLowerCase() == catName.toLowerCase();
    }).toList();

    final count = category['count'] ??
        (matchingProducts.isNotEmpty ? matchingProducts.length : null);
    final hasNew = category['is_new'] == true ||
        matchingProducts.any((p) => p.isNew);

    return GestureDetector(
      onTap: () {
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => ProductListingScreen(
              categoryId: catId,
              categoryName: catName,
              repository: widget.repository,
            ),
          ),
        );
      },
      child: Container(
        height: 88,
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: AppColors.border,
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: Row(
          children: [
            // IMAGE
            SizedBox(
              width: 108,
              height: 88,
              child: hasNetworkImage
                  ? Image.network(
                      imageUrl,
                      fit: BoxFit.cover,
                      errorBuilder: (_, __, ___) {
                        return Container(
                          color: const Color(0xFFF2F4F8),
                          child: const Icon(
                            Icons.image_outlined,
                            color: Color(0xFF9CA3AF),
                          ),
                        );
                      },
                    )
                  : Container(
                      color: const Color(0xFFF2F4F8),
                      child: const Icon(
                        Icons.category_outlined,
                        color: Color(0xFF9CA3AF),
                      ),
                    ),
            ),

            // CATEGORY INFORMATION
            Expanded(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 14, 0),
                child: Row(
                  children: [
                    // NAME + COUNT
                    Expanded(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            catName,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: AppTypography.heading(17).copyWith(
                              color: const Color(0xFF203F99),
                              fontWeight: FontWeight.w700,
                              height: 1.05,
                            ),
                          ),
                          const SizedBox(height: 5),
                          Text(
                            count != null
                                ? '$count products'
                                : 'Explore range',
                            style: AppTypography.body(
                              12,
                              color: const Color(0xFF9CA3AF),
                            ),
                          ),
                        ],
                      ),
                    ),

                    // NEW BADGE
                    if (hasNew) ...[
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 5,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xFFF5822D),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: const Text(
                          'NEW',
                          style: TextStyle(
                            color: Colors.white,
                            fontFamily: 'Inter',
                            fontSize: 10,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                    ],

                    // CHEVRON
                    const Icon(
                      Icons.chevron_right,
                      size: 22,
                      color: Color(0xFF9CA3AF),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}