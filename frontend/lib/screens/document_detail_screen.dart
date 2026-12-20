import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/analytics/analytics_service.dart';
import '../core/auth/bookmark_guard.dart';
import '../data/mock_data.dart';
import '../models/document.dart';
import '../models/product.dart';
import '../services/document_download_service.dart';
import '../state/app_state.dart';
import '../theme/colors.dart';
import '../theme/typography.dart';
import 'product_detail_screen.dart';
import 'video_player_screen.dart';

class DocumentDetailScreen extends StatefulWidget {
  final String? documentId;
  final String title;
  final Document? document;
  final DocumentDownloadService? downloadService;
  final VideoSessionFactory? videoSessionFactory;

  const DocumentDetailScreen({
    super.key,
    this.documentId,
    this.title = 'CAMSO Product Catalog 2024–25',
    this.document,
    this.downloadService,
    this.videoSessionFactory,
  });

  @override
  State<DocumentDetailScreen> createState() => _DocumentDetailScreenState();
}

class _DocumentDetailScreenState extends State<DocumentDetailScreen> {
  bool _sharing = false;

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final service = widget.downloadService ?? state.documentDownloadService;
    final doc = _findDocument(state, service);
    final isAuthorized = doc == null || state.permissions.canViewDocument(doc);
    final canDownload =
        doc != null && state.permissions.canDownloadDocument(doc);
    final relatedProduct = _findRelatedProduct(state, doc?.productId);

    final isBookmarked = doc != null && state.isBookmarked(doc.id);
    final category = doc?.category ?? 'brochures';
    final color = _categoryColor(doc?.isVideo == true ? 'videos' : category);

    final docId = doc?.id ?? widget.documentId ?? '';
    final progressState = service.progressStateFor(docId);
    final downloading = progressState.state == DownloadTaskState.downloading;
    final downloaded = docId.isNotEmpty && service.isDownloaded(docId);
    final isOpening = docId.isNotEmpty && service.isOpening(docId);
    final missingLocal = docId.isNotEmpty && service.isMissingOnDisk(docId);
    final failed =
        progressState.state == DownloadTaskState.failed && !downloaded;
    final isVideo = doc?.isVideo == true;

