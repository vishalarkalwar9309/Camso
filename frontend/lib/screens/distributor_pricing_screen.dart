import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/dealer_stock_pricing.dart';
import '../repositories/stock_pricing_repository.dart';
import '../services/document_download_service.dart';
import '../state/app_state.dart';
import '../theme/colors.dart';
import '../theme/typography.dart';
import 'pricing_detail_screen.dart';

class DistributorPricingScreen extends StatefulWidget {
  final StockPricingRepository? repository;
  final DocumentDownloadService? downloadService;
  final int initialTabIndex;

  const DistributorPricingScreen({
    super.key,
    this.repository,
    this.downloadService,
    this.initialTabIndex = 0,
  });

  @override
  State<DistributorPricingScreen> createState() =>
      _DistributorPricingScreenState();
}

class _DistributorPricingScreenState extends State<DistributorPricingScreen>
    with SingleTickerProviderStateMixin {
  late final StockPricingRepository _repo =
      widget.repository ?? StockPricingRepository();
  late final TabController _tabController;

  bool _loadingUpdates = true;
  bool _updatesPending = false;
  String? _updatesError;
  List<PricingUpdateItem> _updates = [];
  List<String> _regions = [];
  String? _selectedRegion;

  bool _loadingSheets = true;
  bool _sheetsPending = false;
  String? _sheetsError;
  List<PriceSheetDocument> _sheets = [];

  @override
  void initState() {
    super.initState();
    _tabController = TabController(
      length: 2,
      vsync: this,
      initialIndex: widget.initialTabIndex.clamp(0, 1),
    );
    _loadUpdates();
    _loadSheets();
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  Future<void> _loadUpdates() async {
    setState(() {
      _loadingUpdates = true;
      _updatesPending = false;
      _updatesError = null;
    });

    try {
      final res = await _repo.getPricingUpdates(region: _selectedRegion);
      if (!mounted) return;
      setState(() {
        _updates = res.updates;
        if (_selectedRegion == null && res.availableRegions.isNotEmpty) {
          _regions = res.availableRegions;
        }
        _updatesPending = res.isIntegrationPending;
        _loadingUpdates = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _updatesError = e.toString();
        _loadingUpdates = false;
      });
    }
  }

  Future<void> _loadSheets() async {
    setState(() {
      _loadingSheets = true;
      _sheetsPending = false;
      _sheetsError = null;
    });

    try {
      final res = await _repo.getPriceSheets(region: _selectedRegion);
      if (!mounted) return;
      setState(() {
        _sheets = res.sheets;
        _sheetsPending = res.isIntegrationPending;
        _loadingSheets = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _sheetsError = e.toString();
        _loadingSheets = false;
      });
    }
  }

  Future<void> _downloadSheet(
    PriceSheetDocument sheet,
    DocumentDownloadService service,
  ) async {
    if (!sheet.isAuthorized) {
      _showSnack(
        'Access restricted (${sheet.accessLabel ?? 'Authorized distributors only'}).',
        isError: true,
      );
      return;
    }

    final doc = sheet.toDocument();
    if (service.isDownloading(doc.id)) return;
    final state = context.read<AppState>();
    final outcome = await service.downloadDocument(
      doc,
      repository: state.documentRepository,
      canDownload: sheet.isAuthorized,
      resolveUrlOverride: () => _repo.resolvePriceSheetDownloadUrl(sheet),
    );
    if (!mounted) return;
    _showSnack(outcome.message, isError: !outcome.success);
  }

  Future<void> _openSheet(
    PriceSheetDocument sheet,
    DocumentDownloadService service,
  ) async {
    final doc = sheet.toDocument();
    if (service.isOpening(doc.id)) return;
    final state = context.read<AppState>();
    final outcome = await service.openDocument(
      doc,
      repository: state.documentRepository,
      canView: sheet.isAuthorized,
      resolveUrlOverride: () => _repo.resolvePriceSheetDownloadUrl(sheet),
    );
    if (!mounted || outcome.success) return;
    _showSnack(outcome.message, isError: true);
  }

  Future<void> _shareSheet(
    PriceSheetDocument sheet,
    DocumentDownloadService service,
  ) async {
    if (!sheet.isAuthorized) {
      _showSnack(
        'Access restricted (${sheet.accessLabel ?? 'Authorized distributors only'}).',
        isError: true,
      );
      return;
    }
    final doc = sheet.toDocument();
    final state = context.read<AppState>();
    final outcome = await service.shareDocument(
      doc,
      repository: state.documentRepository,
      resolveUrlOverride: () => _repo.resolvePriceSheetDownloadUrl(sheet),
    );
    if (!mounted || outcome.success) return;
    _showSnack(outcome.message, isError: true);
  }

  void _showSnack(String message, {bool isError = false}) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor:
            isError ? const Color(0xFFDC2626) : const Color(0xFF10B981),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final downloadService =
        widget.downloadService ?? state.documentDownloadService;

    return Scaffold(
      backgroundColor: AppColors.bg,
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            Container(
              width: double.infinity,
              color: AppColors.blue,
              padding: const EdgeInsets.fromLTRB(16, 10, 20, 10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      if (Navigator.of(context).canPop()) ...[
                        IconButton(
                          tooltip: 'Back',
                          onPressed: () => Navigator.of(context).pop(),
                          padding: EdgeInsets.zero,
                          constraints: const BoxConstraints(),
                          icon:
                              const Icon(Icons.arrow_back, color: Colors.white),
                        ),
                        const SizedBox(width: 10),
                      ],
                      Expanded(
                        child: Text(
                          'PRICING UPDATES',
                          style: AppTypography.heading(
                            24,
                            color: Colors.white,
                            weight: FontWeight.w800,
                          ).copyWith(letterSpacing: 1.2),
                        ),
                      ),
                      IconButton(
                        tooltip: 'Refresh pricing',
                        onPressed: () {
                          _loadUpdates();
                          _loadSheets();
                        },
                        icon: const Icon(Icons.refresh, color: Colors.white),
                      ),
                    ],
                  ),
                  Padding(
                    padding: EdgeInsets.only(
                      left: Navigator.of(context).canPop() ? 34 : 0,
                    ),
                    child: Text(
                      'Regional list updates, currencies, effective dates & price sheets',
                      style: AppTypography.body(
                        11.5,
                        color: Colors.white.withValues(alpha: 0.78),
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  TabBar(
                    controller: _tabController,
                    indicatorColor: AppColors.orange,
                    indicatorWeight: 3,
                    labelColor: Colors.white,
                    unselectedLabelColor: Colors.white.withValues(alpha: 0.68),
                    labelStyle: AppTypography.heading(15, color: Colors.white),
                    tabs: const [
                      Tab(text: 'UPDATES'),
                      Tab(text: 'PRICE SHEETS'),
                    ],
                  ),
                ],
              ),
            ),

            if (_regions.isNotEmpty)
              Container(
                width: double.infinity,
                color: Colors.white,
                padding:
                    const EdgeInsets.symmetric(vertical: 10, horizontal: 16),
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      _regionPill('All Regions', null),
                      ..._regions.map((r) => _regionPill(r, r)),
                    ],
                  ),
                ),
              ),

            Expanded(
              child: TabBarView(
                controller: _tabController,
                children: [
                  _buildUpdatesTab(),
                  _buildPriceSheetsTab(downloadService),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _regionPill(String label, String? region) {
    final selected = _selectedRegion == region;
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: GestureDetector(
        onTap: () {
          setState(() => _selectedRegion = region);
          _loadUpdates();
          _loadSheets();
        },
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
          decoration: BoxDecoration(
            color: selected ? AppColors.blue : Colors.white,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: selected ? AppColors.blue : AppColors.border,
            ),
          ),
          child: Text(
            label,
            style: AppTypography.body(
              11.5,
              color: selected ? Colors.white : const Color(0xFF555555),
              weight: FontWeight.w600,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildUpdatesTab() {
    if (_loadingUpdates) {
      return const Center(
        child: CircularProgressIndicator(color: AppColors.blue),
      );
    }

    if (_updatesError != null) {
      return _errorState(_updatesError!, _loadUpdates);
    }

    final visible = _selectedRegion == null
        ? _updates
        : _updates.where((u) => u.region == _selectedRegion).toList();

    if (visible.isEmpty) {
      return _emptyState(
        icon: Icons.price_change_outlined,
        title: _updatesPending
            ? 'Pricing updates awaiting backend integration'
            : 'No pricing updates available',
        subtitle: _updatesPending
            ? 'The pricing updates endpoint (/api/v1/distributor/pricing-updates) is not yet available.'
            : 'Authorized regional pricing adjustments will appear here once published.',
        onRefresh: _loadUpdates,
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: visible.length,
      itemBuilder: (context, index) {
        final item = visible[index];
        final unconfirmed = !item.isConfirmed || !item.hasCompletePrice;

        return Container(
          margin: const EdgeInsets.only(bottom: 12),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: AppColors.border),
          ),
          child: Material(
            color: Colors.transparent,
            borderRadius: BorderRadius.circular(16),
            child: InkWell(
              borderRadius: BorderRadius.circular(16),
              onTap: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => PricingDetailScreen(item: item),
                  ),
                );
              },
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        if (item.region.isNotEmpty)
                          _badge(
                            item.region,
                            bg: AppColors.lightBlue,
                            fg: AppColors.blue,
                          ),
                        if (item.currency.isNotEmpty)
                          _badge(
                            item.currency,
                            bg: const Color(0xFFF3F4F6),
                            fg: AppColors.text,
                          ),
                        if (unconfirmed)
                          _badge(
                            'Provisional / Incomplete',
                            bg: const Color(0xFFFFFBEB),
                            fg: const Color(0xFFB45309),
                          ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            item.productName,
                            style: AppTypography.heading(
                              18,
                              color: AppColors.blue,
                            ),
                          ),
                        ),
                        Text(
                          item.hasCompletePrice ? item.displayPrice : 'Pending',
                          style: AppTypography.heading(
                            18,
                            color: unconfirmed
                                ? AppColors.muted
                                : AppColors.text,
                          ),
                        ),
                      ],
                    ),
                    if (item.effectiveDate != null &&
                        item.effectiveDate!.trim().isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Text(
                        'Effective: ${item.effectiveDate!.split('T').first}',
                        style: AppTypography.body(11, color: AppColors.muted),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildPriceSheetsTab(DocumentDownloadService service) {
    if (_loadingSheets) {
      return const Center(
        child: CircularProgressIndicator(color: AppColors.blue),
      );
    }

    if (_sheetsError != null) {
      return _errorState(_sheetsError!, _loadSheets);
    }

    final visible = _selectedRegion == null
        ? _sheets
        : _sheets.where((s) => s.region == _selectedRegion).toList();

    if (visible.isEmpty) {
      return _emptyState(
        icon: Icons.description_outlined,
        title: _sheetsPending
            ? 'Price sheets awaiting backend integration'
            : 'No price sheets available',
        subtitle: _sheetsPending
            ? 'The price sheets endpoint (/api/v1/distributor/price-sheets) is not yet available.'
            : 'Authorized distributor price sheet PDFs and schedules will appear here.',
        onRefresh: _loadSheets,
      );
    }

    return ListenableBuilder(
      listenable: service,
      builder: (context, _) => ListView.builder(
        padding: const EdgeInsets.all(16),
        itemCount: visible.length,
        itemBuilder: (context, index) {
          final sheet = visible[index];
          final doc = sheet.toDocument();
          final downloading = service.isDownloading(doc.id);
          final downloaded = service.isDownloaded(doc.id);
          final progress = service.progressStateFor(doc.id);

          return Container(
            margin: const EdgeInsets.only(bottom: 12),
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: AppColors.border),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    if (sheet.region.isNotEmpty)
                      _badge(
                        sheet.region,
                        bg: AppColors.lightBlue,
                        fg: AppColors.blue,
                      ),
                    if (sheet.currency.isNotEmpty)
                      _badge(
                        sheet.currency,
                        bg: const Color(0xFFF3F4F6),
                        fg: AppColors.text,
                      ),
                    _badge(
                      '${sheet.format} · ${sheet.fileSize}',
                      bg: const Color(0xFFF3F4F6),
                      fg: AppColors.textSubtle,
                    ),
                    if (!sheet.isAuthorized)
                      _badge(
                        sheet.accessLabel ?? 'Restricted',
                        bg: const Color(0xFFFEE2E2),
                        fg: const Color(0xFFDC2626),
                      ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  sheet.title,
                  style: AppTypography.heading(18, color: AppColors.blue),
                ),
                if (sheet.effectiveDate != null &&
                    sheet.effectiveDate!.trim().isNotEmpty) ...[
                  const SizedBox(height: 3),
                  Text(
                    'Effective: ${sheet.effectiveDate!.split('T').first}',
                    style: AppTypography.body(11, color: AppColors.muted),
                  ),
                ],
                if (downloading) ...[
                  const SizedBox(height: 10),
                  LinearProgressIndicator(
                    value: progress.progress,
                    minHeight: 5,
                    backgroundColor: AppColors.lightBlue,
                    valueColor:
                        const AlwaysStoppedAnimation<Color>(AppColors.orange),
                  ),
                ],
                if (!sheet.isAvailable && !downloaded) ...[
                  const SizedBox(height: 10),
                  Text(
                    'Download file is currently unavailable.',
                    style: AppTypography.body(11.5, color: AppColors.muted),
                  ),
                ] else ...[
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: ElevatedButton.icon(
                          onPressed: (!sheet.isAuthorized || downloading)
                              ? null
                              : () => downloaded
                                  ? _openSheet(sheet, service)
                                  : _downloadSheet(sheet, service),
                          icon: Icon(
                            downloaded
                                ? Icons.open_in_new
                                : Icons.download_outlined,
                            size: 16,
                          ),
                          label: Text(
                            downloading
                                ? 'DOWNLOADING...'
                                : (downloaded ? 'OPEN SHEET' : 'DOWNLOAD'),
                          ),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppColors.blue,
                            foregroundColor: Colors.white,
                            elevation: 0,
                          ),
                        ),
                      ),
                      if (downloaded) ...[
                        const SizedBox(width: 8),
                        OutlinedButton.icon(
                          onPressed: () => _shareSheet(sheet, service),
                          icon: const Icon(Icons.share_outlined, size: 16),
                          label: const Text('Share'),
                        ),
                      ],
                    ],
                  ),
                ],
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _badge(String label, {required Color bg, required Color fg}) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        label,
        style: AppTypography.body(10.5, color: fg, weight: FontWeight.w700),
      ),
    );
  }

  Widget _errorState(String msg, VoidCallback onRetry) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.error_outline,
                size: 46, color: AppColors.textSubtle),
            const SizedBox(height: 12),
            Text(
              msg,
              textAlign: TextAlign.center,
              style: AppTypography.body(13, color: AppColors.textSubtle),
            ),
            const SizedBox(height: 16),
            ElevatedButton.icon(
              onPressed: onRetry,
              icon: const Icon(Icons.refresh, size: 16),
              label: const Text('Retry'),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.blue,
                foregroundColor: Colors.white,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _emptyState({
    required IconData icon,
    required String title,
    required String subtitle,
    required VoidCallback onRefresh,
  }) {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 60,
              height: 60,
              decoration: const BoxDecoration(
                color: AppColors.lightBlue,
                shape: BoxShape.circle,
              ),
              child: Icon(icon, size: 30, color: AppColors.blue),
            ),
            const SizedBox(height: 14),
            Text(
              title,
              textAlign: TextAlign.center,
              style: AppTypography.body(
                14,
                color: AppColors.text,
                weight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              subtitle,
              textAlign: TextAlign.center,
              style: AppTypography.body(12, color: AppColors.muted),
            ),
            const SizedBox(height: 16),
            OutlinedButton.icon(
              onPressed: onRefresh,
              icon: const Icon(Icons.refresh, size: 16),
              label: const Text('Refresh'),
            ),
          ],
        ),
      ),
    );
  }
}
