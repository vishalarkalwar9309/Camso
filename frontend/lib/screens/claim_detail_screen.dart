import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../components/claims_widgets.dart';
import '../models/claim.dart';
import '../repositories/claims_repository.dart';
import '../services/document_download_service.dart';
import '../state/app_state.dart';
import '../theme/colors.dart';
import '../theme/typography.dart';

class ClaimDetailScreen extends StatefulWidget {
  final Claim claim;
  final ClaimsRepository? repository;
  final DocumentDownloadService? downloadService;

  const ClaimDetailScreen({
    super.key,
    required this.claim,
    this.repository,
    this.downloadService,
  });

  @override
  State<ClaimDetailScreen> createState() => _ClaimDetailScreenState();
}

class _ClaimDetailScreenState extends State<ClaimDetailScreen> {
  late final ClaimsRepository _repo = widget.repository ?? ClaimsRepository();
  final TextEditingController _messageController = TextEditingController();

  late Claim _claim;
  late List<ClaimMessage> _messages;
  bool _refreshing = false;
  bool _sendingMessage = false;
  String? _threadError;

  @override
  void initState() {
    super.initState();
    _claim = widget.claim;
    _messages = List<ClaimMessage>.from(widget.claim.messages);
    _refreshDetailAndMessages();
  }

  @override
  void dispose() {
    _messageController.dispose();
    super.dispose();
  }

  Future<void> _refreshDetailAndMessages() async {
    setState(() {
      _refreshing = true;
      _threadError = null;
    });

    try {
      final refreshed = await _repo.getClaimDetail(_claim.id);
      if (mounted && refreshed != null) {
        setState(() {
          _claim = refreshed;
          if (refreshed.messages.isNotEmpty) {
            _messages = List<ClaimMessage>.from(refreshed.messages);
          }
        });
      }
    } catch (_) {
      // Keep passed claim summary intact
    }

    try {
      final latestMessages = await _repo.getMessages(_claim.id);
      if (!mounted) return;
      setState(() {
        if (latestMessages.isNotEmpty) {
          _messages = latestMessages;
        }
        _refreshing = false;
      });
    } on ClaimException catch (e) {
      if (!mounted) return;
      setState(() {
        _refreshing = false;
        // Preserve existing messages while surfacing non-404 errors cleanly
        if (!e.isIntegrationPending) {
          _threadError = e.message;
        }
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _refreshing = false;
        _threadError = e.toString();
      });
    }
  }

  Future<void> _sendMessage() async {
    final text = _messageController.text.trim();
    if (text.isEmpty || _sendingMessage) return;

    setState(() {
      _sendingMessage = true;
      _threadError = null;
    });

    try {
      final created = await _repo.sendMessage(
        claimId: _claim.id,
        body: text,
      );
      if (!mounted) return;
      _messageController.clear();
      setState(() {
        _messages = [..._messages, created];
        _sendingMessage = false;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Message sent to CEAT Claims Support.'),
          backgroundColor: Color(0xFF10B981),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _sendingMessage = false;
        _threadError = e.toString();
      });
    }
  }

