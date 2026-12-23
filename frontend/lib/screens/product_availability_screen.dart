import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../components/availability_widgets.dart';
import '../core/utils/ui_feedback.dart';
import '../models/app_role.dart';
import '../models/product.dart';
import '../models/product_availability.dart';
import '../repositories/product_repository.dart';
import '../state/app_state.dart';
import '../theme/colors.dart';
import '../theme/typography.dart';
import 'distributor_support_screen.dart';
import 'product_detail_screen.dart';

class ProductAvailabilityScreen extends StatefulWidget {
  final Product product;
  final ProductAvailability? initialAvailability;
  final ProductRepository? repository;

  const ProductAvailabilityScreen({
    super.key,
    required this.product,
    this.initialAvailability,
    this.repository,
  });

  @override
  State<ProductAvailabilityScreen> createState() =>
      _ProductAvailabilityScreenState();
}

class _ProductAvailabilityScreenState extends State<ProductAvailabilityScreen> {
  late final ProductRepository _repo =
      widget.repository ?? context.read<AppState>().productRepository;

  ProductAvailability? _availability;
  bool _loading = false;
  bool _authRequired = false;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _availability = widget.initialAvailability ?? widget.product.availability;
    _refreshAvailability();
  }

  Future<void> _refreshAvailability() async {
    if (widget.repository == null) {
      final appState = context.read<AppState>();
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
          _loading = false;
          _authRequired = true;
          _errorMessage = null;
        });
        return;
      }
    }

    setState(() {
      _loading = true;
      _authRequired = false;
      _errorMessage = null;
    });

    final idOrPid = widget.product.id.trim().isNotEmpty
        ? widget.product.id
        : widget.product.pid;

    try {
      final fetched = await _repo.getProductAvailability(idOrPid);
      if (!mounted) return;
      setState(() {
        if (fetched != null) {
          _availability = fetched;
        }
        _loading = false;
      });
    } on ProductException catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        if (e.statusCode == 401 || e.statusCode == 403) {
          _authRequired = true;
          _errorMessage = null;
        } else if (_availability == null) {
          _errorMessage = CamsoFeedback.sanitizeError(e);
        }
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        if (_availability == null) {
          _errorMessage = CamsoFeedback.sanitizeError(e);
        }
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.product;
    final avail = _availability;

    return Scaffold(
      backgroundColor: AppColors.bg,
      appBar: AppBar(
        backgroundColor: AppColors.blue,
        foregroundColor: Colors.white,
        title: Text(
          'PRODUCT AVAILABILITY',
          style: AppTypography.heading(20, color: Colors.white),
        ),
        actions: [
          IconButton(
            tooltip: 'Refresh availability',
            onPressed: _loading ? null : _refreshAvailability,
            icon: const Icon(Icons.refresh, color: Colors.white),
          ),
        ],
      ),
      body: Column(
        children: [
          Container(height: 2, color: AppColors.orange),
          Expanded(
            child: _loading && avail == null
                ? const Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        CircularProgressIndicator(color: AppColors.blue),
                        SizedBox(height: 12),
                        Text('Checking stock and distributor availability...'),
                      ],
                    ),
                  )
                : (_authRequired || _errorMessage != null) && avail == null
                    ? Center(
                        child: Padding(
                          padding: const EdgeInsets.all(24),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                _authRequired
                                    ? Icons.lock_outline
                                    : Icons.error_outline,
                                size: 46,
                                color: _authRequired
                                    ? AppColors.blue
                                    : AppColors.textSubtle,
                              ),
                              const SizedBox(height: 12),
                              Text(
                                _authRequired
                                    ? 'Sign in with a CAMSO partner or employee account to view live warehouse stock and delivery timelines.'
                                    : _errorMessage!,
                                textAlign: TextAlign.center,
                                style: AppTypography.body(
                                  13,
                                  color: AppColors.textSubtle,
                                ),
                              ),
                              const SizedBox(height: 16),
                              ElevatedButton.icon(
                                onPressed: _authRequired
                                    ? () =>
                                        Navigator.pushNamed(context, '/login')
                                    : _refreshAvailability,
                                icon: Icon(
                                  _authRequired ? Icons.login : Icons.refresh,
                                  size: 16,
                                ),
                                label:
                                    Text(_authRequired ? 'Sign In' : 'Retry'),
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: AppColors.blue,
                                  foregroundColor: Colors.white,
                                ),
                              ),
                            ],
                          ),
                        ),
                      )
                    : SingleChildScrollView(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            // Product Identification Card
                            Container(
                              width: double.infinity,
                              padding: const EdgeInsets.all(16),
                              decoration: BoxDecoration(
                                color: Colors.white,
                                borderRadius: BorderRadius.circular(16),
                                border: Border.all(color: AppColors.border),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    [
                                      if (p.categoryName.isNotEmpty)
                                        p.categoryName,
                                      if (p.size.isNotEmpty) p.size,
                                      if (p.pid.isNotEmpty) 'PID: ${p.pid}',
                                    ].join(' · '),
                                    style: AppTypography.body(
                                      11,
                                      color: AppColors.blue,
                                      weight: FontWeight.w700,
                                    ),
                                  ),
                                  const SizedBox(height: 6),
                                  Text(
                                    p.name,
                                    style: AppTypography.heading(
                                      22,
                                      color: AppColors.blue,
                                    ),
                                  ),
                                  const SizedBox(height: 10),
                                  TextButton.icon(
                                    onPressed: () {
                                      Navigator.push(
                                        context,
                                        MaterialPageRoute(
                                          builder: (_) =>
                                              ProductDetailScreen(product: p),
                                        ),
                                      );
                                    },
                                    style: TextButton.styleFrom(
                                      padding: EdgeInsets.zero,
                                      minimumSize: Size.zero,
                                      tapTargetSize:
                                          MaterialTapTargetSize.shrinkWrap,
                                    ),
                                    icon: const Icon(Icons.open_in_new, size: 15),
                                    label: const Text('View Product Details'),
                                  ),
                                ],
                              ),
                            ),

                            const SizedBox(height: 14),

                            // Overall Stock & Lead Time Card
                            if (avail == null || !avail.hasAnyData)
                              Container(
                                width: double.infinity,
                                padding: const EdgeInsets.all(18),
                                decoration: BoxDecoration(
                                  color: Colors.white,
                                  borderRadius: BorderRadius.circular(16),
                                  border: Border.all(color: AppColors.border),
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    const StockStatusBadge(
                                      status: StockStatus.unknown,
                                    ),
                                    const SizedBox(height: 10),
                                    Text(
                                      'Availability information is currently unavailable',
                                      style: AppTypography.body(
                                        13.5,
                                        color: AppColors.text,
                                        weight: FontWeight.w700,
                                      ),
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      'Live stock quantities, distributor inventory, and lead times have not been reported for this product.',
                                      style: AppTypography.body(
                                        12,
                                        color: AppColors.textSubtle,
                                      ),
                                    ),
                                  ],
                                ),
                              )
                            else ...[
                              Container(
                                width: double.infinity,
                                padding: const EdgeInsets.all(16),
                                decoration: BoxDecoration(
                                  color: Colors.white,
                                  borderRadius: BorderRadius.circular(16),
                                  border: Border.all(color: AppColors.border),
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'STOCK STATUS',
                                      style: AppTypography.heading(
                                        15,
                                        color: AppColors.navy,
                                      ),
                                    ),
                                    const SizedBox(height: 10),
                                    Wrap(
                                      spacing: 12,
                                      runSpacing: 8,
                                      crossAxisAlignment:
                                          WrapCrossAlignment.center,
                                      children: [
                                        StockStatusBadge(
                                          status: avail.status,
                                          customLabel: avail.stockLabel,
                                        ),
                                        if (avail.stockQuantity != null)
                                          Text(
                                            'Stock Qty: ${avail.stockQuantity}',
                                            style: AppTypography.body(
                                              13,
                                              color: AppColors.text,
                                              weight: FontWeight.w700,
                                            ),
                                          ),
                                      ],
                                    ),
                                    const SizedBox(height: 14),
                                    LeadTimeInfoBanner(
                                      leadTime: avail.leadTime,
                                    ),
                                    if (avail.lastUpdated != null &&
                                        avail.lastUpdated!.trim().isNotEmpty) ...[
                                      const SizedBox(height: 10),
                                      Text(
                                        'Last updated: ${avail.lastUpdated}',
                                        style: AppTypography.body(
                                          11,
                                          color: AppColors.muted,
                                        ),
                                      ),
                                    ],
                                  ],
                                ),
                              ),

                              const SizedBox(height: 16),

                              Text(
                                'DISTRIBUTOR AVAILABILITY',
                                style: AppTypography.heading(
                                  15,
                                  color: AppColors.navy,
                                ),
                              ),
                              const SizedBox(height: 8),
                              if (avail.distributors.isEmpty)
                                Container(
                                  width: double.infinity,
                                  padding: const EdgeInsets.all(16),
                                  decoration: BoxDecoration(
                                    color: Colors.white,
                                    borderRadius: BorderRadius.circular(14),
                                    border: Border.all(color: AppColors.border),
                                  ),
                                  child: Text(
                                    'No distributor-level inventory details were supplied for this product.',
                                    style: AppTypography.body(
                                      12,
                                      color: AppColors.textSubtle,
                                    ),
                                  ),
                                )
                              else
                                ...avail.distributors.map(
                                  (d) => DistributorAvailabilityTile(
                                    distributor: d,
                                    onTap: () {
                                      Navigator.push(
                                        context,
                                        MaterialPageRoute(
                                          builder: (_) =>
                                              const DistributorSupportScreen(),
                                        ),
                                      );
                                    },
                                  ),
                                ),
                            ],
                          ],
                        ),
                      ),
          ),
        ],
      ),
    );
  }
}
