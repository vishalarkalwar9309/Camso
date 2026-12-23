import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../components/document_card.dart';
import '../components/product_card.dart';
import '../core/utils/ui_feedback.dart';
import '../data/mock_data.dart';
import '../models/product.dart';
import '../state/app_state.dart';
import '../theme/colors.dart';
import '../theme/typography.dart';
import 'login_screen.dart';
import 'products_screen.dart';
import 'testimonial_detail_screen.dart';

class BookmarksScreen extends StatefulWidget {
  const BookmarksScreen({super.key});

  @override
  State<BookmarksScreen> createState() => _BookmarksScreenState();
}

class _BookmarksScreenState extends State<BookmarksScreen> {
  // 0 = Products, 1 = Documents, 2 = Stories
  int selectedTab = 0;

  String productFilter = 'all';
  String documentFilter = 'all';
  String storyFilter = 'all';

  bool _isLoading = false;
  String? _errorMessage;
  List<Product> _liveBookmarkedProducts = [];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _loadBookmarks();
    });
  }

  Future<void> _loadBookmarks() async {
    final state = context.read<AppState>();
    final isDemo =
        state.session?.accessToken?.startsWith('demo_mode_') == true;
    final hasLiveBackendToken =
        state.loggedIn && !isDemo;

    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final deviceId = state.loggedIn ? null : state.session?.userId;
      final isDemo = state.session?.accessToken?.startsWith('demo_mode_') == true;
      final items = isDemo
          ? const <Product>[]
          : await state.bookmarkRepository.getBookmarkedProducts(
              deviceId: deviceId,
            );
      if (!isDemo && state.loggedIn) {
        final serverIds = await state.bookmarkRepository.getBookmarks(
          isAuthenticated: true,
          deviceId: deviceId,
        );
        if (!mounted) return;
        final validIds = <String>{
          ...items.map((p) => p.id),
          ...serverIds.where(
            (id) =>
                state.getVisibleDocuments().any((d) => d.id == id) ||
                testimonials.any((t) => t.id == id) ||
                state.productItems.any((p) => p.id == id) ||
                products.any((p) => p.id == id),
          ),
        };
        state.replaceBookmarks(validIds);
      } else if (items.isNotEmpty) {
        state.addBookmarkIds(items.map((p) => p.id));
      }
      if (!mounted) return;
      setState(() {
        _liveBookmarkedProducts = items;
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      if (!hasLiveBackendToken) {
        // Guests and offline demo users retain locally bookmarked products
        setState(() {
          _liveBookmarkedProducts = const [];
          _errorMessage = null;
          _isLoading = false;
        });
      } else {
        setState(() {
          _errorMessage = CamsoFeedback.sanitizeError(e);
          _isLoading = false;
        });
      }
    }
  }

  List<Product> _resolveBookmarkedProducts(AppState state) {
    final byId = <String, Product>{};
    for (final p in _liveBookmarkedProducts) {
      if (state.isBookmarked(p.id)) {
        byId[p.id] = p;
      }
    }
    for (final p in state.productItems) {
      if (state.isBookmarked(p.id)) {
        byId.putIfAbsent(p.id, () => p);
      }
    }
    for (final p in products) {
      if (state.isBookmarked(p.id)) {
        byId.putIfAbsent(p.id, () => p);
      }
    }
    return byId.values.toList();
  }

  List<Map<String, String>> _productFilters(AppState state) => [
        {'key': 'all', 'label': state.tr('bm_filter_all')},
        {'key': 'skid-steer', 'label': 'Skid Steer'},
        {'key': 'telehandler', 'label': 'Telehandler'},
        {'key': 'rubber-tracks', 'label': 'Rubber Tracks'},
        {'key': 'steel-tracks', 'label': 'Steel Tracks'},
        {'key': 'backhoe', 'label': 'Backhoe'},
        {'key': 'excavator', 'label': 'Excavator'},
      ];

  List<Map<String, String>> _documentFilters(AppState state) => [
        {'key': 'all', 'label': state.tr('bm_filter_all')},
        {'key': 'brochures', 'label': 'Brochures'},
        {'key': 'manuals', 'label': 'Manuals'},
        {'key': 'maintenance', 'label': 'Maintenance'},
        {'key': 'technical', 'label': 'Technical'},
        {'key': 'warranty', 'label': 'Warranty'},
      ];

  List<Map<String, String>> _storyFilters(AppState state) => [
        {'key': 'all', 'label': state.tr('bm_filter_all')},
        {'key': 'Customer Story', 'label': 'Customer'},
        {'key': 'Product Story', 'label': 'Product'},
        {'key': 'Tutorial', 'label': 'Tutorial'},
        {'key': 'Replacement Story', 'label': 'Replacement'},
      ];

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();

    final bookmarkedProducts = _resolveBookmarkedProducts(state);
    final bookmarkedDocs =
        state.documentItems.where((d) => state.isBookmarked(d.id)).toList();
    final bookmarkedStories =
        testimonials.where((s) => state.isBookmarked(s.id)).toList();

    final filteredProducts = productFilter == 'all'
        ? bookmarkedProducts
        : bookmarkedProducts.where((p) {
            return p.category.toLowerCase() == productFilter.toLowerCase() ||
                p.categoryName
                    .toLowerCase()
                    .contains(productFilter.toLowerCase());
          }).toList();

    final filteredDocs = documentFilter == 'all'
        ? bookmarkedDocs
        : bookmarkedDocs
            .where((d) =>
                d.category.toLowerCase() == documentFilter.toLowerCase())
            .toList();

    final filteredStories = storyFilter == 'all'
        ? bookmarkedStories
        : bookmarkedStories.where((s) => s.type == storyFilter).toList();

    return Scaffold(
      backgroundColor: AppColors.bg,
      appBar: AppBar(
        backgroundColor: AppColors.blue,
        foregroundColor: Colors.white,
        elevation: 0,
        title: Text(
          state.tr('header_bookmarks'),
          style: AppTypography.heading(25).copyWith(
            color: Colors.white,
            fontWeight: FontWeight.w800,
            letterSpacing: 1.1,
          ),
        ),
      ),
      body: Column(
        children: [
          Container(
            height: 52,
            color: Colors.white,
            child: Row(
              children: [
                _mainTab(
                  label: state.tr('bm_tab_products'),
                  count: bookmarkedProducts.length,
                  index: 0,
                ),
                _mainTab(
                  label: state.tr('bm_tab_documents'),
                  count: bookmarkedDocs.length,
                  index: 1,
                ),
                _mainTab(
                  label: state.tr('bm_tab_stories'),
                  count: bookmarkedStories.length,
                  index: 2,
                ),
              ],
            ),
          ),

          if (!state.loggedIn && state.bookmarks.isNotEmpty)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              color: AppColors.lightBlue,
              child: Row(
                children: [
                  const Icon(
                    Icons.sync_outlined,
                    size: 16,
                    color: AppColors.blue,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      state.tr('bm_guest_sync_banner'),
                      style: AppTypography.body(11, color: AppColors.blue),
                    ),
                  ),
                  TextButton(
                    onPressed: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => const LoginScreen(),
                        ),
                      );
                    },
                    child: Text(
                      state.tr('prof_sign_in'),
                      style: AppTypography.body(
                        11,
                        color: AppColors.orange,
                        weight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
            ),

          if (state.bookmarkSyncError != null)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              color: const Color(0xFFFEF3C7),
              child: Text(
                state.bookmarkSyncError!,
                style: AppTypography.body(
                  11,
                  color: const Color(0xFF92400E),
                ),
              ),
            ),

          if (selectedTab == 0 && bookmarkedProducts.isNotEmpty)
            _filterRibbon(
              filters: _productFilters(state),
              active: productFilter,
              onChanged: (value) => setState(() => productFilter = value),
            ),
          if (selectedTab == 1 && bookmarkedDocs.isNotEmpty)
            _filterRibbon(
              filters: _documentFilters(state),
              active: documentFilter,
              onChanged: (value) => setState(() => documentFilter = value),
            ),
          if (selectedTab == 2 && bookmarkedStories.isNotEmpty)
            _filterRibbon(
              filters: _storyFilters(state),
              active: storyFilter,
              onChanged: (value) => setState(() => storyFilter = value),
            ),

          Expanded(
            child: _isLoading
                ? const Center(
                    child: CircularProgressIndicator(color: AppColors.orange),
                  )
                : _errorMessage != null
                    ? Center(
                        child: Padding(
                          padding: const EdgeInsets.all(24),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(
                                Icons.error_outline,
                                size: 48,
                                color: AppColors.textSubtle,
                              ),
                              const SizedBox(height: 12),
                              Text(
                                _errorMessage!,
                                textAlign: TextAlign.center,
                                style: AppTypography.body(
                                  14,
                                  color: AppColors.textSubtle,
                                ),
                              ),
                              const SizedBox(height: 16),
                              ElevatedButton(
                                onPressed: _loadBookmarks,
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: AppColors.blue,
                                ),
                                child: Text(
                                  state.tr('home_retry'),
                                  style: const TextStyle(color: Colors.white),
                                ),
                              ),
                            ],
                          ),
                        ),
                      )
                    : _buildContent(
                        context,
                        state,
                        bookmarkedProducts,
                        bookmarkedDocs,
                        bookmarkedStories,
                        filteredProducts,
                        filteredDocs,
                        filteredStories,
                      ),
          ),
        ],
      ),
    );
  }

  Widget _mainTab({
    required String label,
    required int count,
    required int index,
  }) {
    final selected = selectedTab == index;

    return Expanded(
      child: GestureDetector(
        onTap: () => setState(() => selectedTab = index),
        child: Container(
          alignment: Alignment.center,
          decoration: BoxDecoration(
            border: Border(
              bottom: BorderSide(
                color: selected ? AppColors.blue : Colors.transparent,
                width: 2,
              ),
            ),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                label,
                style: AppTypography.body(
                  11,
                  color: selected ? AppColors.blue : AppColors.muted,
                  weight: FontWeight.w600,
                ),
              ),
              if (count > 0) ...[
                const SizedBox(width: 5),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 6,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: selected ? AppColors.lightBlue : AppColors.bg,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    count.toString(),
                    style: AppTypography.body(
                      9,
                      color: selected ? AppColors.blue : AppColors.muted,
                      weight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _filterRibbon({
    required List<Map<String, String>> filters,
    required String active,
    required Function(String) onChanged,
  }) {
    return Container(
      height: 54,
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(bottom: BorderSide(color: Color(0xFFF2F4F8))),
      ),
      child: ListView.builder(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 9),
        itemCount: filters.length,
        itemBuilder: (context, index) {
          final filter = filters[index];
          final key = filter['key']!;
          final label = filter['label']!;
          final selected = active == key;

          return Padding(
            padding: const EdgeInsets.only(right: 8),
            child: GestureDetector(
              onTap: () => onChanged(key),
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 13,
                  vertical: 7,
                ),
                decoration: BoxDecoration(
                  color: selected ? AppColors.blue : AppColors.bg,
                  borderRadius: BorderRadius.circular(30),
                ),
                child: Text(
                  label,
                  style: AppTypography.body(
                    10,
                    color: selected ? Colors.white : const Color(0xFF555555),
                    weight: FontWeight.w600,
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildContent(
    BuildContext context,
    AppState state,
    List<Product> bookmarkedProducts,
    List bookmarkedDocs,
    List bookmarkedStories,
    List<Product> filteredProducts,
    List filteredDocs,
    List filteredStories,
  ) {
    if (selectedTab == 0) {
      if (bookmarkedProducts.isEmpty) {
        return _emptyState(
          context,
          state,
          message: state.tr('bm_empty_products'),
          subtitle: state.tr('bm_empty_products_sub'),
        );
      }
      if (filteredProducts.isEmpty) {
        return _noMatch(state);
      }
      return ListView(
        padding: const EdgeInsets.all(16),
        children: filteredProducts
            .map(
              (product) => Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: ProductCard(
                  product: product,
                  compact: true,
                ),
              ),
            )
            .toList(),
      );
    }

    if (selectedTab == 1) {
      if (bookmarkedDocs.isEmpty) {
        return _emptyState(
          context,
          state,
          message: state.tr('bm_empty_docs'),
          subtitle: state.tr('bm_empty_docs_sub'),
        );
      }
      if (filteredDocs.isEmpty) {
        return _noMatch(state);
      }
      return ListView(
        padding: const EdgeInsets.all(16),
        children: filteredDocs
            .map(
              (document) => Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: DocumentCard(doc: document),
              ),
            )
            .toList(),
      );
    }

    if (bookmarkedStories.isEmpty) {
      return _emptyState(
        context,
        state,
        message: state.tr('bm_empty_stories'),
        subtitle: state.tr('bm_empty_stories_sub'),
      );
    }
    if (filteredStories.isEmpty) {
      return _noMatch(state);
    }
    return ListView(
      padding: const EdgeInsets.all(16),
      children: filteredStories
          .map(
            (story) => Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: _storyCard(context, story),
            ),
          )
          .toList(),
    );
  }

  Widget _emptyState(
    BuildContext context,
    AppState state, {
    required String message,
    required String subtitle,
  }) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 35),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 56,
              height: 56,
              decoration: const BoxDecoration(
                color: AppColors.lightBlue,
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.bookmark_border,
                size: 26,
                color: AppColors.blue,
              ),
            ),
            const SizedBox(height: 12),
            Text(
              message,
              textAlign: TextAlign.center,
              style: AppTypography.body(
                13,
                color: const Color(0xFF333333),
                weight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 5),
            Text(
              subtitle,
              textAlign: TextAlign.center,
              style: AppTypography.body(11, color: AppColors.muted),
            ),
            const SizedBox(height: 16),
            GestureDetector(
              onTap: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const ProductsScreen()),
                );
              },
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 9,
                ),
                decoration: BoxDecoration(
                  color: AppColors.blue,
                  borderRadius: BorderRadius.circular(9),
                ),
                child: Text(
                  state.tr('bm_browse_products'),
                  style: AppTypography.body(
                    11,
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
  }

  Widget _noMatch(AppState state) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.only(bottom: 50),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 48,
              height: 48,
              decoration: const BoxDecoration(
                color: AppColors.bg,
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.search,
                size: 21,
                color: AppColors.muted,
              ),
            ),
            const SizedBox(height: 12),
            Text(
              state.tr('bm_no_match'),
              style: AppTypography.body(
                13,
                color: const Color(0xFF333333),
                weight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              state.tr('bm_no_match_sub'),
              style: AppTypography.body(11, color: AppColors.muted),
            ),
          ],
        ),
      ),
    );
  }

  Widget _storyCard(BuildContext context, dynamic story) {
    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: () {
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => TestimonialDetailScreen(testimonial: story),
          ),
        );
      },
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: AppColors.border),
        ),
        child: Row(
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(9),
              child: SizedBox(
                width: 56,
                height: 56,
                child: Image.network(
                  story.coverImage,
                  fit: BoxFit.cover,
                  errorBuilder: (_, __, ___) {
                    return Container(
                      color: AppColors.bg,
                      child: const Icon(
                        Icons.image_outlined,
                        color: AppColors.muted,
                      ),
                    );
                  },
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 6,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.orange,
                      borderRadius: BorderRadius.circular(4),
                    ),
                    child: Text(
                      story.type,
                      style: AppTypography.body(
                        9,
                        color: Colors.white,
                        weight: FontWeight.w700,
                      ),
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    story.title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: AppTypography.body(
                      12,
                      color: const Color(0xFF333333),
                      weight: FontWeight.w500,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            const Icon(
              Icons.chevron_right,
              size: 16,
              color: Color(0xFFC8CEDF),
            ),
          ],
        ),
      ),
    );
  }
}
