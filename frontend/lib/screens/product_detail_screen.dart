import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';

import '../core/analytics/analytics_service.dart';
import 'package:url_launcher/url_launcher.dart';

import '../components/document_card.dart';
import '../core/auth/bookmark_guard.dart';
import '../core/utils/ui_feedback.dart';
import '../models/app_role.dart';
import '../models/document.dart';
import '../models/product.dart';
import '../models/product_availability.dart';
import '../repositories/product_repository.dart';
import '../state/app_state.dart';
import '../theme/colors.dart';
import '../theme/typography.dart';
import 'dealer_support_screen.dart';
import 'document_detail_screen.dart';
import 'product_availability_screen.dart';

class ProductDetailScreen extends StatefulWidget {
  final Product product;
  final ProductRepository? repository;

  const ProductDetailScreen({
    super.key,
    required this.product,
    this.repository,
  });

  @override
  State<ProductDetailScreen> createState() => _ProductDetailScreenState();
}

class _ProductDetailScreenState extends State<ProductDetailScreen> {
  int selectedTab = 0;
  int _imageIndex = 0;
  late final PageController _imagePageController;
  late Product _currentProduct;
  bool _isRefreshing = false;
  String? _refreshError;

  ProductAvailability? _availability;
  bool _availabilityLoading = false;
  bool _availabilityAuthRequired = false;
  String? _availabilityError;

  final List<String> tabs = [
    'Overview',
    'Specs',
    'Dimensions',
    'Documents',
  ];

  @override
  void initState() {
    super.initState();
    _currentProduct = widget.product;
    _availability = widget.product.availability;
    _imagePageController = PageController();
    _fetchProductDetail();
    _fetchAvailability();
    AnalyticsService().logProductView(
      productId: _currentProduct.id,
      pid: _currentProduct.pid,
      name: _currentProduct.name,
    );
  }

  @override
  void dispose() {
    _imagePageController.dispose();
    super.dispose();
  }

  ProductRepository get _repo =>
      widget.repository ?? context.read<AppState>().productRepository;

