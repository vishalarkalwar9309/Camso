import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';

import '../core/utils/ui_feedback.dart';
import '../models/claim.dart';
import '../repositories/claims_repository.dart';
import '../services/claim_attachment_service.dart';
import '../state/app_state.dart';
import '../theme/colors.dart';
import '../theme/typography.dart';

class ClaimRegistrationScreen extends StatefulWidget {
  final ClaimsRepository? repository;
  final ClaimAttachmentPicker? attachmentPicker;
  final ClaimConfig? config;

  const ClaimRegistrationScreen({
    super.key,
    this.repository,
    this.attachmentPicker,
    this.config,
  });

  @override
  State<ClaimRegistrationScreen> createState() =>
      _ClaimRegistrationScreenState();
}

class _ClaimRegistrationScreenState extends State<ClaimRegistrationScreen> {
  late final ClaimsRepository _repo = widget.repository ?? ClaimsRepository();
  late final ClaimAttachmentPicker _picker =
      widget.attachmentPicker ?? DeviceClaimAttachmentPicker();

  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  final TextEditingController _productNameController = TextEditingController();
  final TextEditingController _productCodeController = TextEditingController();
  final TextEditingController _serialController = TextEditingController();
  final TextEditingController _invoiceController = TextEditingController();
  final TextEditingController _descriptionController = TextEditingController();

  String? _selectedProductId;
  final List<PickedClaimAttachment> _photos = [];
  final List<PickedClaimAttachment> _invoices = [];

  String? _attachmentFeedback;
  bool _attachmentIsError = false;
  bool _submitting = false;
  String? _submitError;
  Claim? _submittedClaim;

  ClaimConfig get _config => widget.config ?? const ClaimConfig();

  @override
  void dispose() {
    _productNameController.dispose();
    _productCodeController.dispose();
    _serialController.dispose();
    _invoiceController.dispose();
    _descriptionController.dispose();
    super.dispose();
  }

  Future<void> _addPhoto(ImageSource source, {int? replaceIndex}) async {
    try {
      setState(() {
        _attachmentFeedback = null;
        _attachmentIsError = false;
      });

      if (replaceIndex == null &&
          source == ImageSource.gallery &&
          _config.allowMultiplePhotos) {
        final selected = await _picker.pickMultiplePhotos(config: _config);
        if (!mounted || selected.isEmpty) return;
        setState(() {
          for (final item in selected) {
            if (_config.maxPhotos != null &&
                _photos.length >= _config.maxPhotos!) {
              _attachmentFeedback =
                  'Maximum of ${_config.maxPhotos} photographs reached.';
              _attachmentIsError = true;
              break;
            }
            _photos.add(item);
          }
        });
        return;
      }

      final picked = await _picker.pickPhoto(source, config: _config);
      if (!mounted || picked == null) return;

      setState(() {
        if (replaceIndex != null &&
            replaceIndex >= 0 &&
            replaceIndex < _photos.length) {
          _photos[replaceIndex] = picked;
        } else {
          if (_config.maxPhotos != null &&
              _photos.length >= _config.maxPhotos!) {
            _attachmentFeedback =
                'Maximum of ${_config.maxPhotos} photographs reached.';
            _attachmentIsError = true;
          } else {
            _photos.add(picked);
          }
        }
      });
    } on ClaimAttachmentException catch (e) {
      if (!mounted) return;
      setState(() {
        _attachmentFeedback = e.message;
        _attachmentIsError = true;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _attachmentFeedback = CamsoFeedback.sanitizeError(
          e,
          fallback: 'Could not select photograph. Please try again.',
        );
        _attachmentIsError = true;
      });
    }
  }

  Future<void> _addInvoice({int? replaceIndex}) async {
    try {
      setState(() {
        _attachmentFeedback = null;
        _attachmentIsError = false;
      });
      final picked = await _picker.pickInvoiceDocument(config: _config);
      if (!mounted || picked == null) return;

      setState(() {
        if (replaceIndex != null &&
            replaceIndex >= 0 &&
            replaceIndex < _invoices.length) {
          _invoices[replaceIndex] = picked;
        } else {
          _invoices.add(picked);
        }
      });
    } on ClaimAttachmentException catch (e) {
      if (!mounted) return;
      setState(() {
        _attachmentFeedback = e.message;
        _attachmentIsError = true;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _attachmentFeedback = CamsoFeedback.sanitizeError(
          e,
          fallback: 'Could not select invoice document. Please try again.',
        );
        _attachmentIsError = true;
      });
    }
  }

