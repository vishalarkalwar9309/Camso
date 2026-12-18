import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../components/selector_ui.dart';
import '../models/dealer_stock_pricing.dart';
import '../repositories/stock_pricing_repository.dart';
import '../state/app_state.dart';
import '../theme/colors.dart';
import '../theme/typography.dart';

class DealerStockReportScreen extends StatefulWidget {
  final StockPricingRepository? repository;

  const DealerStockReportScreen({super.key, this.repository});

  @override
  State<DealerStockReportScreen> createState() =>
      _DealerStockReportScreenState();
}

class _DealerStockReportScreenState extends State<DealerStockReportScreen> {
  final _formKey = GlobalKey<FormState>();
  late final StockPricingRepository _repo =
      widget.repository ?? StockPricingRepository();

  final _productNameController = TextEditingController();
  final _productCodeController = TextEditingController();
  final _quantityController = TextEditingController();
  final _leadTimeController = TextEditingController();
  final _locationController = TextEditingController();
  final _notesController = TextEditingController();

  String? _selectedProductId;
  String? _selectedStatus;
  String? _selectedLocation;
  StockReportConfig? _config;

  bool _submitting = false;
  String? _submitError;
  StockReportSubmissionResult? _submittedResult;

  static const List<String> _defaultStatuses = [
    'In Stock',
    'Low Stock',
    'Out of Stock',
    'Made to Order',
  ];

  @override
  void initState() {
    super.initState();
    _loadConfig();
  }

  Future<void> _loadConfig() async {
    final cfg = await _repo.getStockReportConfig();
    if (!mounted) return;
    setState(() => _config = cfg);
  }

