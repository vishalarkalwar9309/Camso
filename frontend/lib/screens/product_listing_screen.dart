import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../components/product_card.dart';
import '../core/utils/ui_feedback.dart';
import '../models/product.dart';
import '../repositories/product_repository.dart';
import '../state/app_state.dart';
import '../theme/colors.dart';
import '../theme/typography.dart';

class ProductListingScreen extends StatefulWidget {
  final String categoryId;
  final String? categoryName;
  final ProductRepository? repository;
  final String? initialQuickFilter;
  final Map<String, Set<String>>? initialAttributeFilters;

  const ProductListingScreen({
    super.key,
    required this.categoryId,
    this.categoryName,
    this.repository,
    this.initialQuickFilter,
    this.initialAttributeFilters,
  });

  @override
  State<ProductListingScreen> createState() => _ProductListingScreenState();
}

class _ProductListingScreenState extends State<ProductListingScreen> {
  // ============================================================
  // STATE
  // ============================================================

  late String _activeCategoryId;
  List<Product> _products = [];
  List<Map<String, dynamic>> _categories = [];
  Map<String, List<String>> _backendFilterOptions = {};
  bool _isLoading = true;
  String? _errorMessage;
  String _categoryTitle = '';

  int selectedFilter = 0;
  String selectedSort = 'Relevance';
  bool gridView = true;
  late Map<String, Set<String>> _selectedAttributes;

  final List<String> filters = [
    'All',
    'New',
    'Featured',
    'Tires',
    'Tracks',
  ];

  final List<String> sortOptions = [
    'Relevance',
    'Name A–Z',
    'Newest First',
    'Rating',
  ];

  @override
  void initState() {
    super.initState();
    _activeCategoryId = widget.categoryId;
    _categoryTitle = widget.categoryName ?? '';
    if (widget.initialQuickFilter != null) {
      final idx = filters.indexWhere(
        (f) => f.toLowerCase() == widget.initialQuickFilter!.toLowerCase(),
      );
      if (idx != -1) {
        selectedFilter = idx;
      }
    }
    _selectedAttributes = {
      if (widget.initialAttributeFilters != null)
        for (final entry in widget.initialAttributeFilters!.entries)
          entry.key: Set<String>.from(entry.value),
    };
    _loadInitialData();
  }

  ProductRepository get _repo =>
      widget.repository ?? context.read<AppState>().productRepository;

  Future<void> _loadInitialData() async {
    await Future.wait([
      _fetchProducts(),
      _fetchCategoriesNonBlocking(),
      _fetchCategoryFiltersNonBlocking(_activeCategoryId),
    ]);
  }

  Future<void> _fetchCategoriesNonBlocking() async {
    try {
      final cats = await _repo.getCategories();
      if (!mounted) return;
      setState(() {
        _categories = cats;
        if (_categoryTitle.isEmpty && _activeCategoryId != 'all') {
          final match = cats.firstWhere(
            (c) =>
                c['id'] == _activeCategoryId || c['slug'] == _activeCategoryId,
            orElse: () => <String, dynamic>{},
          );
          if (match.isNotEmpty && match['name'] != null) {
            _categoryTitle = match['name'].toString();
          }
        }
      });
    } catch (_) {
      // Categories switcher is optional if /categories is not reachable.
    }
  }

  Future<void> _fetchCategoryFiltersNonBlocking(String categoryId) async {
    if (categoryId.isEmpty || categoryId == 'all') {
      if (mounted) {
        setState(() => _backendFilterOptions = {});
      }
      return;
    }

    try {
      final raw = await _repo.getCategoryFilters(categoryId);
      if (!mounted) return;
      final parsed = <String, List<String>>{};
      for (final item in raw) {
        final key = (item['key'] ?? item['spec_key'])?.toString().trim() ?? '';
        if (key.isEmpty) continue;
        final values = <String>{};
        if (item['values'] is List) {
          for (final v in (item['values'] as List)) {
            final s = v.toString().trim();
            if (s.isNotEmpty && s.toUpperCase() != 'N/A') values.add(s);
          }
        } else if (item['spec_value'] != null) {
          final s = item['spec_value'].toString().trim();
          if (s.isNotEmpty && s.toUpperCase() != 'N/A') values.add(s);
        }
        if (values.isNotEmpty) {
          parsed[key] = values.toList()..sort();
        }
      }
      setState(() {
        _backendFilterOptions = parsed;
      });
    } catch (_) {
      // Fall back cleanly to attributes present on fetched products.
    }
  }