  Future<void> _confirmAndSubmit() async {
    if (_submitting) return;
    if (!(_formKey.currentState?.validate() ?? false)) return;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(
          'CONFIRM CLAIM SUBMISSION',
          style: AppTypography.heading(18, color: AppColors.blue),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Product: ${_productNameController.text.trim()}',
              style: AppTypography.body(12.5, weight: FontWeight.w600),
            ),
            const SizedBox(height: 6),
            Text(
              'Attachments: ${_photos.length} photo(s), ${_invoices.length} invoice(s)',
              style: AppTypography.body(12, color: AppColors.textSubtle),
            ),
            const SizedBox(height: 8),
            Text(
              'Please confirm that all claim details are accurate before submitting.',
              style: AppTypography.body(12, color: AppColors.muted),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Review'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.blue,
              foregroundColor: Colors.white,
            ),
            child: const Text('Submit Claim'),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;
    await _submitClaim();
  }

  Future<void> _submitClaim() async {
    setState(() {
      _submitting = true;
      _submitError = null;
    });

    try {
      var created = await _repo.submitClaim(
        productId: _selectedProductId,
        productName: _productNameController.text,
        productCode: _productCodeController.text,
        serialNumber: _serialController.text,
        invoiceNumber: _invoiceController.text,
        description: _descriptionController.text,
      );

      final uploadedPhotos = <ClaimAttachment>[];
      for (int i = 0; i < _photos.length; i++) {
        try {
          final uploaded = await _repo.uploadAttachment(
            claimId: created.id,
            attachment: _photos[i],
            onProgress: (p) {
              if (!mounted) return;
              setState(() {
                _photos[i] = _photos[i].copyWith(uploadProgress: p);
              });
            },
          );
          uploadedPhotos.add(uploaded);
        } catch (e) {
          if (!mounted) return;
          setState(() {
            _photos[i] = _photos[i].copyWith(uploadError: e.toString());
          });
          throw ClaimException(
            'Claim ${created.claimReference} created, but photo upload failed: $e',
          );
        }
      }

      final uploadedInvoices = <ClaimAttachment>[];
      for (int i = 0; i < _invoices.length; i++) {
        try {
          final uploaded = await _repo.uploadAttachment(
            claimId: created.id,
            attachment: _invoices[i],
            onProgress: (p) {
              if (!mounted) return;
              setState(() {
                _invoices[i] = _invoices[i].copyWith(uploadProgress: p);
              });
            },
          );
          uploadedInvoices.add(uploaded);
        } catch (e) {
          if (!mounted) return;
          setState(() {
            _invoices[i] = _invoices[i].copyWith(uploadError: e.toString());
          });
          throw ClaimException(
            'Claim ${created.claimReference} created, but invoice upload failed: $e',
          );
        }
      }

      created = created.copyWith(
        photos: uploadedPhotos.isNotEmpty ? uploadedPhotos : created.photos,
        invoices:
            uploadedInvoices.isNotEmpty ? uploadedInvoices : created.invoices,
      );

      if (!mounted) return;
      setState(() {
        _submitting = false;
        _submittedClaim = created;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _submitting = false;
        _submitError = e.toString();
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final catalogueProducts = context.watch<AppState>().productItems;

    return Scaffold(
      backgroundColor: AppColors.bg,
      appBar: AppBar(
        backgroundColor: AppColors.blue,
        foregroundColor: Colors.white,
        title: Text(
          'REGISTER NEW CLAIM',
          style: AppTypography.heading(20, color: Colors.white),
        ),
      ),
      body: Column(
        children: [
          Container(height: 2, color: AppColors.orange),
          Expanded(
            child: _submittedClaim != null
                ? _buildSuccessView(_submittedClaim!)
                : SingleChildScrollView(
                    padding: const EdgeInsets.all(16),
                    child: Form(
                      key: _formKey,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          if (_submitError != null) ...[
                            Container(
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                color: const Color(0xFFFEF2F2),
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(
                                  color: const Color(0xFFFCA5A5),
                                ),
                              ),
                              child: Row(
                                children: [
                                  const Icon(Icons.error_outline,
                                      size: 18, color: Color(0xFFDC2626)),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Text(
                                      _submitError!,
                                      style: AppTypography.body(
                                        12,
                                        color: const Color(0xFF991B1B),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 14),
                          ],

                          // Product Identification Card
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
                                Text(
                                  'PRODUCT IDENTIFICATION',
                                  style: AppTypography.heading(
                                    15,
                                    color: AppColors.navy,
                                  ),
                                ),
                                const SizedBox(height: 12),
                                if (catalogueProducts.isNotEmpty) ...[
                                  DropdownButtonFormField<String>(
                                    initialValue: _selectedProductId,
                                    isExpanded: true,
                                    decoration: _inputDecoration(
                                      'Select Catalogue Product (Optional)',
                                    ),
                                    items: catalogueProducts
                                        .map(
                                          (p) => DropdownMenuItem<String>(
                                            value: p.id,
                                            child: Text(
                                              p.name,
                                              overflow: TextOverflow.ellipsis,
                                            ),
                                          ),
                                        )
                                        .toList(),
                                    onChanged: (val) {
                                      setState(() {
                                        _selectedProductId = val;
                                        if (val != null) {
                                          final p = catalogueProducts
                                              .firstWhere((e) => e.id == val);
                                          _productNameController.text = p.name;
                                          _productCodeController.text = p.pid;
                                        }
                                      });
                                    },
                                  ),
                                  const SizedBox(height: 12),
                                ],
                                TextFormField(
                                  controller: _productNameController,
                                  decoration:
                                      _inputDecoration('Product Name *'),
                                  validator: (v) {
                                    if (v == null || v.trim().isEmpty) {
                                      return 'Please enter the product name.';
                                    }
                                    return null;
                                  },
                                ),
                                const SizedBox(height: 12),
                                TextFormField(
                                  controller: _productCodeController,
                                  decoration: _inputDecoration(
                                    _config.isFieldRequired('product_code')
                                        ? 'Product Code / SKU *'
                                        : 'Product Code / SKU',
                                  ),
                                  validator: _config.isFieldRequired(
                                    'product_code',
                                  )
                                      ? (v) => (v == null || v.trim().isEmpty)
                                          ? 'Please enter the product code.'
                                          : null
                                      : null,
                                ),
                                const SizedBox(height: 12),
                                TextFormField(
                                  controller: _serialController,
                                  decoration: _inputDecoration(
                                    _config.isFieldRequired('serial_number')
                                        ? 'Serial / Lot Number *'
                                        : 'Serial / Lot Number',
                                  ),
                                  validator: _config.isFieldRequired(
                                    'serial_number',
                                  )
                                      ? (v) => (v == null || v.trim().isEmpty)
                                          ? 'Please enter the serial or lot number.'
                                          : null
                                      : null,
                                ),
                                const SizedBox(height: 12),
                                TextFormField(
                                  controller: _invoiceController,
                                  decoration: _inputDecoration(
                                    _config.isFieldRequired('invoice_number')
                                        ? 'Invoice Reference *'
                                        : 'Invoice Reference',
                                  ),
                                  validator: _config.isFieldRequired(
                                    'invoice_number',
                                  )
                                      ? (v) => (v == null || v.trim().isEmpty)
                                          ? 'Please enter the invoice reference.'
                                          : null
                                      : null,
                                ),
                                const SizedBox(height: 12),
                                TextFormField(
                                  controller: _descriptionController,
                                  maxLines: 4,
                                  minLines: 3,
                                  decoration:
                                      _inputDecoration('Claim Description *'),
                                  validator: (v) {
                                    if (v == null || v.trim().isEmpty) {
                                      return 'Please describe the product issue.';
                                    }
                                    return null;
                                  },
                                ),
                              ],
                            ),
                          ),

                          const SizedBox(height: 14),

                          if (_attachmentFeedback != null) ...[
                            Container(
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                color: _attachmentIsError
                                    ? const Color(0xFFFEF2F2)
                                    : const Color(0xFFECFDF5),
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(
                                  color: _attachmentIsError
                                      ? const Color(0xFFFCA5A5)
                                      : const Color(0xFFA7F3D0),
                                ),
                              ),
                              child: Text(
                                _attachmentFeedback!,
                                style: AppTypography.body(
                                  12,
                                  color: _attachmentIsError
                                      ? const Color(0xFF991B1B)
                                      : const Color(0xFF065F46),
                                ),
                              ),
                            ),
                            const SizedBox(height: 14),
                          ],

                          // Photo Attachments Section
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
                                Text(
                                  'PRODUCT PHOTOGRAPHS',
                                  style: AppTypography.heading(
                                    15,
                                    color: AppColors.navy,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  'Attach clear photographs showing the issue or serial marking.',
                                  style: AppTypography.body(
                                    11.5,
                                    color: AppColors.muted,
                                  ),
                                ),
                                const SizedBox(height: 12),
                                Row(
                                  children: [
                                    Expanded(
                                      child: OutlinedButton.icon(
                                        onPressed: _submitting
                                            ? null
                                            : () =>
                                                _addPhoto(ImageSource.camera),
                                        icon: const Icon(
                                          Icons.camera_alt_outlined,
                                          size: 16,
                                        ),
                                        label: const Text('Camera'),
                                        style: OutlinedButton.styleFrom(
                                          foregroundColor: AppColors.blue,
                                          side: const BorderSide(
                                            color: AppColors.border,
                                          ),
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 10),
                                    Expanded(
                                      child: OutlinedButton.icon(
                                        onPressed: _submitting
                                            ? null
                                            : () =>
                                                _addPhoto(ImageSource.gallery),
                                        icon: const Icon(
                                          Icons.photo_library_outlined,
                                          size: 16,
                                        ),
                                        label: const Text('Gallery'),
                                        style: OutlinedButton.styleFrom(
                                          foregroundColor: AppColors.blue,
                                          side: const BorderSide(
                                            color: AppColors.border,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                                if (_photos.isNotEmpty) ...[
                                  const SizedBox(height: 12),
                                  Wrap(
                                    spacing: 10,
                                    runSpacing: 10,
                                    children:
                                        List.generate(_photos.length, (i) {
                                      final photo = _photos[i];
                                      return _photoPreviewTile(photo, i);
                                    }),
                                  ),
                                ],
                              ],
                            ),
                          ),

                          const SizedBox(height: 14),

                          // Invoice Attachments Section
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
                                Text(
                                  'INVOICES & SUPPORTING DOCUMENTS',
                                  style: AppTypography.heading(
                                    15,
                                    color: AppColors.navy,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  'Attach proof of purchase or supporting claim documents.',
                                  style: AppTypography.body(
                                    11.5,
                                    color: AppColors.muted,
                                  ),
                                ),
                                const SizedBox(height: 12),
                                OutlinedButton.icon(
                                  onPressed: _submitting ? null : _addInvoice,
                                  icon: const Icon(
                                    Icons.attach_file,
                                    size: 16,
                                  ),
                                  label: const Text('Attach Invoice'),
                                  style: OutlinedButton.styleFrom(
                                    foregroundColor: AppColors.blue,
                                    side: const BorderSide(
                                      color: AppColors.border,
                                    ),
                                  ),
                                ),
                                if (_invoices.isNotEmpty) ...[
                                  const SizedBox(height: 12),
                                  ...List.generate(_invoices.length, (i) {
                                    final inv = _invoices[i];
                                    return _invoiceTile(inv, i);
                                  }),
                                ],
                              ],
                            ),
                          ),

                          const SizedBox(height: 18),

                          SizedBox(
                            width: double.infinity,
                            height: 48,
                            child: ElevatedButton.icon(
                              onPressed:
                                  _submitting ? null : _confirmAndSubmit,
                              icon: _submitting
                                  ? const SizedBox(
                                      width: 16,
                                      height: 16,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                        color: Colors.white,
                                      ),
                                    )
                                  : const Icon(Icons.assignment_turned_in_outlined,
                                      size: 18),
                              label: Text(
                                _submitting
                                    ? 'SUBMITTING CLAIM...'
                                    : 'SUBMIT CLAIM',
                              ),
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
                    ),
                  ),
          ),
        ],
      ),
    );
  }

  Widget _photoPreviewTile(PickedClaimAttachment photo, int index) {
    return Container(
      width: 132,
      decoration: BoxDecoration(
        color: AppColors.bg,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: photo.uploadError != null
              ? const Color(0xFFDC2626)
              : AppColors.border,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            height: 82,
            width: double.infinity,
            child: Image.memory(
              photo.bytes,
              fit: BoxFit.cover,
              errorBuilder: (_, __, ___) => const Center(
                child: Icon(Icons.photo, color: AppColors.blue, size: 30),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(6),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  photo.fileName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.body(10.5, weight: FontWeight.w600),
                ),
                Text(
                  photo.formattedSize,
                  style: AppTypography.body(10, color: AppColors.muted),
                ),
                if (photo.uploadProgress != null) ...[
                  const SizedBox(height: 4),
                  LinearProgressIndicator(
                    value: photo.uploadProgress,
                    minHeight: 4,
                    backgroundColor: AppColors.lightBlue,
                    valueColor:
                        const AlwaysStoppedAnimation<Color>(AppColors.orange),
                  ),
                ],
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    IconButton(
                      tooltip: 'Replace photo',
                      visualDensity: VisualDensity.compact,
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints(),
                      onPressed: _submitting
                          ? null
                          : () => _addPhoto(
                                ImageSource.gallery,
                                replaceIndex: index,
                              ),
                      icon: const Icon(Icons.swap_horiz,
                          size: 16, color: AppColors.blue),
                    ),
                    const SizedBox(width: 8),
                    IconButton(
                      tooltip: 'Remove photo',
                      visualDensity: VisualDensity.compact,
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints(),
                      onPressed: _submitting
                          ? null
                          : () => setState(() => _photos.removeAt(index)),
                      icon: const Icon(Icons.close,
                          size: 16, color: Color(0xFFDC2626)),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _invoiceTile(PickedClaimAttachment inv, int index) {
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: AppColors.bg,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: inv.uploadError != null
              ? const Color(0xFFDC2626)
              : AppColors.border,
        ),
      ),
      child: Column(
        children: [
          Row(
            children: [
              const Icon(Icons.description_outlined,
                  color: AppColors.blue, size: 20),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      inv.fileName,
                      style: AppTypography.body(12, weight: FontWeight.w600),
                    ),
                    Text(
                      '${inv.extension.toUpperCase()} · ${inv.formattedSize}',
                      style: AppTypography.body(10.5, color: AppColors.muted),
                    ),
                  ],
                ),
              ),
              IconButton(
                tooltip: 'Replace invoice',
                onPressed: _submitting
                    ? null
                    : () => _addInvoice(replaceIndex: index),
                icon: const Icon(Icons.swap_horiz,
                    size: 18, color: AppColors.blue),
              ),
              IconButton(
                tooltip: 'Remove invoice',
                onPressed: _submitting
                    ? null
                    : () => setState(() => _invoices.removeAt(index)),
                icon: const Icon(Icons.close,
                    size: 18, color: Color(0xFFDC2626)),
              ),
            ],
          ),
          if (inv.uploadProgress != null) ...[
            const SizedBox(height: 6),
            LinearProgressIndicator(
              value: inv.uploadProgress,
              minHeight: 4,
              backgroundColor: AppColors.lightBlue,
              valueColor:
                  const AlwaysStoppedAnimation<Color>(AppColors.orange),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildSuccessView(Claim created) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Container(
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: AppColors.border),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.check_circle, color: Color(0xFF10B981), size: 52),
              const SizedBox(height: 12),
              Text(
                'CLAIM SUBMITTED',
                style: AppTypography.heading(22, color: AppColors.blue),
              ),
              const SizedBox(height: 6),
              Text(
                'Reference: ${created.claimReference}',
                style: AppTypography.body(
                  13.5,
                  color: AppColors.text,
                  weight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                'Your claim for ${created.productName} has been registered with status ${created.statusLabel}.',
                textAlign: TextAlign.center,
                style: AppTypography.body(12.5, color: AppColors.textSubtle),
              ),
              const SizedBox(height: 18),
              ElevatedButton(
                onPressed: () => Navigator.pop(context, created),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.blue,
                  foregroundColor: Colors.white,
                ),
                child: const Text('Return to Claims Portal'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  InputDecoration _inputDecoration(String label) {
    return InputDecoration(
      labelText: label,
      labelStyle: AppTypography.body(12.5, color: AppColors.textSubtle),
      filled: true,
      fillColor: AppColors.bg,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: AppColors.border),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: AppColors.border),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: AppColors.blue, width: 1.5),
      ),
    );
  }
}