  @override
  void dispose() {
    _productNameController.dispose();
    _productCodeController.dispose();
    _quantityController.dispose();
    _leadTimeController.dispose();
    _locationController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  Future<void> _submitReport() async {
    if (_submitting) return;
    if (!(_formKey.currentState?.validate() ?? false)) return;

    final qty = int.parse(_quantityController.text.trim());
    final locationValue =
        (_config?.locationOptions.isNotEmpty ?? false)
            ? _selectedLocation
            : _locationController.text.trim();

    setState(() {
      _submitting = true;
      _submitError = null;
    });

    try {
      final result = await _repo.submitStockReport(
        productId: _selectedProductId,
        productName: _productNameController.text,
        productCode: _productCodeController.text,
        stockStatus: _selectedStatus!,
        stockQuantity: qty,
        leadTime: _leadTimeController.text,
        location: locationValue,
        notes: _notesController.text,
      );
      if (!mounted) return;
      setState(() {
        _submitting = false;
        _submittedResult = result;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Stock report submitted (${result.reference}).'),
          backgroundColor: const Color(0xFF10B981),
        ),
      );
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
    final products = context.watch<AppState>().productItems;
    final statusItems = (_config?.statusOptions.isNotEmpty ?? false)
        ? _config!.statusOptions
        : _defaultStatuses;
    final locationOptions = _config?.locationOptions ?? const [];

    return Scaffold(
      backgroundColor: AppColors.bg,
      appBar: AppBar(
        backgroundColor: AppColors.blue,
        foregroundColor: Colors.white,
        title: Text(
          'DEALER STOCK REPORT',
          style: AppTypography.heading(20, color: Colors.white),
        ),
      ),
      body: Column(
        children: [
          Container(height: 2, color: AppColors.orange),
          Expanded(
            child: _submittedResult != null
                ? _buildSuccessView(_submittedResult!)
                : SingleChildScrollView(
                    padding: const EdgeInsets.all(16),
                    child: Form(
                      key: _formKey,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          if (_submitting) ...[
                            const LinearProgressIndicator(
                              minHeight: 4,
                              color: AppColors.orange,
                              backgroundColor: AppColors.lightBlue,
                            ),
                            const SizedBox(height: 12),
                          ],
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
                                  'STOCK & AVAILABILITY DETAILS',
                                  style: AppTypography.heading(
                                    15,
                                    color: AppColors.navy,
                                  ),
                                ),
                                const SizedBox(height: 14),
                                if (products.isNotEmpty) ...[
                                  DropdownButtonFormField<String>(
                                    initialValue: _selectedProductId,
                                    isExpanded: true,
                                    decoration: InputDecoration(
                                      labelText:
                                          'Select Catalogue Product (Optional)',
                                      filled: true,
                                      fillColor: Colors.white,
                                      border: OutlineInputBorder(
                                        borderRadius: BorderRadius.circular(12),
                                        borderSide: const BorderSide(
                                          color: AppColors.border,
                                        ),
                                      ),
                                    ),
                                    items: products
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
                                          final p = products
                                              .firstWhere((e) => e.id == val);
                                          _productNameController.text = p.name;
                                          _productCodeController.text = p.pid;
                                        }
                                      });
                                    },
                                  ),
                                  const SizedBox(height: 14),
                                ],
                                SelectorTextField(
                                  label: 'Product Name *',
                                  hint: 'e.g. SKS S1 Skid Steer Tire',
                                  controller: _productNameController,
                                  validator: (v) {
                                    if (v == null || v.trim().isEmpty) {
                                      return 'Please enter the product name.';
                                    }
                                    return null;
                                  },
                                ),
                                const SizedBox(height: 14),
                                SelectorTextField(
                                  label: 'Product Identifier / PID',
                                  hint: 'e.g. SKS-S1-10-16.5 (optional)',
                                  controller: _productCodeController,
                                ),
                                const SizedBox(height: 14),
                                SelectorDropdownField(
                                  label: 'Stock Status *',
                                  hint: 'Select current stock status',
                                  value: _selectedStatus,
                                  items: statusItems,
                                  validator: (v) => v == null
                                      ? 'Please select stock status.'
                                      : null,
                                  onChanged: (v) =>
                                      setState(() => _selectedStatus = v),
                                ),
                                const SizedBox(height: 14),
                                SelectorTextField(
                                  label: 'Quantity on Hand (units) *',
                                  hint: 'e.g. 24',
                                  controller: _quantityController,
                                  keyboardType: TextInputType.number,
                                  validator: (v) {
                                    final parsed =
                                        int.tryParse((v ?? '').trim());
                                    if (parsed == null || parsed < 0) {
                                      return 'Enter a valid non-negative integer quantity.';
                                    }
                                    return null;
                                  },
                                ),
                                const SizedBox(height: 14),
                                SelectorTextField(
                                  label: (_config?.isRequired('lead_time') ??
                                          false)
                                      ? 'Estimated Lead Time *'
                                      : 'Estimated Lead Time',
                                  hint: 'e.g. 3–5 business days',
                                  controller: _leadTimeController,
                                  validator: (_config?.isRequired('lead_time') ??
                                          false)
                                      ? (v) => (v == null || v.trim().isEmpty)
                                          ? 'Please enter an estimated lead time.'
                                          : null
                                      : null,
                                ),
                                const SizedBox(height: 14),
                                if (locationOptions.isNotEmpty)
                                  SelectorDropdownField(
                                    label: 'Warehouse / Location',
                                    hint: 'Select branch or warehouse',
                                    value: _selectedLocation,
                                    items: locationOptions,
                                    onChanged: (v) =>
                                        setState(() => _selectedLocation = v),
                                  )
                                else
                                  SelectorTextField(
                                    label: 'Warehouse / Location',
                                    hint: 'e.g. Munich Central Depot (optional)',
                                    controller: _locationController,
                                  ),
                                const SizedBox(height: 14),
                                SelectorTextField(
                                  label: 'Additional Notes',
                                  hint: 'Optional allocation or restock notes',
                                  controller: _notesController,
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 18),
                          SizedBox(
                            width: double.infinity,
                            height: 48,
                            child: ElevatedButton.icon(
                              onPressed: _submitting ? null : _submitReport,
                              icon: _submitting
                                  ? const SizedBox(
                                      width: 16,
                                      height: 16,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                        color: Colors.white,
                                      ),
                                    )
                                  : const Icon(Icons.inventory_2_outlined,
                                      size: 18),
                              label: Text(
                                _submitting
                                    ? 'SUBMITTING REPORT...'
                                    : 'SUBMIT STOCK REPORT',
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

  Widget _buildSuccessView(StockReportSubmissionResult res) {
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
              const Icon(Icons.check_circle,
                  color: Color(0xFF10B981), size: 52),
              const SizedBox(height: 12),
              Text(
                'STOCK REPORT RECORDED',
                style: AppTypography.heading(22, color: AppColors.blue),
              ),
              const SizedBox(height: 6),
              Text(
                'Reference: ${res.reference}',
                style: AppTypography.body(
                  13.5,
                  color: AppColors.text,
                  weight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                '${res.productName} · ${res.statusLabel}'
                '${res.quantity != null ? ' · ${res.quantity} units' : ''}',
                textAlign: TextAlign.center,
                style: AppTypography.body(12.5, color: AppColors.textSubtle),
              ),
              const SizedBox(height: 18),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  OutlinedButton(
                    onPressed: () {
                      setState(() {
                        _submittedResult = null;
                      });
                    },
                    child: const Text('Report Another'),
                  ),
                  const SizedBox(width: 10),
                  ElevatedButton(
                    onPressed: () => Navigator.pop(context),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.blue,
                      foregroundColor: Colors.white,
                    ),
                    child: const Text('Done'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