  Future<void> _fetchProducts() async {
    if (!mounted) return;
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final prods = await _repo.getProducts(
        categoryId: _activeCategoryId,
        pageSize: 100,
      );

      String title = _categoryTitle;
      if (_activeCategoryId == 'all' && title.isEmpty) {
        title = 'All Products';
      }
      if (title.isEmpty && prods.isNotEmpty) {
        title = prods.first.categoryName;
      }
      if (title.isEmpty) {
        try {
          final cats = _categories.isNotEmpty
              ? _categories
              : await _repo.getCategories();
          final match = cats.firstWhere(
            (c) =>
                c['id'] == _activeCategoryId || c['slug'] == _activeCategoryId,
            orElse: () => <String, dynamic>{},
          );
          if (match.isNotEmpty && match['name'] != null) {
            title = match['name'].toString();
          }
        } catch (_) {}
      }
      if (title.isEmpty) {
        title = 'Products';
      }

      if (!mounted) return;
      setState(() {
        _products = prods;
        _categoryTitle = title;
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

  Future<void> _selectCategory(String categoryId, String title) async {
    if (categoryId == _activeCategoryId) return;
    setState(() {
      _activeCategoryId = categoryId;
      _categoryTitle = title;
      _selectedAttributes.clear();
    });
    await Future.wait([
      _fetchProducts(),
      _fetchCategoryFiltersNonBlocking(categoryId),
    ]);
  }

  Map<String, List<String>> _buildAvailableAttributeFilters() {
    final map = <String, Set<String>>{};

    void addValue(String key, String value) {
      final trimmed = value.trim();
      if (trimmed.isEmpty ||
          trimmed.toUpperCase() == 'N/A' ||
          trimmed == 'Standard') {
        return;
      }
      map.putIfAbsent(key, () => <String>{}).add(trimmed);
    }

    _backendFilterOptions.forEach((key, values) {
      for (final v in values) {
        addValue(key, v);
      }
    });

    for (final p in _products) {
      if (p.isDiscontinued) continue;
      addValue('Size', p.size);
      addValue('Ply Rating', p.plyRating);
      addValue('Tread Depth', p.treadDepth);
      addValue('Load Index', p.loadIndex);

      p.specifications.forEach((key, value) {
        addValue(key, value);
      });

      for (final app in p.applications) {
        addValue('Application', app);
      }
      for (final eq in p.compatibleEquipment) {
        addValue('Compatible Equipment', eq);
      }
    }

    // Only keep groups that actually have selectable options.
    final result = <String, List<String>>{};
    map.forEach((key, values) {
      if (values.isNotEmpty) {
        final sorted = values.toList()..sort();
        result[key] = sorted;
      }
    });
    return result;
  }

  bool _matchesAttributeFilters(Product p) {
    if (_selectedAttributes.isEmpty) return true;

    for (final entry in _selectedAttributes.entries) {
      final key = entry.key;
      final selectedValues = entry.value;
      if (selectedValues.isEmpty) continue;

      bool matched = false;
      if (key == 'Application') {
        matched = p.applications.any((a) => selectedValues.contains(a.trim()));
      } else if (key == 'Compatible Equipment') {
        matched = p.compatibleEquipment
            .any((e) => selectedValues.contains(e.trim()));
      } else if (key == 'Size') {
        matched = selectedValues.contains(p.size.trim()) ||
            selectedValues.contains(p.specifications['Size']?.trim());
      } else if (key == 'Ply Rating') {
        matched = selectedValues.contains(p.plyRating.trim()) ||
            selectedValues.contains(p.specifications['Ply Rating']?.trim());
      } else if (key == 'Tread Depth') {
        matched = selectedValues.contains(p.treadDepth.trim()) ||
            selectedValues.contains(p.specifications['Tread Depth']?.trim());
      } else if (key == 'Load Index') {
        matched = selectedValues.contains(p.loadIndex.trim()) ||
            selectedValues.contains(p.specifications['Load Index']?.trim());
      } else {
        final specVal = p.specifications[key]?.trim();
        matched = specVal != null && selectedValues.contains(specVal);
      }

      if (!matched) return false;
    }

    return true;
  }

  int get _activeAttributeCount =>
      _selectedAttributes.values.fold<int>(0, (sum, set) => sum + set.length);

  bool get _hasAnyFilter => selectedFilter != 0 || _activeAttributeCount > 0;

  void _resetAllFilters() {
    setState(() {
      selectedFilter = 0;
      _selectedAttributes.clear();
    });
  }

  // ============================================================
  // BUILD
  // ============================================================

  @override
  Widget build(BuildContext context) {
    // Apply selected filter
    List<Product> filtered =
        _products.where((p) => !p.isDiscontinued).toList();

    switch (filters[selectedFilter]) {
      case 'New':
        filtered = filtered.where((p) => p.isNew).toList();
        break;

      case 'Featured':
        filtered = filtered.where((p) => p.isFeatured).toList();
        break;

      case 'Tires':
        filtered = filtered.where((p) => p.isTireProduct).toList();
        break;

      case 'Tracks':
        filtered = filtered.where((p) => p.isTrackProduct).toList();
        break;

      case 'All':
      default:
        break;
    }

    filtered = filtered.where(_matchesAttributeFilters).toList();

    // Apply sorting
    switch (selectedSort) {
      case 'Name A–Z':
        filtered.sort((a, b) => a.name.compareTo(b.name));
        break;

      case 'Newest First':
        filtered.sort(
          (a, b) => (b.isNew ? 1 : 0).compareTo(a.isNew ? 1 : 0),
        );
        break;

      case 'Rating':
        filtered.sort((a, b) => b.rating.compareTo(a.rating));
        break;

      case 'Relevance':
      default:
        break;
    }

    final availableAttributes = _buildAvailableAttributeFilters();

    return Scaffold(
      backgroundColor: const Color(0xFFF2F4F8),
      body: SafeArea(
        child: Column(
          children: [
            // ========================================================
            // HEADER
            // ========================================================
            Container(
              width: double.infinity,
              color: const Color(0xFF203F99),
              padding: const EdgeInsets.fromLTRB(22, 18, 20, 14),
              child: Row(
                children: [
                  // BACK BUTTON
                  GestureDetector(
                    onTap: () {
                      Navigator.pop(context);
                    },
                    child: Container(
                      width: 54,
                      height: 54,
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.14),
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        Icons.chevron_left,
                        color: Colors.white,
                        size: 30,
                      ),
                    ),
                  ),

                  const SizedBox(width: 18),

                  // TITLE + COUNT
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _categoryTitle.isNotEmpty
                              ? _categoryTitle
                              : 'Catalogue',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppTypography.heading(24).copyWith(
                            color: Colors.white,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 0.2,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          _isLoading
                              ? 'Loading...'
                              : '${filtered.length} products',
                          style: AppTypography.body(
                            12,
                            color: Colors.white.withValues(alpha: 0.65),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),

            // ========================================================
            // CATEGORY SWITCHER (Feature B)
            // ========================================================
            if (_categories.isNotEmpty)
              Container(
                width: double.infinity,
                color: const Color(0xFF162B6E),
                padding: const EdgeInsets.fromLTRB(22, 8, 12, 8),
                child: SizedBox(
                  height: 34,
                  child: ListView(
                    scrollDirection: Axis.horizontal,
                    physics: const ClampingScrollPhysics(),
                    children: [
                      _categoryNavChip(
                        id: 'all',
                        name: 'All Categories',
                        selected: _activeCategoryId == 'all',
                        onTap: () => _selectCategory('all', 'All Products'),
                      ),
                      const SizedBox(width: 8),
                      ..._categories.map((cat) {
                        final id = cat['id']?.toString().isNotEmpty == true
                            ? cat['id'].toString()
                            : cat['slug']?.toString() ?? '';
                        final slug = cat['slug']?.toString() ?? '';
                        final name = cat['name']?.toString() ?? 'Category';
                        final isSelected = _activeCategoryId == id ||
                            (slug.isNotEmpty && _activeCategoryId == slug);
                        return Padding(
                          padding: const EdgeInsets.only(right: 8),
                          child: _categoryNavChip(
                            id: id,
                            name: name,
                            selected: isSelected,
                            onTap: () => _selectCategory(id, name),
                          ),
                        );
                      }),
                    ],
                  ),
                ),
              ),

            // ========================================================
            // QUICK FILTER CHIPS
            // ========================================================
            Container(
              width: double.infinity,
              color: const Color(0xFF203F99),
              padding: const EdgeInsets.fromLTRB(22, 6, 12, 16),
              child: SizedBox(
                height: 40,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  physics: const ClampingScrollPhysics(),
                  itemCount: filters.length,
                  separatorBuilder: (_, __) => const SizedBox(width: 10),
                  itemBuilder: (context, index) {
                    final selected = selectedFilter == index;
                    return GestureDetector(
                      onTap: () {
                        setState(() {
                          selectedFilter = index;
                        });
                      },
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 20),
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: selected
                              ? const Color(0xFFF5822D)
                              : Colors.white.withValues(alpha: 0.15),
                          borderRadius: BorderRadius.circular(22),
                        ),
                        child: Text(
                          filters[index],
                          style: AppTypography.body(
                            13,
                            color: Colors.white,
                            weight: FontWeight.w700,
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
            ),

            // ========================================================
            // ORANGE DIVIDER
            // ========================================================
            Container(
              height: 3,
              width: double.infinity,
              color: const Color(0xFFF5822D),
            ),

            // ========================================================
            // SORT + FILTER + VIEW BAR
            // ========================================================
            Container(
              height: 60,
              width: double.infinity,
              color: Colors.white,
              padding: const EdgeInsets.symmetric(horizontal: 18),
              child: Row(
                children: [
                  // SORT BUTTON
                  Flexible(
                    child: GestureDetector(
                      onTap: () => _showSortMenu(context),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(
                            Icons.sort,
                            size: 20,
                            color: Color(0xFF333333),
                          ),
                          const SizedBox(width: 6),
                          Flexible(
                            child: Text(
                              'Sort: $selectedSort',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppTypography.body(
                                13,
                                color: const Color(0xFF333333),
                                weight: FontWeight.w500,
                              ),
                            ),
                          ),
                          const SizedBox(width: 2),
                          const Icon(
                            Icons.keyboard_arrow_down,
                            size: 18,
                            color: Color(0xFF333333),
                          ),
                        ],
                      ),
                    ),
                  ),

                  const SizedBox(width: 8),

                  // ATTRIBUTE FILTERS BUTTON (Feature D)
                  if (availableAttributes.isNotEmpty)
                    InkWell(
                      onTap: () => _showFilterSheet(context, availableAttributes),
                      borderRadius: BorderRadius.circular(10),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 7,
                        ),
                        decoration: BoxDecoration(
                          color: _activeAttributeCount > 0
                              ? AppColors.lightBlue
                              : const Color(0xFFF2F4F8),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            color: _activeAttributeCount > 0
                                ? AppColors.blue
                                : Colors.transparent,
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.tune,
                              size: 16,
                              color: _activeAttributeCount > 0
                                  ? AppColors.blue
                                  : const Color(0xFF333333),
                            ),
                            const SizedBox(width: 5),
                            Text(
                              _activeAttributeCount > 0
                                  ? 'Filters ($_activeAttributeCount)'
                                  : 'Filters',
                              style: AppTypography.body(
                                12,
                                color: _activeAttributeCount > 0
                                    ? AppColors.blue
                                    : const Color(0xFF333333),
                                weight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),

                  const Spacer(),

                  // RESULTS
                  Text(
                    _isLoading ? '...' : '${filtered.length} results',
                    style: AppTypography.body(
                      12,
                      color: const Color(0xFF9CA3AF),
                    ),
                  ),

                  const SizedBox(width: 10),

                  // GRID / LIST TOGGLE
                  GestureDetector(
                    onTap: () {
                      setState(() {
                        gridView = !gridView;
                      });
                    },
                    child: Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        color: const Color(0xFFF2F4F8),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Icon(
                        gridView ? Icons.grid_view : Icons.view_list,
                        size: 20,
                        color: const Color(0xFF333333),
                      ),
                    ),
                  ),
                ],
              ),
            ),

            // ========================================================
            // ACTIVE ATTRIBUTE FILTER CHIPS
            // ========================================================
            if (_activeAttributeCount > 0)
              Container(
                width: double.infinity,
                color: Colors.white,
                padding: const EdgeInsets.fromLTRB(18, 0, 18, 12),
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      for (final entry in _selectedAttributes.entries)
                        for (final val in entry.value)
                          Padding(
                            padding: const EdgeInsets.only(right: 8),
                            child: InputChip(
                              label: Text('${entry.key}: $val'),
                              labelStyle: AppTypography.body(
                                11,
                                color: AppColors.blue,
                                weight: FontWeight.w600,
                              ),
                              backgroundColor: AppColors.lightBlue,
                              deleteIconColor: AppColors.blue,
                              side: const BorderSide(color: AppColors.blue),
                              onDeleted: () {
                                setState(() {
                                  _selectedAttributes[entry.key]?.remove(val);
                                  if (_selectedAttributes[entry.key]?.isEmpty ??
                                      false) {
                                    _selectedAttributes.remove(entry.key);
                                  }
                                });
                              },
                            ),
                          ),
                      TextButton(
                        onPressed: _resetAllFilters,
                        child: Text(
                          'Clear all',
                          style: AppTypography.body(
                            12,
                            color: AppColors.orange,
                            weight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),

            // ========================================================
            // PRODUCTS LIST / GRID / STATES
            // ========================================================
            Expanded(
              child: _isLoading
                  ? _buildLoadingState()
                  : _errorMessage != null
                      ? _buildErrorState()
                      : filtered.isEmpty
                          ? _buildEmptyState()
                          : RefreshIndicator(
                              color: const Color(0xFF203F99),
                              onRefresh: _fetchProducts,
                              child: gridView
                                  ? _buildGrid(filtered)
                                  : _buildList(filtered),
                            ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _categoryNavChip({
    required String id,
    required String name,
    required bool selected,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: selected ? Colors.white : Colors.white.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(18),
        ),
        child: Text(
          name,
          style: AppTypography.body(
            12,
            color: selected ? AppColors.blue : Colors.white,
            weight: selected ? FontWeight.w700 : FontWeight.w500,
          ),
        ),
      ),
    );
  }

  // ================================================================
  // LOADING STATE
  // ================================================================

  Widget _buildLoadingState() {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const SizedBox(
            width: 36,
            height: 36,
            child: CircularProgressIndicator(
              strokeWidth: 3,
              color: Color(0xFF203F99),
            ),
          ),
          const SizedBox(height: 16),
          Text(
            'Fetching products...',
            style: AppTypography.body(
              14,
              color: const Color(0xFF6B7280),
              weight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }

  // ================================================================
  // ERROR STATE
  // ================================================================

  Widget _buildErrorState() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Container(
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: const Color(0xFFE5E7EB)),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 56,
                height: 56,
                decoration: const BoxDecoration(
                  color: Color(0xFFFEF2F2),
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.cloud_off_outlined,
                  color: Color(0xFFDC2626),
                  size: 28,
                ),
              ),
              const SizedBox(height: 16),
              Text(
                'Failed to load products',
                style: AppTypography.heading(18).copyWith(
                  color: const Color(0xFF1F2937),
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                _errorMessage ?? 'Unable to connect to product server.',
                textAlign: TextAlign.center,
                style: AppTypography.body(
                  13,
                  color: const Color(0xFF6B7280),
                ),
              ),
              const SizedBox(height: 20),
              ElevatedButton.icon(
                onPressed: _fetchProducts,
                icon: const Icon(Icons.refresh, size: 18),
                label: const Text('Try Again'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF203F99),
                  foregroundColor: Colors.white,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  elevation: 0,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ================================================================
  // EMPTY STATE
  // ================================================================

  Widget _buildEmptyState() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(30),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 64,
              height: 64,
              decoration: const BoxDecoration(
                color: Color(0xFFEEF1FA),
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.search,
                size: 30,
                color: Color(0xFF203F99),
              ),
            ),
            const SizedBox(height: 16),
            Text(
              'No products found',
              style: AppTypography.body(
                15,
                color: const Color(0xFF333333),
                weight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              _hasAnyFilter
                  ? 'No items match the selected category or filters.\nTry clearing or changing your filters.'
                  : 'There are currently no products available in this category.',
              textAlign: TextAlign.center,
              style: AppTypography.body(
                13,
                color: const Color(0xFF9CA3AF),
              ),
            ),
            const SizedBox(height: 18),
            if (_hasAnyFilter)
              OutlinedButton(
                onPressed: _resetAllFilters,
                style: OutlinedButton.styleFrom(
                  foregroundColor: const Color(0xFF203F99),
                  side: const BorderSide(color: Color(0xFF203F99)),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
                child: const Text('Reset Filters'),
              ),
          ],
        ),
      ),
    );
  }

  // ================================================================
  // GRID
  // ================================================================

  Widget _buildGrid(List<Product> filtered) {
    return GridView.builder(
      padding: const EdgeInsets.fromLTRB(22, 24, 22, 30),
      physics: const AlwaysScrollableScrollPhysics(
        parent: ClampingScrollPhysics(),
      ),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2,
        crossAxisSpacing: 14,
        mainAxisSpacing: 16,
        mainAxisExtent: 232,
      ),
      itemCount: filtered.length,
      itemBuilder: (context, index) {
        return ProductCard(
          product: filtered[index],
          expandWidth: true,
        );
      },
    );
  }

  // ================================================================
  // LIST
  // ================================================================

  Widget _buildList(List<Product> filtered) {
    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(22, 24, 22, 30),
      physics: const AlwaysScrollableScrollPhysics(
        parent: ClampingScrollPhysics(),
      ),
      itemCount: filtered.length,
      separatorBuilder: (_, __) => const SizedBox(height: 12),
      itemBuilder: (context, index) {
        return ProductCard(
          product: filtered[index],
          compact: true,
        );
      },
    );
  }

  // ================================================================
  // ATTRIBUTE FILTER BOTTOM SHEET
  // ================================================================

  void _showFilterSheet(
    BuildContext context,
    Map<String, List<String>> availableAttributes,
  ) {
    final draft = <String, Set<String>>{
      for (final entry in _selectedAttributes.entries)
        entry.key: Set<String>.from(entry.value),
    };

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (sheetContext) {
        return StatefulBuilder(
          builder: (sheetContext, setSheetState) {
            final entries = availableAttributes.entries.toList();
            return DraggableScrollableSheet(
              expand: false,
              initialChildSize: 0.65,
              maxChildSize: 0.9,
              minChildSize: 0.4,
              builder: (_, scrollController) {
                return SafeArea(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(22, 20, 22, 16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Text(
                              'Filter Products',
                              style: AppTypography.heading(21).copyWith(
                                color: AppColors.blue,
                              ),
                            ),
                            const Spacer(),
                            TextButton(
                              onPressed: () {
                                setSheetState(() {
                                  draft.clear();
                                });
                              },
                              child: Text(
                                'Reset',
                                style: AppTypography.body(
                                  13,
                                  color: AppColors.orange,
                                  weight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Expanded(
                          child: ListView.builder(
                            controller: scrollController,
                            itemCount: entries.length,
                            itemBuilder: (_, idx) {
                              final attr = entries[idx];
                              final selectedSet =
                                  draft[attr.key] ?? <String>{};
                              return Padding(
                                padding: const EdgeInsets.only(bottom: 16),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      attr.key,
                                      style: AppTypography.body(
                                        13,
                                        color: AppColors.text,
                                        weight: FontWeight.w700,
                                      ),
                                    ),
                                    const SizedBox(height: 8),
                                    Wrap(
                                      spacing: 8,
                                      runSpacing: 8,
                                      children: attr.value.map((val) {
                                        final isSelected =
                                            selectedSet.contains(val);
                                        return FilterChip(
                                          label: Text(val),
                                          selected: isSelected,
                                          onSelected: (checked) {
                                            setSheetState(() {
                                              final target = draft.putIfAbsent(
                                                attr.key,
                                                () => <String>{},
                                              );
                                              if (checked) {
                                                target.add(val);
                                              } else {
                                                target.remove(val);
                                                if (target.isEmpty) {
                                                  draft.remove(attr.key);
                                                }
                                              }
                                            });
                                          },
                                          selectedColor: AppColors.lightBlue,
                                          backgroundColor: Colors.white,
                                          checkmarkColor: AppColors.blue,
                                          labelStyle: AppTypography.body(
                                            12,
                                            color: isSelected
                                                ? AppColors.blue
                                                : AppColors.body,
                                            weight: isSelected
                                                ? FontWeight.w600
                                                : FontWeight.w400,
                                          ),
                                          side: BorderSide(
                                            color: isSelected
                                                ? AppColors.blue
                                                : AppColors.border,
                                          ),
                                        );
                                      }).toList(),
                                    ),
                                  ],
                                ),
                              );
                            },
                          ),
                        ),
                        const SizedBox(height: 12),
                        SizedBox(
                          width: double.infinity,
                          height: 46,
                          child: ElevatedButton(
                            onPressed: () {
                              setState(() {
                                _selectedAttributes = draft;
                              });
                              Navigator.pop(sheetContext);
                            },
                            style: ElevatedButton.styleFrom(
                              backgroundColor: AppColors.blue,
                              foregroundColor: Colors.white,
                              elevation: 0,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                            ),
                            child: Text(
                              'Apply Filters',
                              style: AppTypography.body(
                                14,
                                color: Colors.white,
                                weight: FontWeight.w600,
                              ),
                            ),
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
      },
    );
  }

  // ================================================================
  // SORT BOTTOM SHEET
  // ================================================================

  void _showSortMenu(BuildContext context) {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(22),
        ),
      ),
      builder: (sheetContext) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(22, 22, 22, 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Sort Products',
                  style: AppTypography.heading(21).copyWith(
                    color: const Color(0xFF203F99),
                  ),
                ),
                const SizedBox(height: 12),
                ...sortOptions.map(
                  (option) {
                    final selected = selectedSort == option;
                    return InkWell(
                      onTap: () {
                        setState(() {
                          selectedSort = option;
                        });
                        Navigator.pop(sheetContext);
                      },
                      child: Container(
                        width: double.infinity,
                        padding: const EdgeInsets.symmetric(
                          vertical: 14,
                          horizontal: 12,
                        ),
                        decoration: BoxDecoration(
                          color: selected
                              ? const Color(0xFFEEF1FA)
                              : Colors.transparent,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: Text(
                                option,
                                style: AppTypography.body(
                                  14,
                                  color: selected
                                      ? const Color(0xFF203F99)
                                      : const Color(0xFF333333),
                                  weight: FontWeight.w500,
                                ),
                              ),
                            ),
                            if (selected)
                              const Icon(
                                Icons.check,
                                size: 19,
                                color: Color(0xFF203F99),
                              ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