    return Scaffold(
      backgroundColor: AppColors.bg,
      appBar: AppBar(
        backgroundColor: AppColors.blue,
        foregroundColor: Colors.white,
        title: Text(
          isVideo ? 'VIDEO RESOURCE' : 'DOCUMENT',
          style: AppTypography.heading(22, color: Colors.white),
        ),
        actions: [
          if (doc != null)
            IconButton(
              tooltip: 'Share',
              onPressed: _sharing
                  ? null
                  : () => _handleShare(doc, service, isAuthorized),
              icon: const Icon(Icons.share_outlined, color: Colors.white),
            ),
          if (doc != null)
            IconButton(
              tooltip: 'Bookmark',
              onPressed: () =>
                  BookmarkGuard.toggle(context, doc.id, itemName: 'document'),
              icon: Icon(
                isBookmarked ? Icons.bookmark : Icons.bookmark_border,
                color: Colors.white,
              ),
            ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.only(bottom: 24),
        children: [
          Container(
            margin: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: AppColors.border),
            ),
            clipBehavior: Clip.antiAlias,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Top Color Banner
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(20),
                  color: color,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Container(
                            width: 56,
                            height: 56,
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(16),
                            ),
                            alignment: Alignment.center,
                            child: isVideo
                                ? Icon(
                                    Icons.play_arrow_rounded,
                                    color: color,
                                    size: 32,
                                  )
                                : Text(
                                    doc?.format ?? 'PDF',
                                    style: TextStyle(
                                      color: color,
                                      fontSize: 19,
                                      fontWeight: FontWeight.w700,
                                      fontFamily: 'Barlow Condensed',
                                    ),
                                  ),
                          ),
                          const Spacer(),
                          if (downloaded)
                            Container(
                              margin: const EdgeInsets.only(right: 6),
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 10, vertical: 4),
                              decoration: BoxDecoration(
                                color: Colors.white.withValues(alpha: 0.2),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: const Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    Icons.offline_pin,
                                    color: Colors.white,
                                    size: 14,
                                  ),
                                  SizedBox(width: 4),
                                  Text(
                                    'Offline Saved',
                                    style: TextStyle(
                                      color: Colors.white,
                                      fontSize: 11,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          if (doc != null && !doc.isPublic)
                            Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 10, vertical: 4),
                              decoration: BoxDecoration(
                                color: Colors.white.withValues(alpha: 0.2),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    isAuthorized
                                        ? Icons.lock_open
                                        : Icons.lock,
                                    color: Colors.white,
                                    size: 14,
                                  ),
                                  const SizedBox(width: 4),
                                  Text(
                                    doc.accessLevel.label,
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 11,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Text(
                        doc?.title ?? widget.title,
                        style: AppTypography.heading(20, color: Colors.white),
                      ),
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: [
                          _headerChip(doc?.type ?? 'Technical Resource'),
                          _headerChip('v${doc?.version ?? '1.0'}'),
                          if (!isVideo)
                            _headerChip('${doc?.pages ?? 12} pages'),
                        ],
                      ),
                    ],
                  ),
                ),

                // Document Information or Access Restriction Banner
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (!isAuthorized) ...[
                        _buildAccessGate(context, state, doc),
                        const SizedBox(height: 16),
                      ],
                      Text(
                        doc?.description.isNotEmpty == true
                            ? doc!.description
                            : 'This resource provides technical and product guidance for CAMSO construction tires and tracks.',
                        style: AppTypography.body(12,
                            color: const Color(0xFF555555)),
                      ),
                      const SizedBox(height: 16),
                      GridView.count(
                        crossAxisCount: 2,
                        crossAxisSpacing: 10,
                        mainAxisSpacing: 10,
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        mainAxisExtent: 60,
                        children: [
                          _metaBox('FILE SIZE', doc?.fileSize ?? '3.5 MB'),
                          _metaBox('FORMAT', doc?.format ?? 'PDF'),
                          _metaBox('DATE', _formatDate(doc?.date)),
                          _metaBox('LANGUAGES', doc?.language ?? 'EN / FR / DE'),
                        ],
                      ),

                      // Download Progress / Offline Status / Error States
                      if (downloading) ...[
                        const SizedBox(height: 14),
                        _buildDownloadingBanner(progressState),
                      ] else if (downloaded) ...[
                        const SizedBox(height: 14),
                        _buildOfflineAvailableBanner(
                          service.getDownloadedEntry(docId),
                        ),
                      ] else if (missingLocal) ...[
                        const SizedBox(height: 14),
                        _buildStatusAlertBanner(
                          icon: Icons.warning_amber_rounded,
                          bgColor: const Color(0xFFFFFBEB),
                          borderColor: const Color(0xFFFCD34D),
                          iconColor: const Color(0xFFD97706),
                          textColor: const Color(0xFF92400E),
                          message:
                              'Saved local file is missing or corrupted on this device. Connect to the internet to download it again.',
                        ),
                      ] else if (failed &&
                          progressState.errorMessage != null) ...[
                        const SizedBox(height: 14),
                        _buildStatusAlertBanner(
                          icon: Icons.error_outline,
                          bgColor: const Color(0xFFFEF2F2),
                          borderColor: const Color(0xFFFCA5A5),
                          iconColor: const Color(0xFFDC2626),
                          textColor: const Color(0xFF991B1B),
                          message: progressState.errorMessage!,
                        ),
                      ],

                      const SizedBox(height: 16),

                      // Primary CTA
                      SizedBox(
                        width: double.infinity,
                        height: 48,
                        child: ElevatedButton(
                          onPressed: doc == null
                              ? null
                              : (!isAuthorized
                                  ? () => _promptUnauthorized(context, doc)
                                  : _primaryAction(
                                      doc: doc,
                                      service: service,
                                      downloading: downloading,
                                      downloaded: downloaded,
                                      isOpening: isOpening,
                                      canDownload: canDownload,
                                    )),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: !isAuthorized
                                ? const Color(0xFF9CA3AF)
                                : AppColors.blue,
                            foregroundColor: Colors.white,
                            disabledBackgroundColor: AppColors.lightBlue,
                            disabledForegroundColor: AppColors.blue,
                            elevation: 0,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                          child: _primaryButtonContent(
                            isAuthorized: isAuthorized,
                            downloading: downloading,
                            downloaded: downloaded,
                            isOpening: isOpening,
                            isVideo: isVideo,
                            progressState: progressState,
                          ),
                        ),
                      ),

                      // Secondary Actions Row (Open Online / Share / Remove Offline Copy)
                      if (doc != null && isAuthorized) ...[
                        const SizedBox(height: 10),
                        _buildSecondaryActionsRow(
                          doc: doc,
                          service: service,
                          downloading: downloading,
                          downloaded: downloaded,
                          isOpening: isOpening,
                          canDownload: canDownload,
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),

          // Related Product Link
          if (relatedProduct != null)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Card(
                elevation: 0,
                color: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                  side: const BorderSide(color: AppColors.border),
                ),
                child: ListTile(
                  contentPadding:
                      const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                  leading: Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: AppColors.lightBlue,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Icon(Icons.inventory_2_outlined,
                        color: AppColors.blue),
                  ),
                  title: Text(
                    relatedProduct.name,
                    style: AppTypography.body(13, weight: FontWeight.w700),
                  ),
                  subtitle: Text(
                    'PID: ${relatedProduct.pid} · ${relatedProduct.size}',
                    style: AppTypography.body(11, color: AppColors.muted),
                  ),
                  trailing:
                      const Icon(Icons.chevron_right, color: AppColors.muted),
                  onTap: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) =>
                            ProductDetailScreen(product: relatedProduct),
                      ),
                    );
                  },
                ),
              ),
            ),
        ],
      ),
    );
  }

  VoidCallback? _primaryAction({
    required Document doc,
    required DocumentDownloadService service,
    required bool downloading,
    required bool downloaded,
    required bool isOpening,
    required bool canDownload,
  }) {
    if (downloading || isOpening) return null;

    if (doc.isVideo) {
      return () => _handlePlayVideo(doc, service, isAuthorized: true);
    }
    if (downloaded) {
      return () => _handleOpenDocument(doc, service, isAuthorized: true);
    }
    return () => _handleDownload(doc, service, canDownload: canDownload);
  }

  Widget _buildSecondaryActionsRow({
    required Document doc,
    required DocumentDownloadService service,
    required bool downloading,
    required bool downloaded,
    required bool isOpening,
    required bool canDownload,
  }) {
    final List<Widget> buttons = [];

    if (doc.isVideo) {
      if (!downloaded) {
        buttons.add(
          Expanded(
            child: OutlinedButton.icon(
              onPressed: downloading || !canDownload
                  ? null
                  : () => _handleDownload(doc, service, canDownload: canDownload),
              icon: const Icon(Icons.download_outlined, size: 16),
              label: const Text('Save Offline', style: TextStyle(fontSize: 12)),
              style: OutlinedButton.styleFrom(
                foregroundColor: AppColors.blue,
                side: const BorderSide(color: AppColors.border),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
            ),
          ),
        );
      } else {
        buttons.add(
          Expanded(
            child: OutlinedButton.icon(
              onPressed: () => _handleRemoveOffline(doc, service),
              icon: const Icon(Icons.delete_outline, size: 16),
              label:
                  const Text('Remove Offline', style: TextStyle(fontSize: 12)),
              style: OutlinedButton.styleFrom(
                foregroundColor: const Color(0xFFDC2626),
                side: const BorderSide(color: AppColors.border),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
            ),
          ),
        );
      }
    } else if (!downloaded) {
      buttons.add(
        Expanded(
          child: OutlinedButton.icon(
            onPressed: isOpening
                ? null
                : () => _handleOpenDocument(doc, service, isAuthorized: true),
            icon: const Icon(Icons.open_in_new, size: 16),
            label: const Text('Open Online', style: TextStyle(fontSize: 12)),
            style: OutlinedButton.styleFrom(
              foregroundColor: AppColors.blue,
              side: const BorderSide(color: AppColors.border),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
            ),
          ),
        ),
      );
    } else {
      buttons.add(
        Expanded(
          child: OutlinedButton.icon(
            onPressed: () => _handleRemoveOffline(doc, service),
            icon: const Icon(Icons.delete_outline, size: 16),
            label: const Text('Remove Offline', style: TextStyle(fontSize: 12)),
            style: OutlinedButton.styleFrom(
              foregroundColor: const Color(0xFFDC2626),
              side: const BorderSide(color: AppColors.border),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
            ),
          ),
        ),
      );
    }

    buttons.add(const SizedBox(width: 10));
    buttons.add(
      Expanded(
        child: OutlinedButton.icon(
          onPressed:
              _sharing ? null : () => _handleShare(doc, service, true),
          icon: const Icon(Icons.share_outlined, size: 16),
          label: const Text('Share', style: TextStyle(fontSize: 12)),
          style: OutlinedButton.styleFrom(
            foregroundColor: AppColors.blue,
            side: const BorderSide(color: AppColors.border),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(10),
            ),
          ),
        ),
      ),
    );

    return Row(children: buttons);
  }

  Widget _buildDownloadingBanner(DocumentDownloadProgress progressState) {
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
          Row(
            children: [
              const Icon(Icons.downloading, size: 16, color: AppColors.blue),
              const SizedBox(width: 8),
              Text(
                pct != null
                    ? 'Downloading document ($pct)...'
                    : 'Downloading document...',
                style: AppTypography.body(
                  11,
                  color: AppColors.blue,
                  weight: FontWeight.w600,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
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

  Widget _buildOfflineAvailableBanner(DownloadedDocumentEntry? entry) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFFECFDF5),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: const Color(0xFFA7F3D0)),
      ),
      child: Row(
        children: [
          const Icon(
            Icons.offline_pin,
            size: 18,
            color: Color(0xFF059669),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              entry != null
                  ? 'Available offline (${entry.fileSize}). Can be opened without internet access.'
                  : 'Available offline on this device.',
              style: AppTypography.body(
                11,
                color: const Color(0xFF065F46),
                weight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStatusAlertBanner({
    required IconData icon,
    required Color bgColor,
    required Color borderColor,
    required Color iconColor,
    required Color textColor,
    required String message,
  }) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: borderColor),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 17, color: iconColor),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              message,
              style: AppTypography.body(11, color: textColor),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildAccessGate(
      BuildContext context, AppState state, Document doc) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFFFEF2F2),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFFCA5A5)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.lock, color: Color(0xFFDC2626), size: 18),
              const SizedBox(width: 8),
              Text(
                'RESTRICTED DOCUMENT',
                style: AppTypography.body(12,
                    color: const Color(0xFFDC2626), weight: FontWeight.w700),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            'This document requires ${doc.accessLevel.label} authorization. You are currently using the app as ${state.roleLabel}.',
            style: AppTypography.body(11, color: const Color(0xFF991B1B)),
          ),
          const SizedBox(height: 10),
          ElevatedButton.icon(
            onPressed: () {
              Navigator.pushNamed(context, '/login');
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFFDC2626),
              foregroundColor: Colors.white,
              elevation: 0,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(8),
              ),
            ),
            icon: const Icon(Icons.login, size: 15),
            label: const Text('Sign in with authorized account',
                style: TextStyle(fontSize: 11)),
          ),
        ],
      ),
    );
  }

  Future<void> _handleDownload(
    Document doc,
    DocumentDownloadService service, {
    required bool canDownload,
  }) async {
    final state = context.read<AppState>();
    final result = await service.downloadDocument(
      doc,
      repository: state.documentRepository,
      canDownload: canDownload,
    );
    if (result.success) {
      AnalyticsService().logDocumentDownload(
        documentId: doc.id,
        title: doc.title,
        type: doc.type,
      );
    }
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(result.message),
        backgroundColor: result.success
            ? const Color(0xFF10B981)
            : const Color(0xFFDC2626),
      ),
    );
  }

  Future<void> _handleOpenDocument(
    Document doc,
    DocumentDownloadService service, {
    required bool isAuthorized,
  }) async {
    final state = context.read<AppState>();
    final result = await service.openDocument(
      doc,
      repository: state.documentRepository,
      canView: isAuthorized,
    );
    if (!mounted) return;
    if (!result.success) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(result.message),
          backgroundColor: result.missingLocalFile || result.isNetworkError
              ? const Color(0xFFF59E0B)
              : const Color(0xFFDC2626),
        ),
      );
      return;
    }
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(result.message),
        backgroundColor: const Color(0xFF10B981),
      ),
    );
  }

  Future<void> _handlePlayVideo(
    Document doc,
    DocumentDownloadService service, {
    required bool isAuthorized,
  }) async {
    final state = context.read<AppState>();
    final resolved = await service.resolveVideoSource(
      doc,
      repository: state.documentRepository,
      canView: isAuthorized,
    );
    if (!mounted) return;

    if (resolved.sourceUrl == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            resolved.errorMessage ?? 'Video source is currently unavailable.',
          ),
          backgroundColor: resolved.isNetworkError
              ? const Color(0xFFF59E0B)
              : const Color(0xFFDC2626),
        ),
      );
      return;
    }

    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => VideoPlayerScreen(
          title: doc.title,
          videoSource: resolved.sourceUrl,
          isOffline: resolved.isOffline,
          description: doc.description,
          sessionFactory: widget.videoSessionFactory,
        ),
      ),
    );
  }

  Future<void> _handleShare(
    Document doc,
    DocumentDownloadService service,
    bool isAuthorized,
  ) async {
    final state = context.read<AppState>();
    setState(() => _sharing = true);
    final result = await service.shareDocument(
      doc,
      repository: state.documentRepository,
      canView: isAuthorized,
    );
    if (!mounted) return;
    setState(() => _sharing = false);

    if (!result.success) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(result.message),
          backgroundColor: result.missingLocalFile
              ? const Color(0xFFF59E0B)
              : const Color(0xFFDC2626),
        ),
      );
    }
  }

  Future<void> _handleRemoveOffline(
    Document doc,
    DocumentDownloadService service,
  ) async {
    await service.removeDownloadedDocument(doc.id);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Removed "${doc.title}" from offline saved documents.'),
      ),
    );
  }

  void _promptUnauthorized(BuildContext context, Document doc) {
    showDialog<void>(
      context: context,
      builder: (dContext) => AlertDialog(
        title: const Text('Access Restricted'),
        content: Text(
          'This document requires ${doc.accessLevel.label} permissions. Please sign in with an authorized account.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dContext),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () {
              Navigator.pop(dContext);
              Navigator.pushNamed(context, '/login');
            },
            child: const Text('Sign In'),
          ),
        ],
      ),
    );
  }

  Widget _primaryButtonContent({
    required bool isAuthorized,
    required bool downloading,
    required bool downloaded,
    required bool isOpening,
    required bool isVideo,
    required DocumentDownloadProgress progressState,
  }) {
    if (!isAuthorized) {
      return const Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.lock_outline, size: 16),
          SizedBox(width: 8),
          Text('SIGN IN TO ACCESS',
              style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
        ],
      );
    }
    if (isOpening) {
      return const Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          SizedBox(
            width: 16,
            height: 16,
            child: CircularProgressIndicator(
              strokeWidth: 2,
              valueColor: AlwaysStoppedAnimation<Color>(AppColors.blue),
            ),
          ),
          SizedBox(width: 9),
          Text('OPENING DOCUMENT...',
              style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
        ],
      );
    }
    if (downloading) {
      final pct = progressState.progress != null
          ? ' ${(progressState.progress! * 100).round()}%'
          : '';
      return Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          SizedBox(
            width: 16,
            height: 16,
            child: CircularProgressIndicator(
              value: progressState.progress,
              strokeWidth: 2,
              valueColor: const AlwaysStoppedAnimation<Color>(AppColors.blue),
            ),
          ),
          const SizedBox(width: 9),
          Text('DOWNLOADING$pct...',
              style:
                  const TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
        ],
      );
    }
    if (isVideo) {
      return Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Icon(Icons.play_circle_outline, size: 18),
          const SizedBox(width: 7),
          Text(
            downloaded ? 'PLAY OFFLINE VIDEO' : 'PLAY VIDEO',
            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
          ),
        ],
      );
    }
    if (downloaded) {
      return const Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.folder_open, size: 17),
          SizedBox(width: 7),
          Text('OPEN OFFLINE DOCUMENT',
              style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
        ],
      );
    }
    return const Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Icon(Icons.download_outlined, size: 17),
        SizedBox(width: 7),
        Text('DOWNLOAD DOCUMENT',
            style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
      ],
    );
  }

  Widget _headerChip(String text) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.20),
        borderRadius: BorderRadius.circular(4),
      ),
      child: Text(
        text,
        style: const TextStyle(
            color: Colors.white, fontSize: 10, fontWeight: FontWeight.w500),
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
                color: AppColors.muted, weight: FontWeight.w500),
          ),
          const SizedBox(height: 2),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppTypography.body(10, weight: FontWeight.w600),
          ),
        ],
      ),
    );
  }

  Document? _findDocument(AppState state, DocumentDownloadService service) {
    if (widget.document != null) return widget.document;
    final requestedId = widget.documentId;
    if (requestedId != null) {
      try {
        return state.documentItems.firstWhere((d) => d.id == requestedId);
      } catch (_) {}
      final savedEntry = service.getDownloadedEntry(requestedId);
      if (savedEntry != null) return savedEntry.toDocument();
      try {
        return documents.firstWhere((d) => d.id == requestedId);
      } catch (_) {}
    }
    try {
      return state.documentItems.firstWhere((d) => d.title == widget.title);
    } catch (_) {}
    return null;
  }

  Product? _findRelatedProduct(AppState state, String? productId) {
    if (productId == null) return null;
    try {
      return state.productItems.firstWhere((product) => product.id == productId);
    } catch (_) {}
    try {
      return products.firstWhere((product) => product.id == productId);
    } catch (_) {
      return null;
    }
  }

  String _formatDate(String? raw) {
    if (raw == null || raw.isEmpty) return '—';
    try {
      final date = DateTime.parse(raw);
      const months = [
        'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
        'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
      ];
      return '${date.day} ${months[date.month - 1]} ${date.year}';
    } catch (_) {
      return raw;
    }
  }

  Color _categoryColor(String category) {
    switch (category.toLowerCase()) {
      case 'brochures':
        return AppColors.blue;
      case 'manuals':
        return AppColors.orange;
      case 'maintenance':
        return const Color(0xFF10B981);
      case 'technical':
        return const Color(0xFFEF4444);
      case 'warranty':
        return const Color(0xFF6B7280);
      case 'videos':
        return AppColors.blue;
      default:
        return AppColors.blue;
    }
  }
}