  Future<void> _fetchProductDetail() async {
    final identifier = _currentProduct.id.isNotEmpty
        ? _currentProduct.id
        : _currentProduct.pid;
    if (identifier.isEmpty) return;

    if (!mounted) return;
    setState(() {
      _isRefreshing = true;
      _refreshError = null;
    });

    try {
      final updated = await _repo.getProductById(identifier);
      if (!mounted) return;
      if (updated != null) {
        setState(() {
          _currentProduct = updated;
          if (updated.availability != null) {
            _availability = updated.availability;
          }
          _isRefreshing = false;
        });
      } else {
        setState(() {
          _isRefreshing = false;
        });
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _refreshError = e.toString();
        _isRefreshing = false;
      });
    }
  }

  Future<void> _fetchAvailability() async {
    final identifier = _currentProduct.id.isNotEmpty
        ? _currentProduct.id
        : _currentProduct.pid;
    if (identifier.isEmpty) return;

    if (widget.repository == null) {
      AppState? appState;
      try {
        appState = context.read<AppState>();
      } catch (_) {
        appState = null;
      }
      if (appState != null) {
        final isDemo =
            appState.session?.accessToken?.startsWith('demo_mode_') == true;
        final canQueryAvailability = appState.loggedIn &&
            !isDemo &&
            (appState.role == AppRole.dealer ||
                appState.role == AppRole.distributor ||
                appState.role == AppRole.oemPartner ||
                appState.role == AppRole.employee ||
                appState.role == AppRole.admin);
        if (!canQueryAvailability) {
          if (!mounted) return;
          setState(() {
            _availabilityLoading = false;
            _availabilityAuthRequired = true;
            _availabilityError = null;
          });
          return;
        }
      }
    }

    if (!mounted) return;
    setState(() {
      _availabilityLoading = true;
      _availabilityAuthRequired = false;
      _availabilityError = null;
    });

    try {
      final result = await _repo.getProductAvailability(identifier);
      if (!mounted) return;
      setState(() {
        if (result != null) {
          _availability = result;
        }
        _availabilityLoading = false;
      });
    } on ProductException catch (e) {
      if (!mounted) return;
      setState(() {
        if (e.statusCode == 401 || e.statusCode == 403) {
          _availabilityAuthRequired = true;
          _availabilityError = null;
        } else {
          _availabilityError = CamsoFeedback.sanitizeError(e);
        }
        _availabilityLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _availabilityError = CamsoFeedback.sanitizeError(e);
        _availabilityLoading = false;
      });
    }
  }

  Future<void> _copyPid(String pid) async {
    if (pid.trim().isEmpty) return;
    await Clipboard.setData(ClipboardData(text: pid));
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Copied PID "$pid" to clipboard.'),
        duration: const Duration(seconds: 2),
      ),
    );
  }

  Future<void> _shareProduct(Product product) async {
    final summary = [
      product.name,
      if (product.pid.isNotEmpty) 'PID: ${product.pid}',
      if (product.categoryName.isNotEmpty) 'Category: ${product.categoryName}',
      if (product.size.isNotEmpty && product.size != 'Standard')
        'Size: ${product.size}',
    ].join('\n');
    try {
      final result = await SharePlus.instance.share(
        ShareParams(
          text: summary,
          subject: product.name,
        ),
      );
      if (result.status != ShareResultStatus.unavailable) {
        return;
      }
    } catch (_) {
      // Fall back to clipboard when native share sheet is unavailable.
    }
    await Clipboard.setData(ClipboardData(text: summary));
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Product details copied to clipboard for sharing.'),
        duration: Duration(seconds: 2),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final product = _currentProduct;
    final state = context.watch<AppState>();
    final isBookmarked = state.isBookmarked(product.id);
    final gallery = product.galleryImages;
    final categoryLabel = product.categoryName.isNotEmpty
        ? product.categoryName
        : product.category;

    return Scaffold(
      backgroundColor: AppColors.bg,
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            // ======================================================
            // HERO HEADER (WITH MULTI-IMAGE GALLERY SUPPORT)
            // ======================================================
            SizedBox(
              height: 248,
              child: Stack(
                children: [
                  Positioned.fill(
                    child: gallery.isEmpty
                        ? _heroImagePlaceholder()
                        : PageView.builder(
                            controller: _imagePageController,
                            itemCount: gallery.length,
                            onPageChanged: (idx) {
                              setState(() => _imageIndex = idx);
                            },
                            itemBuilder: (_, idx) {
                              final url = gallery[idx].trim();
                              if (url.startsWith('http://') ||
                                  url.startsWith('https://')) {
                                return Image.network(
                                  url,
                                  fit: BoxFit.cover,
                                  errorBuilder: (_, __, ___) =>
                                      _heroImagePlaceholder(),
                                );
                              }
                              return _heroImagePlaceholder();
                            },
                          ),
                  ),

                  // Blue dark overlay
                  Positioned.fill(
                    child: IgnorePointer(
                      child: Container(
                        decoration: const BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: [
                              Color.fromRGBO(32, 63, 153, 0.55),
                              Color.fromRGBO(22, 43, 110, 0.92),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),

                  // Top buttons
                  Positioned(
                    top: 10,
                    left: 16,
                    right: 16,
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        _circleButton(
                          icon: Icons.chevron_left,
                          onTap: () => Navigator.pop(context),
                        ),
                        if (_isRefreshing)
                          const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white70,
                            ),
                          )
                        else if (_refreshError != null)
                          GestureDetector(
                            onTap: _fetchProductDetail,
                            child: const Tooltip(
                              message:
                                  'Failed to refresh latest specs. Tap to retry.',
                              child: Icon(
                                Icons.sync_problem,
                                color: Color(0xFFF5822D),
                                size: 22,
                              ),
                            ),
                          ),
                        Row(
                          children: [
                            _circleButton(
                              icon: isBookmarked
                                  ? Icons.bookmark
                                  : Icons.bookmark_border,
                              onTap: () {
                                BookmarkGuard.toggle(
                                  context,
                                  product.id,
                                  itemName: 'product',
                                );
                              },
                            ),
                            const SizedBox(width: 10),
                            _circleButton(
                              icon: Icons.share_outlined,
                              onTap: () => _shareProduct(product),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),

                  // Image dots when multiple images exist
                  if (gallery.length > 1)
                    Positioned(
                      bottom: 10,
                      right: 20,
                      child: Row(
                        children: List.generate(gallery.length, (idx) {
                          final active = idx == _imageIndex;
                          return Container(
                            width: active ? 14 : 6,
                            height: 6,
                            margin: const EdgeInsets.only(left: 4),
                            decoration: BoxDecoration(
                              color: active
                                  ? AppColors.orange
                                  : Colors.white.withValues(alpha: 0.5),
                              borderRadius: BorderRadius.circular(4),
                            ),
                          );
                        }),
                      ),
                    ),

                  // Product information
                  Positioned(
                    left: 20,
                    right: 20,
                    bottom: 24,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            if (product.isNew)
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 3,
                                ),
                                decoration: BoxDecoration(
                                  color: AppColors.orange,
                                  borderRadius: BorderRadius.circular(5),
                                ),
                                child: Text(
                                  'NEW',
                                  style: AppTypography.body(
                                    9,
                                    color: Colors.white,
                                    weight: FontWeight.w700,
                                  ),
                                ),
                              ),
                            if (product.isNew) const SizedBox(width: 8),
                            if (categoryLabel.isNotEmpty)
                              Expanded(
                                child: Text(
                                  categoryLabel,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: AppTypography.body(
                                    12,
                                    color: Colors.white.withValues(alpha: 0.72),
                                  ),
                                ),
                              ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Text(
                          product.name,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: AppTypography.heading(24).copyWith(
                            color: Colors.white,
                            fontWeight: FontWeight.w700,
                            height: 1.05,
                          ),
                        ),
                        const SizedBox(height: 7),
                        Row(
                          children: [
                            Flexible(
                              child: Text(
                                product.pid.isNotEmpty
                                    ? 'PID: ${product.pid}'
                                    : 'PID: Not specified',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: AppTypography.body(
                                  12,
                                  color: Colors.white.withValues(alpha: 0.72),
                                ),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Row(
                              mainAxisSize: MainAxisSize.min,
                              children: List.generate(5, (index) {
                                final filled = index < product.rating.round();
                                return Padding(
                                  padding: const EdgeInsets.only(right: 2),
                                  child: Icon(
                                    Icons.star,
                                    size: 11,
                                    color: filled
                                        ? AppColors.orange
                                        : Colors.white.withValues(alpha: 0.3),
                                  ),
                                );
                              }),
                            ),
                            const SizedBox(width: 4),
                            Text(
                              '${product.rating.toStringAsFixed(1)} (${product.reviewCount})',
                              style: AppTypography.body(
                                12,
                                color: Colors.white.withValues(alpha: 0.72),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),

            // ======================================================
            // KEY SPECIFICATIONS STRIP
            // ======================================================
            Container(
              height: 84,
              color: AppColors.blue,
              child: Row(
                children: [
                  _specItem(
                    product.size,
                    'Size',
                    showBorder: true,
                  ),
                  _specItem(
                    product.maxLoad,
                    'Max Load',
                    showBorder: true,
                  ),
                  _specItem(
                    product.maxSpeed,
                    'Max Speed',
                    showBorder: false,
                  ),
                ],
              ),
            ),

            Container(height: 2, color: AppColors.orange),

            // ======================================================
            // TABS
            // ======================================================
            Container(
              height: 60,
              color: Colors.white,
              child: Row(
                children: List.generate(tabs.length, (index) {
                  final selected = selectedTab == index;
                  return Expanded(
                    child: GestureDetector(
                      onTap: () {
                        setState(() => selectedTab = index);
                      },
                      child: Stack(
                        children: [
                          Center(
                            child: Text(
                              tabs[index],
                              style: AppTypography.body(
                                13,
                                color:
                                    selected ? AppColors.blue : AppColors.muted,
                                weight: selected
                                    ? FontWeight.w600
                                    : FontWeight.w500,
                              ),
                            ),
                          ),
                          if (selected)
                            Positioned(
                              bottom: 0,
                              left: 12,
                              right: 12,
                              child: Container(
                                height: 3,
                                decoration: BoxDecoration(
                                  color: AppColors.blue,
                                  borderRadius: BorderRadius.circular(3),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  );
                }),
              ),
            ),

            // ======================================================
            // TAB CONTENT
            // ======================================================
            Expanded(
              child: Container(
                color: AppColors.bg,
                child: SingleChildScrollView(
                  physics: const ClampingScrollPhysics(),
                  padding: const EdgeInsets.fromLTRB(16, 20, 16, 30),
                  child: _buildTabContent(product, state),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _heroImagePlaceholder() {
    return Container(
      color: AppColors.navy,
      child: const Center(
        child: Icon(
          Icons.image_outlined,
          color: Colors.white54,
          size: 40,
        ),
      ),
    );
  }

  Widget _circleButton({
    required IconData icon,
    required VoidCallback onTap,
  }) {
    return Material(
      color: Colors.black.withValues(alpha: 0.35),
      shape: const CircleBorder(),
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: onTap,
        child: SizedBox(
          width: 48,
          height: 48,
          child: Icon(icon, color: Colors.white, size: 22),
        ),
      ),
    );
  }

  Widget _specItem(
    String value,
    String label, {
    required bool showBorder,
  }) {
    return Expanded(
      child: Container(
        height: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 6),
        decoration: BoxDecoration(
          border: showBorder
              ? Border(
                  right: BorderSide(
                    color: Colors.white.withValues(alpha: 0.16),
                  ),
                )
              : null,
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              value.trim().isNotEmpty ? value : 'N/A',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppTypography.body(
                15,
                color: Colors.white,
                weight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 3),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppTypography.body(
                10,
                color: Colors.white.withValues(alpha: 0.58),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTabContent(Product product, AppState state) {
    switch (selectedTab) {
      case 0:
        return _overviewTab(product, state);
      case 1:
        return _specificationsTab(product);
      case 2:
        return _dimensionsTab(product);
      case 3:
        return _documentsTab(product, state);
      default:
        return _overviewTab(product, state);
    }
  }

  // ==============================================================
  // OVERVIEW (INCLUDES PID CARD & AVAILABILITY CARD)
  // ==============================================================

  Widget _overviewTab(Product product, AppState state) {
    final hasDescription = product.description.trim().isNotEmpty;
    final hasFeatures = product.features.isNotEmpty;
    final hasApplications = product.applications.isNotEmpty;
    final hasEquipment = product.compatibleEquipment.isNotEmpty;

    return Column(
      children: [
        // PID & Quick Access Card
        _pidCard(product, state),
        const SizedBox(height: 16),

        // Availability Card (Feature H)
        _availabilityCard(),
        const SizedBox(height: 16),

        if (hasDescription) ...[
          _whiteCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _sectionHeading('DESCRIPTION'),
                const SizedBox(height: 14),
                Text(
                  product.description,
                  style: AppTypography.body(
                    15,
                    color: const Color(0xFF555555),
                  ).copyWith(height: 1.55),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
        ],

        if (hasFeatures) ...[
          _whiteCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _sectionHeading('KEY FEATURES'),
                const SizedBox(height: 16),
                Column(
                  children: product.features
                      .map((feature) => _featureBullet(feature))
                      .toList(),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
        ],

        if (hasApplications) ...[
          _whiteCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _sectionHeading('APPLICATIONS'),
                const SizedBox(height: 14),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: product.applications
                      .map(
                        (application) => Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 8,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.lightBlue,
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Text(
                            application,
                            style: AppTypography.body(
                              11,
                              color: AppColors.blue,
                              weight: FontWeight.w500,
                            ),
                          ),
                        ),
                      )
                      .toList(),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
        ],

        if (hasEquipment) ...[
          _whiteCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _sectionHeading('COMPATIBLE EQUIPMENT'),
                const SizedBox(height: 14),
                Column(
                  children: product.compatibleEquipment
                      .map(
                        (equipment) => Padding(
                          padding: const EdgeInsets.only(bottom: 10),
                          child: Row(
                            children: [
                              const Icon(
                                Icons.chevron_right,
                                size: 18,
                                color: AppColors.muted,
                              ),
                              const SizedBox(width: 6),
                              Expanded(
                                child: Text(
                                  equipment,
                                  style: AppTypography.body(
                                    14,
                                    color: const Color(0xFF555555),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      )
                      .toList(),
                ),
              ],
            ),
          ),
        ],

        if (!hasDescription &&
            !hasFeatures &&
            !hasApplications &&
            !hasEquipment)
          _whiteCard(
            child: Row(
              children: [
                const Icon(Icons.info_outline, color: AppColors.muted),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    'Additional product overview details are not currently available for this item.',
                    style: AppTypography.body(13, color: AppColors.body),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }

  Widget _pidCard(Product product, AppState state) {
    final linkedDocs = _findProductDocuments(product, state);
    return _whiteCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: _sectionHeading('PRODUCT IDENTIFICATION (PID)'),
              ),
              if (product.pid.isNotEmpty)
                InkWell(
                  onTap: () => _copyPid(product.pid),
                  borderRadius: BorderRadius.circular(8),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 4,
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.copy, size: 14, color: AppColors.blue),
                        const SizedBox(width: 4),
                        Text(
                          'Copy',
                          style: AppTypography.body(
                            11,
                            color: AppColors.blue,
                            weight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 10),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: AppColors.lightBlue,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  product.pid.isNotEmpty ? product.pid : 'Not specified',
                  style: AppTypography.body(
                    15,
                    color: AppColors.blue,
                    weight: FontWeight.w700,
                  ),
                ),
                if (product.categoryName.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text(
                    'Category: ${product.categoryName}',
                    style: AppTypography.body(12, color: AppColors.body),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 10),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              onPressed: () {
                if (product.pidDocumentUrl != null &&
                    product.pidDocumentUrl!.isNotEmpty) {
                  _openExternalUrl(product.pidDocumentUrl!);
                } else {
                  setState(() => selectedTab = 3);
                }
              },
              icon: const Icon(Icons.description_outlined, size: 16),
              label: Text(
                linkedDocs.isNotEmpty
                    ? 'View PID & Technical Documents (${linkedDocs.length})'
                    : 'View PID & Documents',
              ),
              style: OutlinedButton.styleFrom(
                foregroundColor: AppColors.blue,
                side: const BorderSide(color: AppColors.border),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ==============================================================
  // PRODUCT AVAILABILITY (Feature H)
  // ==============================================================

  Widget _availabilityCard() {
    return _whiteCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(child: _sectionHeading('PRODUCT AVAILABILITY')),
              if (_availabilityLoading)
                const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: AppColors.blue,
                  ),
                )
              else
                IconButton(
                  tooltip: 'Refresh availability',
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(),
                  icon: const Icon(
                    Icons.refresh,
                    size: 18,
                    color: AppColors.blue,
                  ),
                  onPressed: _fetchAvailability,
                ),
            ],
          ),
          const SizedBox(height: 12),
          if (_availabilityLoading && _availability == null)
            Text(
              'Checking stock and distributor availability...',
              style: AppTypography.body(13, color: AppColors.body),
            )
          else if (_availabilityAuthRequired && _availability == null)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: AppColors.bg,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: AppColors.border),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(Icons.lock_outline,
                          size: 18, color: AppColors.blue),
                      const SizedBox(width: 8),
                      Text(
                        'Partner & Employee Access',
                        style: AppTypography.body(
                          13,
                          color: AppColors.blue,
                          weight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Sign in with a CAMSO partner or employee account to view live warehouse stock and delivery timelines.',
                    style: AppTypography.body(12, color: AppColors.body),
                  ),
                  const SizedBox(height: 10),
                  OutlinedButton.icon(
                    onPressed: () => Navigator.pushNamed(context, '/login'),
                    icon: const Icon(Icons.login, size: 16),
                    label: const Text('Sign In'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppColors.blue,
                      side: const BorderSide(color: AppColors.blue),
                    ),
                  ),
                ],
              ),
            )
          else if (_availabilityError != null && _availability == null)
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Unable to retrieve live availability.',
                  style: AppTypography.body(
                    13,
                    color: const Color(0xFFDC2626),
                    weight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  _availabilityError!,
                  style: AppTypography.body(12, color: AppColors.body),
                ),
                const SizedBox(height: 10),
                OutlinedButton.icon(
                  onPressed: _fetchAvailability,
                  icon: const Icon(Icons.refresh, size: 16),
                  label: const Text('Retry Availability'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppColors.blue,
                    side: const BorderSide(color: AppColors.blue),
                  ),
                ),
              ],
            )
          else if (_availability != null && _availability!.hasAnyData)
            _buildAvailabilityDetails(_availability!)
          else
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.bg,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: AppColors.border),
                  ),
                  child: Text(
                    'Availability Pending / Not Reported',
                    style: AppTypography.body(
                      12,
                      color: AppColors.body,
                      weight: FontWeight.w600,
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'Live stock status, distributor inventory, and lead times are not currently reported for this product. Contact an authorized dealer or regional distributor for availability.',
                  style: AppTypography.body(12, color: AppColors.body)
                      .copyWith(height: 1.45),
                ),
                const SizedBox(height: 10),
                OutlinedButton.icon(
                  onPressed: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => const DealerSupportScreen(),
                      ),
                    );
                  },
                  icon: const Icon(Icons.storefront_outlined, size: 16),
                  label: const Text('Find Dealer / Distributor'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppColors.blue,
                    side: const BorderSide(color: AppColors.border),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                ),
              ],
            ),
          const SizedBox(height: 10),
          TextButton.icon(
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => ProductAvailabilityScreen(
                    product: widget.product,
                    initialAvailability: _availability,
                    repository: _repo,
                  ),
                ),
              );
            },
            style: TextButton.styleFrom(
              padding: EdgeInsets.zero,
              minimumSize: Size.zero,
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ),
            icon: const Icon(Icons.inventory_2_outlined, size: 15),
            label: const Text(
              'Full Availability Details',
              style: TextStyle(fontSize: 12),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildAvailabilityDetails(ProductAvailability avail) {
    final badgeColor = _statusColor(avail.status);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              decoration: BoxDecoration(
                color: badgeColor.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                avail.displayStatus,
                style: AppTypography.body(
                  12,
                  color: badgeColor,
                  weight: FontWeight.w700,
                ),
              ),
            ),
            if (avail.stockQuantity != null)
              Text(
                'Qty: ${avail.stockQuantity}',
                style: AppTypography.body(
                  12,
                  color: AppColors.text,
                  weight: FontWeight.w600,
                ),
              ),
            if (avail.leadTime != null && avail.leadTime!.trim().isNotEmpty)
              Text(
                'Lead Time: ${avail.leadTime}',
                style: AppTypography.body(
                  12,
                  color: AppColors.body,
                  weight: FontWeight.w500,
                ),
              ),
          ],
        ),
        if (avail.distributors.isNotEmpty) ...[
          const SizedBox(height: 14),
          Text(
            'DISTRIBUTOR AVAILABILITY',
            style: AppTypography.body(
              11,
              color: AppColors.muted,
              weight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 8),
          ...avail.distributors.map(
            (d) => Container(
              margin: const EdgeInsets.only(bottom: 8),
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: AppColors.bg,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: AppColors.border),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          d.distributorName,
                          style: AppTypography.body(
                            13,
                            color: AppColors.text,
                            weight: FontWeight.w600,
                          ),
                        ),
                        if (d.locationLabel.isNotEmpty)
                          Text(
                            d.locationLabel,
                            style: AppTypography.body(
                              11,
                              color: AppColors.body,
                            ),
                          ),
                        if (d.leadTime != null && d.leadTime!.isNotEmpty)
                          Text(
                            'Lead time: ${d.leadTime}',
                            style: AppTypography.body(
                              11,
                              color: AppColors.muted,
                            ),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(
                        d.status.label,
                        style: AppTypography.body(
                          11,
                          color: _statusColor(d.status),
                          weight: FontWeight.w700,
                        ),
                      ),
                      if (d.stockQuantity != null)
                        Text(
                          '${d.stockQuantity} units',
                          style: AppTypography.body(
                            11,
                            color: AppColors.body,
                          ),
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
        if (avail.lastUpdated != null && avail.lastUpdated!.trim().isNotEmpty) ...[
          const SizedBox(height: 6),
          Text(
            'Updated: ${avail.lastUpdated}',
            style: AppTypography.body(10, color: AppColors.muted),
          ),
        ],
      ],
    );
  }

  Color _statusColor(StockStatus status) {
    switch (status) {
      case StockStatus.inStock:
        return const Color(0xFF16A34A);
      case StockStatus.lowStock:
        return AppColors.orange;
      case StockStatus.outOfStock:
        return const Color(0xFFDC2626);
      case StockStatus.madeToOrder:
        return AppColors.blue;
      case StockStatus.unknown:
        return AppColors.body;
    }
  }

  // ==============================================================
  // SPECIFICATIONS & PERFORMANCE DETAILS
  // ==============================================================

  Widget _specificationsTab(Product product) {
    final allEntries = product.specifications.entries.toList();
    final perfEntries = product.performanceSpecs.entries.toList();

    if (allEntries.isEmpty && perfEntries.isEmpty) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.all(32),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: AppColors.border),
        ),
        child: Column(
          children: [
            const Icon(
              Icons.format_list_bulleted,
              size: 32,
              color: Color(0xFF9CA3AF),
            ),
            const SizedBox(height: 12),
            Text(
              'No Specifications Available',
              style: AppTypography.heading(16).copyWith(
                color: const Color(0xFF1F2937),
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              'Detailed specifications for this product will be published soon.',
              textAlign: TextAlign.center,
              style: AppTypography.body(12, color: const Color(0xFF9CA3AF)),
            ),
          ],
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (perfEntries.isNotEmpty) ...[
          _whiteCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _sectionHeading('PERFORMANCE DETAILS'),
                const SizedBox(height: 14),
                _keyValueTable(perfEntries),
              ],
            ),
          ),
          const SizedBox(height: 16),
        ],
        if (allEntries.isNotEmpty) ...[
          _whiteCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _sectionHeading('TECHNICAL SPECIFICATIONS'),
                const SizedBox(height: 14),
                _keyValueTable(allEntries),
              ],
            ),
          ),
          const SizedBox(height: 16),
        ],
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: AppColors.lightBlue,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: const Color(0xFFC8CEDF)),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Icon(Icons.info_outline, size: 18, color: AppColors.blue),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Specifications shown are representative values. Actual values may vary slightly by production batch. Refer to product label for exact figures.',
                  style: AppTypography.body(11, color: AppColors.blue)
                      .copyWith(height: 1.45),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _keyValueTable(List<MapEntry<String, String>> entries) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border.all(color: AppColors.border),
        borderRadius: BorderRadius.circular(12),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: List.generate(entries.length, (index) {
          final entry = entries[index];
          return Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
            color: index.isEven ? Colors.white : const Color(0xFFF9FAFB),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    entry.key,
                    style: AppTypography.body(13, color: AppColors.body),
                  ),
                ),
                const SizedBox(width: 12),
                Flexible(
                  child: Text(
                    entry.value,
                    textAlign: TextAlign.end,
                    style: AppTypography.body(
                      13,
                      color: AppColors.text,
                      weight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
          );
        }),
      ),
    );
  }

  // ==============================================================
  // DIMENSIONS
  // ==============================================================

  Widget _dimensionsTab(Product product) {
    final dimEntries = product.dimensionSpecs.entries.toList();

    return Column(
      children: [
        _whiteCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _sectionHeading('DIMENSIONAL DATA'),
              const SizedBox(height: 18),
              Container(
                height: 180,
                width: double.infinity,
                decoration: BoxDecoration(
                  color: AppColors.bg,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Center(
                  child: SizedBox(
                    width: 135,
                    height: 135,
                    child: Stack(
                      alignment: Alignment.center,
                      children: [
                        Container(
                          width: 130,
                          height: 130,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: AppColors.blue,
                              width: 8,
                            ),
                          ),
                        ),
                        Container(
                          width: 48,
                          height: 48,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: AppColors.orange,
                              width: 4,
                            ),
                          ),
                        ),
                        Container(
                          height: 1,
                          width: 130,
                          color: AppColors.blue.withValues(alpha: 0.25),
                        ),
                        Container(
                          height: 130,
                          width: 1,
                          color: AppColors.blue.withValues(alpha: 0.25),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        if (dimEntries.isEmpty)
          _whiteCard(
            child: Column(
              children: [
                const Icon(
                  Icons.straighten_outlined,
                  size: 32,
                  color: AppColors.muted,
                ),
                const SizedBox(height: 10),
                Text(
                  'No Dimensional Data Available',
                  style: AppTypography.body(
                    14,
                    color: AppColors.text,
                    weight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Dimensional specifications have not been published for this product.',
                  textAlign: TextAlign.center,
                  style: AppTypography.body(12, color: AppColors.muted),
                ),
              ],
            ),
          )
        else
          _keyValueTable(dimEntries),
      ],
    );
  }

  // ==============================================================
  // DOCUMENTS & PID ACCESS
  // ==============================================================

  List<Document> _findProductDocuments(Product product, AppState state) {
    return state.documentItems.where((doc) {
      if (product.pidDocumentId != null &&
          product.pidDocumentId!.isNotEmpty &&
          doc.id == product.pidDocumentId) {
        return true;
      }
      if (doc.productId == null || doc.productId!.isEmpty) return false;
      return doc.productId == product.id || doc.productId == product.pid;
    }).toList();
  }

  Widget _documentsTab(Product product, AppState state) {
    final productDocuments = _findProductDocuments(product, state);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Product Identification Document (PID) Section
        _whiteCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _sectionHeading('PRODUCT IDENTIFICATION DOCUMENT (PID)'),
              const SizedBox(height: 10),
              Text(
                'Identifier: ${product.pid.isNotEmpty ? product.pid : 'Not assigned'}',
                style: AppTypography.body(
                  13,
                  color: AppColors.text,
                  weight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                product.pidDocumentUrl != null &&
                        product.pidDocumentUrl!.isNotEmpty
                    ? 'Official PID datasheet is available to open.'
                    : productDocuments.isNotEmpty
                        ? 'Review technical manuals and datasheets linked to this PID below.'
                        : 'No downloadable PID PDF is attached for this product yet.',
                style: AppTypography.body(12, color: AppColors.body),
              ),
              if (product.pidDocumentUrl != null &&
                  product.pidDocumentUrl!.isNotEmpty) ...[
                const SizedBox(height: 12),
                ElevatedButton.icon(
                  onPressed: () => _openExternalUrl(product.pidDocumentUrl!),
                  icon: const Icon(Icons.open_in_new, size: 16),
                  label: const Text('Open PID Document'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.blue,
                    foregroundColor: Colors.white,
                    elevation: 0,
                  ),
                ),
              ] else if (product.pidDocumentId != null &&
                  product.pidDocumentId!.isNotEmpty) ...[
                const SizedBox(height: 12),
                ElevatedButton.icon(
                  onPressed: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => DocumentDetailScreen(
                          documentId: product.pidDocumentId,
                          title: '${product.name} PID',
                        ),
                      ),
                    );
                  },
                  icon: const Icon(Icons.description_outlined, size: 16),
                  label: const Text('Open PID Document'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.blue,
                    foregroundColor: Colors.white,
                    elevation: 0,
                  ),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 16),

        if (productDocuments.isEmpty)
          _whiteCard(
            child: Center(
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 16),
                child: Column(
                  children: [
                    const Icon(
                      Icons.description_outlined,
                      size: 40,
                      color: AppColors.muted,
                    ),
                    const SizedBox(height: 10),
                    Text(
                      'No documents available',
                      style: AppTypography.body(
                        14,
                        color: const Color(0xFF333333),
                        weight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'There are currently no documents associated with this product.',
                      textAlign: TextAlign.center,
                      style: AppTypography.body(12, color: AppColors.muted),
                    ),
                  ],
                ),
              ),
            ),
          )
        else
          Column(
            children: productDocuments
                .map(
                  (doc) => Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: DocumentCard(doc: doc),
                  ),
                )
                .toList(),
          ),
      ],
    );
  }

  Future<void> _openExternalUrl(String rawUrl) async {
    final uri = Uri.tryParse(rawUrl);
    if (uri == null) return;
    await launchUrl(uri, mode: LaunchMode.externalApplication);
  }

  // ==============================================================
  // HELPERS
  // ==============================================================

  Widget _whiteCard({required Widget child}) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.border),
      ),
      child: child,
    );
  }

  Widget _sectionHeading(String title) {
    return Text(
      title,
      style: AppTypography.heading(18).copyWith(
        color: AppColors.blue,
        fontWeight: FontWeight.w700,
      ),
    );
  }

  Widget _featureBullet(String text) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 7,
            height: 7,
            margin: const EdgeInsets.only(top: 7),
            decoration: const BoxDecoration(
              color: AppColors.orange,
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Text(
              text,
              style: AppTypography.body(
                15,
                color: const Color(0xFF333333),
              ).copyWith(height: 1.4),
            ),
          ),
        ],
      ),
    );
  }
}
