import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/auth/bookmark_guard.dart';
import '../models/document.dart';
import '../screens/document_detail_screen.dart';
import '../screens/video_player_screen.dart';
import '../services/document_download_service.dart';
import '../state/app_state.dart';

class DocumentCard extends StatefulWidget {
  final Document doc;
  final DocumentDownloadService? downloadService;
  final VoidCallback? onTap;

  const DocumentCard({
    super.key,
    required this.doc,
    this.downloadService,
    this.onTap,
  });

  @override
  State<DocumentCard> createState() => _DocumentCardState();
}

class _DocumentCardState extends State<DocumentCard> {
  String get category => widget.doc.category;
  String get title => widget.doc.title;
  String get type => widget.doc.type;
  String get fileSize => widget.doc.fileSize;
  String get version => widget.doc.version;
  String get id => widget.doc.id;
  DocumentAccessLevel get accessLevel => widget.doc.accessLevel;

  static const Map<String, Color> categoryColors = {
    'brochures': Color(0xFF203F99),
    'manuals': Color(0xFFF5822D),
    'maintenance': Color(0xFF10B981),
    'technical': Color(0xFFEF4444),
    'warranty': Color(0xFF6B7280),
    'videos': Color(0xFF203F99),
  };

  static const Map<String, String> categoryIcons = {
    'brochures': 'B',
    'manuals': 'M',
    'maintenance': 'G',
    'technical': 'T',
    'warranty': 'W',
    'videos': 'V',
  };

