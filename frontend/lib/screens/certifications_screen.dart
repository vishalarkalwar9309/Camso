import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/utils/ui_feedback.dart';
import '../models/training.dart';
import '../repositories/training_repository.dart';
import '../services/document_download_service.dart';
import '../state/app_state.dart';
import '../theme/colors.dart';
import '../theme/typography.dart';

class CertificationsView extends StatefulWidget {
  final TrainingRepository? repository;
  final DocumentDownloadService? downloadService;

  const CertificationsView({
    super.key,
    this.repository,
    this.downloadService,
  });

  @override
  State<CertificationsView> createState() => _CertificationsViewState();
}

class _CertificationsViewState extends State<CertificationsView> {
  late final TrainingRepository _repo =
      widget.repository ?? TrainingRepository();

  bool _loading = true;
  bool _integrationPending = false;
  String? _errorMessage;
  List<TrainingCertificate> _certificates = [];

  @override
  void initState() {
    super.initState();
    _loadCertificates();
  }

  Future<void> _loadCertificates() async {
    setState(() {
      _loading = true;
      _integrationPending = false;
      _errorMessage = null;
    });

    try {
      final res = await _repo.getCertificates();
      if (!mounted) return;
      setState(() {
        _certificates = res.certificates;
        _integrationPending = res.isIntegrationPending;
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

  Future<void> _downloadCertificate(
    TrainingCertificate cert,
    DocumentDownloadService service,
  ) async {
    final doc = cert.toDocument();
    if (service.isDownloading(doc.id)) return;
    final state = context.read<AppState>();
    final outcome = await service.downloadDocument(
      doc,
      repository: state.documentRepository,
      resolveUrlOverride: () => _repo.resolveCertificateDownloadUrl(cert),
    );
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(outcome.message),
        backgroundColor:
            outcome.success ? const Color(0xFF10B981) : const Color(0xFFDC2626),
      ),
    );
  }

  Future<void> _openCertificate(
    TrainingCertificate cert,
    DocumentDownloadService service,
  ) async {
    final doc = cert.toDocument();
    if (service.isOpening(doc.id)) return;
    final state = context.read<AppState>();
    final outcome = await service.openDocument(
      doc,
      repository: state.documentRepository,
      resolveUrlOverride: () => _repo.resolveCertificateDownloadUrl(cert),
    );
    if (!mounted || outcome.success) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(outcome.message),
        backgroundColor: const Color(0xFFDC2626),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final service = widget.downloadService ?? state.documentDownloadService;

    if (_loading) {
      return const Center(
        child: CircularProgressIndicator(color: AppColors.blue),
      );
    }

    if (_errorMessage != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.error_outline,
                  size: 44, color: AppColors.textSubtle),
              const SizedBox(height: 10),
              Text(
                _errorMessage!,
                textAlign: TextAlign.center,
                style: AppTypography.body(13, color: AppColors.textSubtle),
              ),
              const SizedBox(height: 14),
              ElevatedButton.icon(
                onPressed: _loadCertificates,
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

    if (_certificates.isEmpty) {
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
                  Icons.workspace_premium_outlined,
                  size: 30,
                  color: AppColors.blue,
                ),
              ),
              const SizedBox(height: 14),
              Text(
                _integrationPending
                    ? 'Certifications awaiting backend integration'
                    : 'No certifications earned yet',
                textAlign: TextAlign.center,
                style: AppTypography.body(
                  14,
                  color: AppColors.text,
                  weight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                _integrationPending
                    ? 'The certifications endpoint (/api/v1/training/certificates) is not yet available. Completed course certificates will appear here once connected.'
                    : 'Complete training modules and assessments to earn official CAMSO certifications.',
                textAlign: TextAlign.center,
                style: AppTypography.body(12, color: AppColors.muted),
              ),
              const SizedBox(height: 16),
              OutlinedButton.icon(
                onPressed: _loadCertificates,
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

    return ListenableBuilder(
      listenable: service,
      builder: (context, _) => ListView(
        padding: const EdgeInsets.all(16),
        children: _certificates.map((cert) {
          final doc = cert.toDocument();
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
              Row(
                children: [
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: const Color(0xFFECFDF5),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Icon(
                      Icons.workspace_premium,
                      color: Color(0xFF059669),
                      size: 24,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(0xFFECFDF5),
                            borderRadius: BorderRadius.circular(4),
                          ),
                          child: Text(
                            cert.status.toUpperCase(),
                            style: const TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w700,
                              color: Color(0xFF059669),
                            ),
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          cert.title,
                          style: AppTypography.heading(
                            18,
                            color: AppColors.blue,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              if (cert.courseTitle.isNotEmpty) ...[
                const SizedBox(height: 8),
                Text(
                  'Course: ${cert.courseTitle}',
                  style: AppTypography.body(
                    12,
                    color: AppColors.textSubtle,
                  ),
                ),
              ],
              if (cert.issuedAt != null || cert.certificateNumber != null) ...[
                const SizedBox(height: 4),
                Text(
                  [
                    if (cert.issuedAt != null) 'Issued: ${cert.issuedAt}',
                    if (cert.expiresAt != null) 'Expires: ${cert.expiresAt}',
                    if (cert.certificateNumber != null)
                      'ID: ${cert.certificateNumber}',
                  ].join(' · '),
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
              if (cert.isDownloadable || downloaded) ...[
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: ElevatedButton.icon(
                        onPressed: () => _openCertificate(cert, service),
                        icon: const Icon(Icons.open_in_new, size: 16),
                        label: const Text('VIEW CERTIFICATE'),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.blue,
                          foregroundColor: Colors.white,
                          elevation: 0,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    OutlinedButton.icon(
                      onPressed: downloading
                          ? null
                          : () => _downloadCertificate(cert, service),
                      icon: Icon(
                        downloaded ? Icons.download_done : Icons.download,
                        size: 16,
                      ),
                      label: Text(downloaded ? 'Saved' : 'Download'),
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
              ],
            ],
          ),
        );
      }).toList(),
      ),
    );
  }
}
