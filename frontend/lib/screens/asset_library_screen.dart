import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/utils/ui_feedback.dart';
import '../models/brand_asset.dart';
import '../repositories/asset_repository.dart';
import '../services/document_download_service.dart';
import '../state/app_state.dart';
import '../theme/colors.dart';
import '../theme/typography.dart';
import 'asset_detail_screen.dart';

class AssetLibraryScreen extends StatefulWidget {
  final AssetRepository? assetRepository;
  final DocumentDownloadService? downloadService;
  final AssetCategory? initialCategory;

  const AssetLibraryScreen({
    super.key,
    this.assetRepository,
    this.downloadService,
    this.initialCategory,
  });

  @override
  State<AssetLibraryScreen> createState() => _AssetLibraryScreenState();
}

class _AssetLibraryScreenState extends State<AssetLibraryScreen> {
  final TextEditingController _searchController = TextEditingController();
  late final AssetRepository _repo = widget.assetRepository ?? AssetRepository();

  AssetCategory? _selectedCategory;
  String _query = '';
  bool _loading = true;
  bool _integrationPending = false;
  String? _errorMessage;
  List<BrandAsset> _assets = [];

  @override
  void initState() {
    super.initState();
    _selectedCategory = widget.initialCategory;
    WidgetsBinding.instance.addPostFrameCallback((_) => _loadAssets());
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _loadAssets() async {
    if (!mounted) return;
    setState(() {
      _loading = true;
      _errorMessage = null;
    });

    try {
      final result = await _repo.getAssets(
        category: _selectedCategory,
        query: _query,
      );
      if (!mounted) return;
      setState(() {
        _assets = result.assets;
        _integrationPending = result.isIntegrationPending;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _errorMessage = CamsoFeedback.sanitizeError(e);
        _loading = false;
      });
    }
  }

  Future<void> _handleDownloadOrOpen(
    BrandAsset asset,
    DocumentDownloadService service,
  ) async {
    if (!asset.isAuthorized) {
      _showSnack(
        'Access restricted (${asset.accessLabel ?? 'Authorized account required'}).',
        isError: true,
      );
      return;
    }

    final useBundle = asset.category == AssetCategory.launchKits &&
        asset.hasBundleDownload &&
        (asset.downloadUrl == null || asset.downloadUrl!.isEmpty);
    final doc = asset.toDocument(useBundle: useBundle);
    final directUrl = useBundle
        ? asset.bundleDownloadUrl
        : (asset.downloadUrl?.trim().isNotEmpty == true
            ? asset.downloadUrl
            : (asset.variants.isNotEmpty
                ? asset.variants.first.downloadUrl
                : null));

    if (service.isDownloading(doc.id) || service.isOpening(doc.id)) return;

    final state = context.read<AppState>();
    if (service.isDownloaded(doc.id)) {
      final res = await service.openDocument(
        doc,
        repository: state.documentRepository,
        canView: asset.isAuthorized,
        resolveUrlOverride: () => _repo.resolveDownloadUrl(
          assetId: asset.id,
          directUrl: directUrl,
        ),
      );
      if (!mounted) return;
      if (!res.success) {
        _showSnack(res.message, isError: true);
      }
      return;
    }

    if (directUrl == null &&
        asset.category == AssetCategory.launchKits &&
        asset.kitItems.isNotEmpty) {
      // Launch kit without single bundle URL -> open detail to download included items
      _openDetails(asset);
      return;
    }

    final res = await service.downloadDocument(
      doc,
      repository: state.documentRepository,
      canDownload: asset.isAuthorized,
      resolveUrlOverride: () => _repo.resolveDownloadUrl(
        assetId: asset.id,
        directUrl: directUrl,
      ),
    );
    if (!mounted) return;
    _showSnack(res.message, isError: !res.success);
  }

  void _openDetails(BrandAsset asset) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => AssetDetailScreen(
          asset: asset,
          assetRepository: _repo,
          downloadService: widget.downloadService,
        ),
      ),
    );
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

  List<BrandAsset> _filteredLocalAssets() {
    final q = _query.trim().toLowerCase();
    return _assets.where((a) {
      if (_selectedCategory != null && a.category != _selectedCategory) {
        return false;
      }
      if (q.isEmpty) return true;
      return a.title.toLowerCase().contains(q) ||
          a.description.toLowerCase().contains(q) ||
          a.format.toLowerCase().contains(q) ||
          (a.campaignName?.toLowerCase().contains(q) ?? false) ||
          (a.kitGroup?.toLowerCase().contains(q) ?? false);
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final service = widget.downloadService ?? state.documentDownloadService;
    final filtered = _filteredLocalAssets();

    return Scaffold(
      backgroundColor: AppColors.bg,
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            // Header
            Container(
              width: double.infinity,
              color: AppColors.blue,
              padding: const EdgeInsets.fromLTRB(16, 10, 20, 18),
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
                          icon: const Icon(Icons.arrow_back,
                              color: Colors.white),
                        ),
                        const SizedBox(width: 10),
                      ],
                      Expanded(
                        child: Text(
                          'ASSET LIBRARY',
                          style: AppTypography.heading(
                            24,
                            color: Colors.white,
                            weight: FontWeight.w800,
                          ).copyWith(letterSpacing: 1.2),
                        ),
                      ),
                      IconButton(
                        tooltip: 'Refresh assets',
                        onPressed: _loading ? null : _loadAssets,
                        icon: const Icon(Icons.refresh, color: Colors.white),
                      ),
                    ],
                  ),
                  Padding(
                    padding: EdgeInsets.only(
                        left: Navigator.of(context).canPop() ? 34 : 0),
                    child: Text(
                      'Brand logos, marketing assets, campaigns, launch kits & decks',
                      style: AppTypography.body(
                        11.5,
                        color: Colors.white.withValues(alpha: 0.78),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),

                  // Search field
                  Container(
                    height: 46,
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          Icons.search,
                          size: 18,
                          color: Colors.white.withValues(alpha: 0.8),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: TextField(
                            controller: _searchController,
                            onChanged: (v) => setState(() => _query = v),
                            onSubmitted: (_) => _loadAssets(),
                            style:
                                AppTypography.body(13, color: Colors.white),
                            cursorColor: Colors.white,
                            decoration: InputDecoration(
                              border: InputBorder.none,
                              hintText: 'Search logos, campaigns, kits, decks…',
                              hintStyle: AppTypography.body(
                                12.5,
                                color: Colors.white.withValues(alpha: 0.6),
                              ),
                            ),
                          ),
                        ),
                        if (_query.isNotEmpty)
                          GestureDetector(
                            onTap: () {
                              _searchController.clear();
                              setState(() => _query = '');
                            },
                            child: Icon(
                              Icons.close,
                              size: 17,
                              color: Colors.white.withValues(alpha: 0.75),
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),

            Container(height: 2, color: AppColors.orange),

            // Category Tabs
            Container(
              width: double.infinity,
              color: Colors.white,
              padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 16),
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    _categoryPill('All', null),
                    const SizedBox(width: 8),
                    ...AssetCategory.values.map(
                      (cat) => Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: _categoryPill(cat.label, cat),
                      ),
                    ),
                  ],
                ),
              ),
            ),

            Container(height: 1, color: AppColors.border),

            // Body
            Expanded(
              child: _loading
                  ? const Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          CircularProgressIndicator(color: AppColors.blue),
                          SizedBox(height: 12),
                          Text('Loading asset library...'),
                        ],
                      ),
                    )
                  : _errorMessage != null
                      ? _buildErrorState()
                      : filtered.isEmpty
                          ? _buildEmptyState()
                          : _buildAssetList(filtered, service),
            ),
          ],
        ),
      ),
    );
  }

  Widget _categoryPill(String label, AssetCategory? cat) {
    final selected = _selectedCategory == cat;
    return GestureDetector(
      onTap: () {
        setState(() => _selectedCategory = cat);
        _loadAssets();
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
    );
  }

  Widget _buildAssetList(
    List<BrandAsset> assets,
    DocumentDownloadService service,
  ) {
    // Group Campaign Material by campaignName or Launch Kits by kitGroup when appropriate
    if (_selectedCategory == AssetCategory.campaigns) {
      return _buildGroupedList(
        assets: assets,
        service: service,
        groupBy: (a) => (a.campaignName?.isNotEmpty == true)
            ? a.campaignName!
            : 'Campaign Resources',
      );
    }

    if (_selectedCategory == AssetCategory.launchKits) {
      return _buildGroupedList(
        assets: assets,
        service: service,
        groupBy: (a) =>
            (a.kitGroup?.isNotEmpty == true) ? a.kitGroup! : 'Product Launch Kits',
      );
    }

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        if (_selectedCategory == AssetCategory.logos)
          Container(
            margin: const EdgeInsets.only(bottom: 12),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: AppColors.lightBlue,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: const Color(0xFFC8CEDF)),
            ),
            child: Row(
              children: [
                const Icon(Icons.verified_outlined,
                    size: 18, color: AppColors.blue),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Official public-facing CAMSO brand logos in approved formats.',
                    style: AppTypography.body(11.5,
                        color: AppColors.blue, weight: FontWeight.w600),
                  ),
                ),
              ],
            ),
          ),
        ...assets.map((asset) => _assetCard(asset, service)),
      ],
    );
  }

  Widget _buildGroupedList({
    required List<BrandAsset> assets,
    required DocumentDownloadService service,
    required String Function(BrandAsset) groupBy,
  }) {
    final grouped = <String, List<BrandAsset>>{};
    for (final a in assets) {
      final key = groupBy(a);
      grouped.putIfAbsent(key, () => []).add(a);
    }

    return ListView(
      padding: const EdgeInsets.all(16),
      children: grouped.entries.expand((entry) {
        return [
          Padding(
            padding: const EdgeInsets.only(bottom: 8, top: 4),
            child: Text(
              entry.key.toUpperCase(),
              style: AppTypography.heading(14, color: AppColors.navy),
            ),
          ),
          ...entry.value.map((a) => _assetCard(a, service)),
          const SizedBox(height: 8),
        ];
      }).toList(),
    );
  }

  Widget _assetCard(BrandAsset asset, DocumentDownloadService service) {
    final useBundle = asset.category == AssetCategory.launchKits &&
        asset.hasBundleDownload &&
        (asset.downloadUrl == null || asset.downloadUrl!.isEmpty);
    final doc = asset.toDocument(useBundle: useBundle);
    final pState = service.progressStateFor(doc.id);
    final isDownloading = pState.state == DownloadTaskState.downloading;
    final isDownloaded = service.isDownloaded(doc.id);
    final hasFileAction = asset.isAvailable ||
        asset.hasBundleDownload ||
        (asset.category == AssetCategory.launchKits && asset.kitItems.isNotEmpty);

    return Card(
      elevation: 0,
      margin: const EdgeInsets.only(bottom: 10),
      color: Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: const BorderSide(color: AppColors.border),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: () => _openDetails(asset),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Preview / Format Box
              _cardLeadingPreview(asset),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      asset.title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.body(
                        13.5,
                        color: AppColors.text,
                        weight: FontWeight.w700,
                      ),
                    ),
                    if (asset.description.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Text(
                        asset.description,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: AppTypography.body(11.5, color: AppColors.muted),
                      ),
                    ],
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 6,
                      runSpacing: 4,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        _smallBadge(
                          asset.categoryLabel,
                          bg: AppColors.lightBlue,
                          fg: AppColors.blue,
                        ),
                        _smallBadge(
                          asset.format,
                          bg: const Color(0xFFF2F4F8),
                          fg: AppColors.text,
                        ),
                        if (asset.fileSize != '—')
                          Text(
                            asset.fileSize,
                            style:
                                AppTypography.body(10.5, color: AppColors.muted),
                          ),
                        if (asset.variants.isNotEmpty)
                          _smallBadge(
                            '${asset.variants.length} formats',
                            bg: const Color(0xFFECFDF5),
                            fg: const Color(0xFF059669),
                          ),
                        if (asset.kitItems.isNotEmpty)
                          _smallBadge(
                            '${asset.kitItems.length} files',
                            bg: const Color(0xFFFEF0E7),
                            fg: AppColors.orange,
                          ),
                        if (!asset.isAuthorized)
                          _smallBadge(
                            asset.accessLabel ?? 'Restricted',
                            bg: const Color(0xFFFEE2E2),
                            fg: const Color(0xFFDC2626),
                          ),
                        if (isDownloaded)
                          _smallBadge(
                            'Saved',
                            bg: const Color(0xFFECFDF5),
                            fg: const Color(0xFF059669),
                          ),
                        if (isDownloading)
                          Text(
                            pState.progress != null
                                ? '${(pState.progress! * 100).round()}%'
                                : 'Downloading...',
                            style: AppTypography.body(
                              10.5,
                              color: AppColors.blue,
                              weight: FontWeight.w700,
                            ),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Tooltip(
                message: !asset.isAuthorized
                    ? 'Restricted asset'
                    : (!hasFileAction
                        ? 'File unavailable'
                        : (isDownloaded
                            ? 'Open ${asset.title}'
                            : 'Download ${asset.title}')),
                child: Material(
                  color: isDownloaded
                      ? AppColors.lightBlue
                      : const Color(0xFFF2F4F8),
                  shape: const CircleBorder(),
                  child: InkWell(
                    customBorder: const CircleBorder(),
                    onTap: !hasFileAction
                        ? null
                        : () => _handleDownloadOrOpen(asset, service),
                    child: SizedBox(
                      width: 36,
                      height: 36,
                      child: Center(
                        child: isDownloading
                            ? SizedBox(
                                width: 16,
                                height: 16,
                                child: CircularProgressIndicator(
                                  value: pState.progress,
                                  strokeWidth: 2,
                                  color: AppColors.blue,
                                ),
                              )
                            : Icon(
                                !asset.isAuthorized
                                    ? Icons.lock_outline
                                    : (!hasFileAction
                                        ? Icons.block
                                        : (isDownloaded
                                            ? Icons.open_in_new
                                            : Icons.download_outlined)),
                                size: 17,
                                color: !asset.isAuthorized
                                    ? const Color(0xFFDC2626)
                                    : (isDownloaded
                                        ? AppColors.blue
                                        : const Color(0xFF6B7280)),
                              ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _cardLeadingPreview(BrandAsset asset) {
    final preview = asset.effectivePreviewUrl;
    if (preview != null && !asset.isUnsupportedPreviewFormat) {
      return ClipRRect(
        borderRadius: BorderRadius.circular(12),
        child: Container(
          width: 52,
          height: 52,
          color: AppColors.lightBlue,
          child: Image.network(
            preview,
            fit: BoxFit.cover,
            errorBuilder: (_, __, ___) => _formatSquare(asset),
          ),
        ),
      );
    }
    return _formatSquare(asset);
  }

  Widget _formatSquare(BrandAsset asset) {
    return Container(
      width: 52,
      height: 52,
      decoration: BoxDecoration(
        color: AppColors.blue,
        borderRadius: BorderRadius.circular(12),
      ),
      alignment: Alignment.center,
      child: Text(
        asset.format.length > 4
            ? asset.format.substring(0, 4)
            : asset.format,
        style: const TextStyle(
          color: Colors.white,
          fontFamily: 'Barlow Condensed',
          fontSize: 14,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }

  Widget _smallBadge(String label, {required Color bg, required Color fg}) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(4),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: fg,
          fontSize: 10,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }

  Widget _buildErrorState() {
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
              _errorMessage!,
              textAlign: TextAlign.center,
              style: AppTypography.body(13, color: AppColors.textSubtle),
            ),
            const SizedBox(height: 16),
            ElevatedButton.icon(
              onPressed: _loadAssets,
              icon: const Icon(Icons.refresh, size: 16),
              label: const Text('Retry'),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.blue,
                foregroundColor: Colors.white,
                elevation: 0,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildEmptyState() {
    final catLabel = _selectedCategory?.label ?? 'Asset Library';
    final title = _integrationPending
        ? 'Asset Library awaiting backend integration'
        : (_query.trim().isNotEmpty
            ? 'No matching assets found'
            : 'No $catLabel assets available');
    final subtitle = _integrationPending
        ? 'The backend asset endpoint (/api/v1/assets) is not yet available. Logos, marketing assets, campaign materials, launch kits, and sales presentations will appear here once connected.'
        : (_query.trim().isNotEmpty
            ? 'Try adjusting your search query or switching categories.'
            : 'There are currently no published items in $catLabel.');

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
              child: const Icon(
                Icons.perm_media_outlined,
                size: 28,
                color: AppColors.blue,
              ),
            ),
            const SizedBox(height: 14),
            Text(
              title,
              textAlign: TextAlign.center,
              style: AppTypography.body(14,
                  color: AppColors.text, weight: FontWeight.w700),
            ),
            const SizedBox(height: 6),
            Text(
              subtitle,
              textAlign: TextAlign.center,
              style: AppTypography.body(12, color: AppColors.muted),
            ),
            const SizedBox(height: 16),
            OutlinedButton.icon(
              onPressed: _loadAssets,
              icon: const Icon(Icons.refresh, size: 16),
              label: const Text('Refresh'),
              style: OutlinedButton.styleFrom(
                foregroundColor: AppColors.blue,
                side: const BorderSide(color: AppColors.border),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
