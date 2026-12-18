import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/brand_asset.dart';
import '../models/document.dart';
import '../repositories/asset_repository.dart';
import '../services/document_download_service.dart';
import '../state/app_state.dart';
import '../theme/colors.dart';
import '../theme/typography.dart';
import 'video_player_screen.dart';

class AssetDetailScreen extends StatefulWidget {
  final BrandAsset asset;
  final AssetRepository? assetRepository;
  final DocumentDownloadService? downloadService;

  const AssetDetailScreen({
    super.key,
    required this.asset,
    this.assetRepository,
    this.downloadService,
  });

  @override
  State<AssetDetailScreen> createState() => _AssetDetailScreenState();
}

class _AssetDetailScreenState extends State<AssetDetailScreen> {
  late final AssetRepository _assetRepo =
      widget.assetRepository ?? AssetRepository();
  bool _sharing = false;

  Future<void> _downloadItem({
    required Document doc,
    required DocumentDownloadService service,
    required String? directUrl,
    required String? assetIdForApi,
    required bool isAuthorized,
  }) async {
    if (!isAuthorized) {
      _showSnack(
        'Access restricted (${widget.asset.accessLabel ?? 'Authorized users only'}).',
        isError: true,
      );
      return;
    }

    final state = context.read<AppState>();
    final result = await service.downloadDocument(
      doc,
      repository: state.documentRepository,
      canDownload: isAuthorized,
      resolveUrlOverride: () async {
        if (assetIdForApi != null && assetIdForApi.isNotEmpty) {
          return _assetRepo.resolveDownloadUrl(
            assetId: assetIdForApi,
            directUrl: directUrl,
          );
        }
        if (directUrl != null && directUrl.trim().isNotEmpty) {
          return directUrl.trim();
        }
        throw const AssetException('Download URL is unavailable.');
      },
    );

    if (!mounted) return;
    _showSnack(result.message, isError: !result.success);
  }