  Future<bool> _promptAuthDialog() async {
    final appState = context.read<AppState>();
    final shouldSignIn = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: const Text('Authentication required'),
          content: Text(
            widget.doc.isPublic
                ? 'Please sign in to download offline documents.'
                : 'This document requires ${accessLevel.label} authorization. Please sign in with an authorized account.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: () => Navigator.pop(dialogContext, true),
              child: const Text('Sign In'),
            ),
          ],
        );
      },
    );

    if (shouldSignIn == true && mounted && !appState.loggedIn) {
      Navigator.pushNamed(context, '/login');
    } else if (shouldSignIn == true && mounted) {
      Navigator.pushNamed(context, '/login');
    }
    return false;
  }

  Future<void> _handleActionTap(
    BuildContext context, {
    required bool isAuthorized,
    required bool canDownload,
    required DocumentDownloadService service,
  }) async {
    final appState = context.read<AppState>();
    if (service.isDownloading(id) || service.isOpening(id)) return;

    if (!isAuthorized || !canDownload) {
      await _promptAuthDialog();
      return;
    }

    // Already downloaded locally -> open directly without re-downloading duplicates
    if (service.isDownloaded(id)) {
      if (widget.doc.isVideo) {
        final resolved = await service.resolveVideoSource(
          widget.doc,
          repository: appState.documentRepository,
          canView: isAuthorized,
        );
        if (!mounted) return;
        if (resolved.sourceUrl != null) {
          Navigator.push(
            this.context,
            MaterialPageRoute(
              builder: (_) => VideoPlayerScreen(
                title: title,
                videoSource: resolved.sourceUrl,
                isOffline: resolved.isOffline,
                description: widget.doc.description,
              ),
            ),
          );
          return;
        }
        ScaffoldMessenger.of(this.context).showSnackBar(
          SnackBar(
            content: Text(
              resolved.errorMessage ?? 'Unable to open offline video.',
            ),
            backgroundColor: const Color(0xFFDC2626),
          ),
        );
        return;
      }

      final openRes = await service.openDocument(
        widget.doc,
        repository: appState.documentRepository,
        canView: isAuthorized,
      );
      if (!mounted) return;
      if (!openRes.success) {
        ScaffoldMessenger.of(this.context).showSnackBar(
          SnackBar(
            content: Text(openRes.message),
            backgroundColor: openRes.missingLocalFile
                ? const Color(0xFFF59E0B)
                : const Color(0xFFDC2626),
          ),
        );
      }
      return;
    }

    final result = await service.downloadDocument(
      widget.doc,
      repository: appState.documentRepository,
      canDownload: canDownload,
    );
    if (!mounted) return;

    ScaffoldMessenger.of(this.context).showSnackBar(
      SnackBar(
        content: Text(result.message),
        backgroundColor: result.success
            ? const Color(0xFF10B981)
            : const Color(0xFFDC2626),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final appState = context.watch<AppState>();
    final service = widget.downloadService ?? appState.documentDownloadService;
    final isAuthorized = appState.permissions.canViewDocument(widget.doc);
    final canDownload = appState.permissions.canDownloadDocument(widget.doc);

    final colorKey = widget.doc.isVideo ? 'videos' : category.toLowerCase();
    final color = categoryColors[colorKey] ?? const Color(0xFF203F99);
    final icon = categoryIcons[colorKey] ?? 'D';
    final isBookmarked = appState.isBookmarked(id);

    final progressState = service.progressStateFor(id);
    final downloading = progressState.state == DownloadTaskState.downloading;
    final downloaded = service.isDownloaded(id);
    final isOpening = service.isOpening(id);
    final missingLocal = service.isMissingOnDisk(id);
    final failed = progressState.state == DownloadTaskState.failed && !downloaded;
    final progressPct = progressState.progress != null
        ? '${(progressState.progress! * 100).round()}%'
        : null;

    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(16),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: widget.onTap ??
            () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => DocumentDetailScreen(
                    documentId: id,
                    title: title,
                  ),
                ),
              );
            },
        borderRadius: BorderRadius.circular(16),
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Colors.white,
            border: Border.all(
              color: const Color(0xFFE4E7EF),
            ),
            borderRadius: BorderRadius.circular(16),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Document Category Icon
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: color,
                  borderRadius: BorderRadius.circular(12),
                ),
                alignment: Alignment.center,
                child: widget.doc.isVideo
                    ? const Icon(
                        Icons.play_arrow_rounded,
                        color: Colors.white,
                        size: 26,
                      )
                    : Text(
                        icon,
                        style: const TextStyle(
                          color: Colors.white,
                          fontFamily: 'Barlow Condensed',
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                          letterSpacing: 1,
                        ),
                      ),
              ),

              const SizedBox(width: 14),

              // Title and Meta Info
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Color(0xFF333333),
                        fontFamily: 'Inter',
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        height: 1.3,
                      ),
                    ),

                    const SizedBox(height: 7),

                    Wrap(
                      spacing: 6,
                      runSpacing: 4,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 7,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: color.withValues(alpha: 0.08),
                            borderRadius: BorderRadius.circular(4),
                          ),
                          child: Text(
                            type,
                            style: TextStyle(
                              color: color,
                              fontFamily: 'Inter',
                              fontSize: 11,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ),

                        // Downloaded / Offline badge
                        if (downloaded)
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: const Color(0xFFECFDF5),
                              borderRadius: BorderRadius.circular(4),
                            ),
                            child: const Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  Icons.offline_pin,
                                  size: 11,
                                  color: Color(0xFF059669),
                                ),
                                SizedBox(width: 3),
                                Text(
                                  'Offline',
                                  style: TextStyle(
                                    fontSize: 10,
                                    fontWeight: FontWeight.w600,
                                    color: Color(0xFF059669),
                                  ),
                                ),
                              ],
                            ),
                          ),

                        if (missingLocal && !downloaded)
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: const Color(0xFFFEF3C7),
                              borderRadius: BorderRadius.circular(4),
                            ),
                            child: const Text(
                              'File Missing',
                              style: TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.w600,
                                color: Color(0xFFB45309),
                              ),
                            ),
                          ),

                        if (downloading)
                          Text(
                            progressPct != null
                                ? 'Downloading $progressPct'
                                : 'Downloading...',
                            style: const TextStyle(
                              color: Color(0xFF203F99),
                              fontFamily: 'Inter',
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                            ),
                          ),

                        // Access Level Tag
                        if (!widget.doc.isPublic)
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: isAuthorized
                                  ? const Color(0xFFDCFCE7)
                                  : const Color(0xFFFEE2E2),
                              borderRadius: BorderRadius.circular(4),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  isAuthorized ? Icons.lock_open : Icons.lock,
                                  size: 11,
                                  color: isAuthorized
                                      ? const Color(0xFF16A34A)
                                      : const Color(0xFFDC2626),
                                ),
                                const SizedBox(width: 3),
                                Flexible(
                                  child: Text(
                                    accessLevel.label,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 10,
                                      fontWeight: FontWeight.w600,
                                      color: isAuthorized
                                          ? const Color(0xFF16A34A)
                                          : const Color(0xFFDC2626),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),

                        Text(
                          fileSize,
                          style: const TextStyle(
                            color: Color(0xFF9CA3AF),
                            fontFamily: 'Inter',
                            fontSize: 11,
                          ),
                        ),

                        Text(
                          'v$version',
                          style: const TextStyle(
                            color: Color(0xFF9CA3AF),
                            fontFamily: 'Inter',
                            fontSize: 11,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),

              const SizedBox(width: 8),

              // Actions: Bookmark & Download / Open Offline
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _circleButton(
                    tooltip: isBookmarked ? 'Remove bookmark' : 'Bookmark document',
                    background: isBookmarked
                        ? const Color(0xFFEEF1FA)
                        : const Color(0xFFF2F4F8),
                    child: Icon(
                      isBookmarked ? Icons.bookmark : Icons.bookmark_border,
                      size: 15,
                      color: isBookmarked
                          ? const Color(0xFF203F99)
                          : const Color(0xFF9CA3AF),
                    ),
                    onTap: () {
                      BookmarkGuard.toggle(context, id, itemName: 'document');
                    },
                  ),
                  const SizedBox(width: 6),
                  _circleButton(
                    tooltip: downloaded
                        ? 'Open saved offline document'
                        : (failed ? 'Retry download' : 'Download document'),
                    background: downloaded
                        ? const Color(0xFFEEF1FA)
                        : (failed
                            ? const Color(0xFFFEF2F2)
                            : const Color(0xFFF2F4F8)),
                    child: (downloading || isOpening)
                        ? SizedBox(
                            width: 15,
                            height: 15,
                            child: CircularProgressIndicator(
                              value: downloading ? progressState.progress : null,
                              strokeWidth: 2,
                              valueColor: const AlwaysStoppedAnimation<Color>(
                                Color(0xFF203F99),
                              ),
                            ),
                          )
                        : Icon(
                            downloaded
                                ? (widget.doc.isVideo
                                    ? Icons.play_arrow
                                    : Icons.check)
                                : (failed
                                    ? Icons.refresh
                                    : Icons.download_outlined),
                            size: 15,
                            color: downloaded
                                ? const Color(0xFF203F99)
                                : (failed
                                    ? const Color(0xFFDC2626)
                                    : const Color(0xFF6B7280)),
                          ),
                    onTap: () => _handleActionTap(
                      context,
                      isAuthorized: isAuthorized,
                      canDownload: canDownload,
                      service: service,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _circleButton({
    required String tooltip,
    required Color background,
    required Widget child,
    required VoidCallback onTap,
  }) {
    return Tooltip(
      message: tooltip,
      child: Material(
        color: background,
        shape: const CircleBorder(),
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: onTap,
          child: SizedBox(
            width: 36,
            height: 36,
            child: Center(child: child),
          ),
        ),
      ),
    );
  }
}