  Future<void> _openOrDownloadAttachment(
    ClaimAttachment att,
    DocumentDownloadService service,
  ) async {
    if (!att.hasUrl) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Attachment file URL is currently unavailable.'),
          backgroundColor: Color(0xFFDC2626),
        ),
      );
      return;
    }

    final doc = att.toDocument();
    final state = context.read<AppState>();
    final outcome = await service.openDocument(
      doc,
      repository: state.documentRepository,
      resolveUrlOverride: () => _repo.resolveAttachmentDownloadUrl(
        claimId: _claim.id,
        attachment: att,
      ),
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
    final downloadService =
        widget.downloadService ?? state.documentDownloadService;

    return Scaffold(
      backgroundColor: AppColors.bg,
      appBar: AppBar(
        backgroundColor: AppColors.blue,
        foregroundColor: Colors.white,
        title: Text(
          _claim.claimReference.toUpperCase(),
          style: AppTypography.heading(19, color: Colors.white),
        ),
        actions: [
          IconButton(
            tooltip: 'Refresh claim',
            onPressed: _refreshing ? null : _refreshDetailAndMessages,
            icon: const Icon(Icons.refresh, color: Colors.white),
          ),
        ],
      ),
      body: Column(
        children: [
          Container(height: 2, color: AppColors.orange),
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Overview Card
                  Container(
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
                            Expanded(
                              child: Text(
                                _claim.claimReference,
                                style: AppTypography.body(
                                  12,
                                  color: AppColors.blue,
                                  weight: FontWeight.w700,
                                ),
                              ),
                            ),
                            ClaimStatusBadge(
                              status: _claim.status,
                              label: _claim.statusLabel,
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Text(
                          _claim.productName,
                          style: AppTypography.heading(22, color: AppColors.blue),
                        ),
                        if (_claim.description.trim().isNotEmpty) ...[
                          const SizedBox(height: 8),
                          Text(
                            _claim.description,
                            style: AppTypography.body(
                              12.5,
                              color: AppColors.textSubtle,
                            ),
                          ),
                        ],
                        const SizedBox(height: 14),
                        Wrap(
                          spacing: 12,
                          runSpacing: 8,
                          children: [
                            if (_claim.productCode?.isNotEmpty ?? false)
                              _metaChip('Product Code', _claim.productCode!),
                            if (_claim.serialNumber?.isNotEmpty ?? false)
                              _metaChip('Serial / Lot', _claim.serialNumber!),
                            if (_claim.invoiceNumber?.isNotEmpty ?? false)
                              _metaChip('Invoice Ref', _claim.invoiceNumber!),
                            if (_claim.submittedAt?.isNotEmpty ?? false)
                              _metaChip(
                                'Submitted',
                                _claim.submittedAt!.split('T').first,
                              ),
                          ],
                        ),
                        if (_claim.outcomeSummary != null &&
                            _claim.outcomeSummary!.trim().isNotEmpty) ...[
                          const SizedBox(height: 12),
                          Container(
                            width: double.infinity,
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: AppColors.lightBlue,
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Text(
                              'Outcome: ${_claim.outcomeSummary!}',
                              style: AppTypography.body(
                                12,
                                color: AppColors.blue,
                                weight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),

                  const SizedBox(height: 14),

                  // Status Tracker
                  ClaimStatusTracker(claim: _claim),

                  // Attached Photographs
                  if (_claim.photos.isNotEmpty) ...[
                    const SizedBox(height: 16),
                    Text(
                      'ATTACHED PHOTOGRAPHS (${_claim.photos.length})',
                      style: AppTypography.heading(15, color: AppColors.navy),
                    ),
                    const SizedBox(height: 8),
                    SizedBox(
                      height: 112,
                      child: ListView.separated(
                        scrollDirection: Axis.horizontal,
                        itemCount: _claim.photos.length,
                        separatorBuilder: (_, __) => const SizedBox(width: 10),
                        itemBuilder: (context, index) {
                          final photo = _claim.photos[index];
                          final url = photo.previewUrl ?? photo.fileUrl;
                          return Container(
                            width: 112,
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(color: AppColors.border),
                            ),
                            clipBehavior: Clip.antiAlias,
                            child: url != null && url.isNotEmpty
                                ? Image.network(
                                    url,
                                    fit: BoxFit.cover,
                                    errorBuilder: (_, __, ___) =>
                                        _photoFallback(photo.fileName),
                                  )
                                : _photoFallback(photo.fileName),
                          );
                        },
                      ),
                    ),
                  ],

                  // Attached Invoices / Supporting Documents
                  if (_claim.invoices.isNotEmpty) ...[
                    const SizedBox(height: 16),
                    Text(
                      'ATTACHED INVOICES (${_claim.invoices.length})',
                      style: AppTypography.heading(15, color: AppColors.navy),
                    ),
                    const SizedBox(height: 8),
                    ..._claim.invoices.map(
                      (inv) => Container(
                        margin: const EdgeInsets.only(bottom: 8),
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: AppColors.border),
                        ),
                        child: Row(
                          children: [
                            const Icon(Icons.receipt_long_outlined,
                                color: AppColors.blue, size: 22),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    inv.fileName,
                                    style: AppTypography.body(
                                      12.5,
                                      color: AppColors.text,
                                      weight: FontWeight.w600,
                                    ),
                                  ),
                                  Text(
                                    inv.fileSize,
                                    style: AppTypography.body(
                                      11,
                                      color: AppColors.muted,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            TextButton.icon(
                              onPressed: () => _openOrDownloadAttachment(
                                inv,
                                downloadService,
                              ),
                              icon: const Icon(Icons.open_in_new, size: 15),
                              label: const Text('Open'),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],

                  // Communication Thread
                  const SizedBox(height: 16),
                  _buildCommunicationSection(),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCommunicationSection() {
    return Container(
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
              Expanded(
                child: Text(
                  'CLAIM COMMUNICATION',
                  style: AppTypography.heading(15, color: AppColors.navy),
                ),
              ),
              if (_refreshing)
                const SizedBox(
                  width: 14,
                  height: 14,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: AppColors.blue,
                  ),
                ),
            ],
          ),
          const SizedBox(height: 10),
          if (_messages.isEmpty)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: AppColors.bg,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                'No messages yet. Updates between you and CEAT Claims Administrators will appear here chronologically.',
                style: AppTypography.body(12, color: AppColors.textSubtle),
              ),
            )
          else
            ..._messages.map((msg) {
              final isSelf = msg.isFromCurrentUser;
              return Align(
                alignment:
                    isSelf ? Alignment.centerRight : Alignment.centerLeft,
                child: Container(
                  margin: const EdgeInsets.only(bottom: 10),
                  padding: const EdgeInsets.all(12),
                  constraints: const BoxConstraints(maxWidth: 420),
                  decoration: BoxDecoration(
                    color: isSelf ? AppColors.lightBlue : AppColors.bg,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: isSelf ? const Color(0xFFC8CEDF) : AppColors.border,
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            msg.senderName,
                            style: AppTypography.body(
                              11,
                              color: isSelf ? AppColors.blue : AppColors.navy,
                              weight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(width: 6),
                          Text(
                            msg.senderRole,
                            style: AppTypography.body(
                              10,
                              color: AppColors.muted,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        msg.body,
                        style: AppTypography.body(12.5, color: AppColors.text),
                      ),
                      if (msg.sentAt != null &&
                          msg.sentAt!.trim().isNotEmpty) ...[
                        const SizedBox(height: 4),
                        Text(
                          msg.sentAt!.replaceFirst('T', ' ').split('.').first,
                          style: AppTypography.body(10, color: AppColors.muted),
                        ),
                      ],
                    ],
                  ),
                ),
              );
            }),

          if (_threadError != null) ...[
            const SizedBox(height: 6),
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: const Color(0xFFFEF2F2),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: const Color(0xFFFCA5A5)),
              ),
              child: Row(
                children: [
                  const Icon(Icons.error_outline,
                      size: 16, color: Color(0xFFDC2626)),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      _threadError!,
                      style: AppTypography.body(
                        11.5,
                        color: const Color(0xFF991B1B),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],

          if (_claim.allowReplies) ...[
            const SizedBox(height: 12),
            Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Expanded(
                  child: TextField(
                    controller: _messageController,
                    maxLines: 3,
                    minLines: 1,
                    enabled: !_sendingMessage,
                    style: AppTypography.body(12.5, color: AppColors.text),
                    decoration: InputDecoration(
                      hintText: 'Write a message to CEAT support...',
                      hintStyle: AppTypography.body(12, color: AppColors.muted),
                      filled: true,
                      fillColor: AppColors.bg,
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 10,
                      ),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: const BorderSide(color: AppColors.border),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: const BorderSide(color: AppColors.border),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                SizedBox(
                  height: 44,
                  child: ElevatedButton.icon(
                    onPressed: _sendingMessage ? null : _sendMessage,
                    icon: _sendingMessage
                        ? const SizedBox(
                            width: 14,
                            height: 14,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : const Icon(Icons.send, size: 16),
                    label: Text(_sendingMessage ? 'Sending' : 'Send'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.blue,
                      foregroundColor: Colors.white,
                      elevation: 0,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _photoFallback(String name) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(8),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.image_outlined, color: AppColors.muted, size: 28),
            const SizedBox(height: 4),
            Text(
              name,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: AppTypography.body(10, color: AppColors.muted),
            ),
          ],
        ),
      ),
    );
  }

  Widget _metaChip(String label, String value) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: AppColors.bg,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: AppColors.border),
      ),
      child: Text(
        '$label: $value',
        style: AppTypography.body(
          11,
          color: AppColors.text,
          weight: FontWeight.w600,
        ),
      ),
    );
  }
}