  Future<void> _openItem({
    required Document doc,
    required DocumentDownloadService service,
    required String? directUrl,
    required String? assetIdForApi,
    required bool isAuthorized,
  }) async {
    if (!isAuthorized) {
      _showSnack('Access restricted.', isError: true);
      return;
    }

    final state = context.read<AppState>();
    if (doc.isVideo) {
      final entry = service.getDownloadedEntry(doc.id);
      if (entry != null && await service.verifyLocalFile(doc.id)) {
        if (!mounted) return;
        await Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => VideoPlayerScreen(
              title: doc.title,
              videoSource: entry.localPath,
              isOffline: true,
              description: doc.description,
            ),
          ),
        );
        return;
      }
      try {
        final url = assetIdForApi != null && assetIdForApi.isNotEmpty
            ? await _assetRepo.resolveDownloadUrl(
                assetId: assetIdForApi,
                directUrl: directUrl,
              )
            : (directUrl ?? '');
        if (!mounted) return;
        await Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => VideoPlayerScreen(
              title: doc.title,
              videoSource: url,
              isOffline: false,
              description: doc.description,
            ),
          ),
        );
      } catch (e) {
        if (!mounted) return;
        _showSnack(e.toString(), isError: true);
      }
      return;
    }

    final result = await service.openDocument(
      doc,
      repository: state.documentRepository,
      canView: isAuthorized,
      resolveUrlOverride: () async {
        if (assetIdForApi != null && assetIdForApi.isNotEmpty) {
          return _assetRepo.resolveDownloadUrl(
            assetId: assetIdForApi,
            directUrl: directUrl,
          );
        }
        if (directUrl != null && directUrl.trim().isNotEmpty) {
          return directUrl.trim();
        }
        throw const AssetException('Asset URL is unavailable.');
      },
    );

    if (!mounted) return;
    if (!result.success) {
      _showSnack(result.message, isError: true);
    }
  }

  Future<void> _sharePrimary(
    Document doc,
    DocumentDownloadService service,
  ) async {
    final state = context.read<AppState>();
    setState(() => _sharing = true);
    final result = await service.shareDocument(
      doc,
      repository: state.documentRepository,
      canView: widget.asset.isAuthorized,
      resolveUrlOverride: () => _assetRepo.resolveDownloadUrl(
        assetId: widget.asset.id,
        directUrl: widget.asset.downloadUrl,
      ),
    );
    if (!mounted) return;
    setState(() => _sharing = false);
    if (!result.success) {
      _showSnack(result.message, isError: true);
    }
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
    final service = widget.downloadService ?? state.documentDownloadService;
    final asset = widget.asset;
    final primaryDoc = asset.toDocument(
      useBundle: asset.category == AssetCategory.launchKits &&
          asset.hasBundleDownload &&
          (asset.downloadUrl == null || asset.downloadUrl!.isEmpty),
    );

    final progressState = service.progressStateFor(primaryDoc.id);
    final downloading = progressState.state == DownloadTaskState.downloading;
    final downloaded = service.isDownloaded(primaryDoc.id);
    final isOpening = service.isOpening(primaryDoc.id);
    final failed =
        progressState.state == DownloadTaskState.failed && !downloaded;
    final canDownloadPrimary = asset.isAuthorized &&
        ((asset.downloadUrl != null && asset.downloadUrl!.trim().isNotEmpty) ||
            asset.hasBundleDownload);

    return Scaffold(
      backgroundColor: AppColors.bg,
      appBar: AppBar(
        backgroundColor: AppColors.blue,
        foregroundColor: Colors.white,
        title: Text(
          'ASSET DETAILS',
          style: AppTypography.heading(21, color: Colors.white),
        ),
        actions: [
          if (asset.isAuthorized && canDownloadPrimary)
            IconButton(
              tooltip: 'Share asset',
              onPressed:
                  _sharing ? null : () => _sharePrimary(primaryDoc, service),
              icon: const Icon(Icons.share_outlined, color: Colors.white),
            ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          // Main Asset Card
          Container(
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: AppColors.border),
            ),
            clipBehavior: Clip.antiAlias,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildPreviewHeader(asset),
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: [
                          _tagPill(
                            asset.categoryLabel,
                            bg: AppColors.lightBlue,
                            fg: AppColors.blue,
                          ),
                          _tagPill(
                            asset.format,
                            bg: const Color(0xFFF2F4F8),
                            fg: AppColors.text,
                          ),
                          if (asset.campaignName != null &&
                              asset.campaignName!.isNotEmpty)
                            _tagPill(
                              asset.campaignName!,
                              bg: const Color(0xFFFEF0E7),
                              fg: AppColors.orange,
                            ),
                          if (asset.kitGroup != null &&
                              asset.kitGroup!.isNotEmpty)
                            _tagPill(
                              asset.kitGroup!,
                              bg: const Color(0xFFECFDF5),
                              fg: const Color(0xFF059669),
                            ),
                          if (!asset.isAuthorized)
                            _tagPill(
                              asset.accessLabel ?? 'Restricted',
                              bg: const Color(0xFFFEE2E2),
                              fg: const Color(0xFFDC2626),
                            ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Text(
                        asset.title,
                        style: AppTypography.heading(22, color: AppColors.blue),
                      ),
                      if (asset.description.isNotEmpty) ...[
                        const SizedBox(height: 8),
                        Text(
                          asset.description,
                          style: AppTypography.body(
                            12.5,
                            color: const Color(0xFF4B5563),
                          ),
                        ),
                      ],
                      const SizedBox(height: 16),
                      GridView.count(
                        crossAxisCount: 2,
                        crossAxisSpacing: 10,
                        mainAxisSpacing: 10,
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        mainAxisExtent: 58,
                        children: [
                          _metaBox('CATEGORY', asset.categoryLabel),
                          _metaBox('FILE TYPE', asset.format),
                          _metaBox('FILE SIZE', asset.fileSize),
                          _metaBox(
                            'VERSION / DATE',
                            asset.updatedAt.isNotEmpty
                                ? 'v${asset.version} · ${asset.updatedAt}'
                                : 'v${asset.version}',
                          ),
                        ],
                      ),

                      if (!asset.isAuthorized) ...[
                        const SizedBox(height: 14),
                        _statusNotice(
                          icon: Icons.lock_outline,
                          bg: const Color(0xFFFEF2F2),
                          border: const Color(0xFFFCA5A5),
                          fg: const Color(0xFF991B1B),
                          text:
                              'Restricted asset (${asset.accessLabel ?? 'Unauthorized'}). Sign in with an authorized account or contact CAMSO marketing support.',
                        ),
                      ],

                      if (!canDownloadPrimary &&
                          asset.variants.isEmpty &&
                          asset.kitItems.isEmpty) ...[
                        const SizedBox(height: 14),
                        _statusNotice(
                          icon: Icons.info_outline,
                          bg: const Color(0xFFFFFBEB),
                          border: const Color(0xFFFCD34D),
                          fg: const Color(0xFF92400E),
                          text:
                              'Download file is currently unavailable for this asset.',
                        ),
                      ],

                      if (downloading) ...[
                        const SizedBox(height: 14),
                        _progressBanner(progressState),
                      ] else if (downloaded) ...[
                        const SizedBox(height: 14),
                        _statusNotice(
                          icon: Icons.offline_pin,
                          bg: const Color(0xFFECFDF5),
                          border: const Color(0xFFA7F3D0),
                          fg: const Color(0xFF065F46),
                          text: 'Saved on device. Ready to open or share.',
                        ),
                      ] else if (failed &&
                          progressState.errorMessage != null) ...[
                        const SizedBox(height: 14),
                        _statusNotice(
                          icon: Icons.error_outline,
                          bg: const Color(0xFFFEF2F2),
                          border: const Color(0xFFFCA5A5),
                          fg: const Color(0xFF991B1B),
                          text: progressState.errorMessage!,
                        ),
                      ],

                      if (canDownloadPrimary || downloaded) ...[
                        const SizedBox(height: 16),
                        SizedBox(
                          width: double.infinity,
                          height: 48,
                          child: ElevatedButton.icon(
                            onPressed: (!asset.isAuthorized ||
                                    downloading ||
                                    isOpening)
                                ? null
                                : () {
                                    if (downloaded) {
                                      _openItem(
                                        doc: primaryDoc,
                                        service: service,
                                        directUrl: asset.hasBundleDownload &&
                                                (asset.downloadUrl == null ||
                                                    asset.downloadUrl!.isEmpty)
                                            ? asset.bundleDownloadUrl
                                            : asset.downloadUrl,
                                        assetIdForApi: asset.id,
                                        isAuthorized: asset.isAuthorized,
                                      );
                                    } else {
                                      _downloadItem(
                                        doc: primaryDoc,
                                        service: service,
                                        directUrl: asset.hasBundleDownload &&
                                                (asset.downloadUrl == null ||
                                                    asset.downloadUrl!.isEmpty)
                                            ? asset.bundleDownloadUrl
                                            : asset.downloadUrl,
                                        assetIdForApi: asset.id,
                                        isAuthorized: asset.isAuthorized,
                                      );
                                    }
                                  },
                            icon: Icon(
                              downloaded
                                  ? Icons.open_in_new
                                  : Icons.download_outlined,
                              size: 18,
                            ),
                            label: Text(
                              downloading
                                  ? 'DOWNLOADING...'
                                  : (isOpening
                                      ? 'OPENING...'
                                      : (downloaded
                                          ? 'OPEN ASSET'
                                          : (asset.category ==
                                                      AssetCategory
                                                          .launchKits &&
                                                  asset.hasBundleDownload
                                              ? 'DOWNLOAD COMPLETE KIT'
                                              : 'DOWNLOAD ASSET'))),
                              style: const TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: AppColors.blue,
                              foregroundColor: Colors.white,
                              disabledBackgroundColor: AppColors.lightBlue,
                              disabledForegroundColor: AppColors.blue,
                              elevation: 0,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                            ),
                          ),
                        ),
                        if (downloaded) ...[
                          const SizedBox(height: 10),
                          Row(
                            children: [
                              Expanded(
                                child: OutlinedButton.icon(
                                  onPressed: () => service
                                      .removeDownloadedDocument(primaryDoc.id),
                                  icon: const Icon(Icons.delete_outline,
                                      size: 16),
                                  label: const Text('Remove Offline',
                                      style: TextStyle(fontSize: 12)),
                                  style: OutlinedButton.styleFrom(
                                    foregroundColor: const Color(0xFFDC2626),
                                    side: const BorderSide(
                                        color: AppColors.border),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(10),
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: OutlinedButton.icon(
                                  onPressed: _sharing
                                      ? null
                                      : () => _sharePrimary(
                                          primaryDoc, service),
                                  icon:
                                      const Icon(Icons.share_outlined, size: 16),
                                  label: const Text('Share',
                                      style: TextStyle(fontSize: 12)),
                                  style: OutlinedButton.styleFrom(
                                    foregroundColor: AppColors.blue,
                                    side: const BorderSide(
                                        color: AppColors.border),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(10),
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),

          // Logo / Format Variants
          if (asset.variants.isNotEmpty) ...[
            const SizedBox(height: 18),
            Text(
              'AVAILABLE FORMATS & VARIANTS',
              style: AppTypography.heading(15, color: AppColors.navy),
            ),
            const SizedBox(height: 8),
            ...asset.variants.map((variant) {
              final vDoc = variant.toDocument(
                parentAssetId: asset.id,
                parentTitle: asset.title,
                category: asset.category,
              );
              return _subFileTile(
                title: variant.label,
                subtitle: '${variant.format} · ${variant.fileSize}',
                doc: vDoc,
                service: service,
                isAvailable: variant.isAvailable,
                isAuthorized: asset.isAuthorized,
                directUrl: variant.downloadUrl,
              );
            }),
          ],

          // Launch Kit Included Resources
          if (asset.kitItems.isNotEmpty) ...[
            const SizedBox(height: 18),
            Text(
              'INCLUDED KIT RESOURCES (${asset.kitItems.length})',
              style: AppTypography.heading(15, color: AppColors.navy),
            ),
            const SizedBox(height: 8),
            ...asset.kitItems.map((item) {
              final kDoc = item.toDocument(parentKitId: asset.id);
              return _subFileTile(
                title: item.title,
                subtitle: '${item.type} · ${item.format} · ${item.fileSize}',
                doc: kDoc,
                service: service,
                isAvailable: item.isAvailable,
                isAuthorized: asset.isAuthorized && item.isAuthorized,
                directUrl: item.downloadUrl,
              );
            }),
          ],
        ],
      ),
    );
  }

  Widget _buildPreviewHeader(BrandAsset asset) {
    final preview = asset.effectivePreviewUrl;
    if (preview != null && !asset.isUnsupportedPreviewFormat) {
      return Container(
        width: double.infinity,
        height: 190,
        color: AppColors.lightBlue,
        padding: const EdgeInsets.all(16),
        child: Image.network(
          preview,
          fit: BoxFit.contain,
          loadingBuilder: (context, child, progress) {
            if (progress == null) return child;
            return const Center(
              child: CircularProgressIndicator(color: AppColors.blue),
            );
          },
          errorBuilder: (_, __, ___) => _fallbackPreview(asset),
        ),
      );
    }

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      color: AppColors.blue,
      child: _fallbackPreview(asset, darkBg: true),
    );
  }

  Widget _fallbackPreview(BrandAsset asset, {bool darkBg = false}) {
    final IconData icon = switch (asset.category) {
      AssetCategory.logos => Icons.verified_outlined,
      AssetCategory.marketing => Icons.campaign_outlined,
      AssetCategory.campaigns => Icons.auto_awesome_outlined,
      AssetCategory.launchKits => Icons.inventory_2_outlined,
      AssetCategory.presentations => Icons.slideshow_outlined,
    };
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Container(
          width: 60,
          height: 60,
          decoration: BoxDecoration(
            color: darkBg
                ? Colors.white.withValues(alpha: 0.16)
                : Colors.white,
            borderRadius: BorderRadius.circular(16),
          ),
          child: Icon(
            icon,
            size: 30,
            color: darkBg ? Colors.white : AppColors.blue,
          ),
        ),
        const SizedBox(height: 10),
        Text(
          asset.isUnsupportedPreviewFormat
              ? 'Preview unsupported for ${asset.format} — download to view'
              : asset.format,
          textAlign: TextAlign.center,
          style: AppTypography.body(
            11.5,
            color: darkBg ? Colors.white.withValues(alpha: 0.9) : AppColors.muted,
            weight: FontWeight.w600,
          ),
        ),
      ],
    );
  }

  Widget _subFileTile({
    required String title,
    required String subtitle,
    required Document doc,
    required DocumentDownloadService service,
    required bool isAvailable,
    required bool isAuthorized,
    required String? directUrl,
  }) {
    final pState = service.progressStateFor(doc.id);
    final isDownloading = pState.state == DownloadTaskState.downloading;
    final isDownloaded = service.isDownloaded(doc.id);

    return Card(
      elevation: 0,
      margin: const EdgeInsets.only(bottom: 8),
      color: Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: const BorderSide(color: AppColors.border),
      ),
      child: ListTile(
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
        leading: Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            color: AppColors.lightBlue,
            borderRadius: BorderRadius.circular(10),
          ),
          alignment: Alignment.center,
          child: Text(
            doc.format,
            style: AppTypography.body(
              10,
              color: AppColors.blue,
              weight: FontWeight.w700,
            ),
          ),
        ),
        title: Text(
          title,
          style: AppTypography.body(12.5, weight: FontWeight.w700),
        ),
        subtitle: Text(
          isAvailable ? subtitle : '$subtitle · File unavailable',
          style: AppTypography.body(11, color: AppColors.muted),
        ),
        trailing: !isAvailable || !isAuthorized
            ? Icon(
                !isAuthorized ? Icons.lock_outline : Icons.block,
                size: 18,
                color: AppColors.muted,
              )
            : isDownloading
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: AppColors.blue,
                    ),
                  )
                : IconButton(
                    tooltip: isDownloaded ? 'Open $title' : 'Download $title',
                    icon: Icon(
                      isDownloaded
                          ? Icons.open_in_new
                          : Icons.download_outlined,
                      color: AppColors.blue,
                    ),
                    onPressed: () {
                      if (isDownloaded) {
                        _openItem(
                          doc: doc,
                          service: service,
                          directUrl: directUrl,
                          assetIdForApi: null,
                          isAuthorized: isAuthorized,
                        );
                      } else {
                        _downloadItem(
                          doc: doc,
                          service: service,
                          directUrl: directUrl,
                          assetIdForApi: null,
                          isAuthorized: isAuthorized,
                        );
                      }
                    },
                  ),
      ),
    );
  }

  Widget _progressBanner(DocumentDownloadProgress progressState) {
    final pct = progressState.progress != null
        ? '${(progressState.progress! * 100).round()}%'
        : null;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.lightBlue,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            pct != null ? 'Downloading ($pct)...' : 'Downloading...',
            style: AppTypography.body(
              11,
              color: AppColors.blue,
              weight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 6),
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              value: progressState.progress,
              minHeight: 5,
              backgroundColor: Colors.white,
              valueColor: const AlwaysStoppedAnimation<Color>(AppColors.blue),
            ),
          ),
        ],
      ),
    );
  }

  Widget _statusNotice({
    required IconData icon,
    required Color bg,
    required Color border,
    required Color fg,
    required String text,
  }) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: border),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 17, color: fg),
          const SizedBox(width: 8),
          Expanded(
            child: Text(text, style: AppTypography.body(11, color: fg)),
          ),
        ],
      ),
    );
  }

  Widget _tagPill(String text, {required Color bg, required Color fg}) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(5),
      ),
      child: Text(
        text,
        style: TextStyle(color: fg, fontSize: 10.5, fontWeight: FontWeight.w600),
      ),
    );
  }

  Widget _metaBox(String label, String value) {
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: AppColors.bg,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(
            label,
            style: AppTypography.body(8,
                color: AppColors.muted, weight: FontWeight.w600),
          ),
          const SizedBox(height: 2),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppTypography.body(10.5, weight: FontWeight.w600),
          ),
        ],
      ),
    );
  }
}
