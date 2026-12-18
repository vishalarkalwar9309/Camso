import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../components/selector_ui.dart';
import '../models/product.dart';
import '../repositories/product_repository.dart';
import '../services/product_discovery_service.dart';
import '../state/app_state.dart';
import '../theme/colors.dart';
import '../theme/typography.dart';

class RubberPadSelectorScreen extends StatefulWidget {
  final ProductRepository? repository;
  final ProductDiscoveryService? discoveryService;

  const RubberPadSelectorScreen({
    super.key,
    this.repository,
    this.discoveryService,
  });

  @override
  State<RubberPadSelectorScreen> createState() =>
      _RubberPadSelectorScreenState();
}

class _RubberPadSelectorScreenState extends State<RubberPadSelectorScreen> {
  final _formKey = GlobalKey<FormState>();
  final _keywordController = TextEditingController();

  late final ProductDiscoveryService _service;

  int _currentStep = 0; // 0 = Selection, 1 = Results

  bool _loadingOptions = true;
  String? _optionsError;
  SelectorCatalogOptions _options = const SelectorCatalogOptions();

  String? _selectedEquipment;
  String? _selectedPadWidth;
  String? _selectedShoeType;
  String? _validationError;

  bool _loadingResults = false;
  String? _resultsError;
  SelectorResult<Product>? _result;

  @override
  void initState() {
    super.initState();
    final repo = widget.repository ?? context.read<AppState>().productRepository;
    _service =
        widget.discoveryService ?? ProductDiscoveryService(productRepository: repo);
    _loadOptions();
  }

  @override
  void dispose() {
    _keywordController.dispose();
    super.dispose();
  }

  Future<void> _loadOptions() async {
    if (!mounted) return;
    setState(() {
      _loadingOptions = true;
      _optionsError = null;
    });
    try {
      final loaded = await _service.loadCatalogOptions();
      if (!mounted) return;
      setState(() {
        _options = loaded;
        _loadingOptions = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _optionsError = e.toString();
        _loadingOptions = false;
      });
    }
  }

  Future<void> _submit() async {
    setState(() => _validationError = null);
    if (!(_formKey.currentState?.validate() ?? false)) return;

    final query = _keywordController.text.trim();
    final hasInput = (_selectedEquipment != null &&
            _selectedEquipment!.isNotEmpty) ||
        (_selectedPadWidth != null && _selectedPadWidth!.isNotEmpty) ||
        (_selectedShoeType != null && _selectedShoeType!.isNotEmpty) ||
        query.isNotEmpty;

    if (!hasInput) {
      setState(() {
        _validationError =
            'Select an equipment model, pad width, shoe type, or enter a keyword.';
      });
      return;
    }

    setState(() {
      _currentStep = 1;
      _loadingResults = true;
      _resultsError = null;
    });

    try {
      final res = await _service.findRubberPads(
        RubberPadCriteria(
          equipmentModel: _selectedEquipment,
          padWidth: _selectedPadWidth,
          shoeType: _selectedShoeType,
          attachmentQuery: query,
        ),
      );
      if (!mounted) return;
      setState(() {
        _result = res;
        _loadingResults = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _resultsError = e.toString();
        _loadingResults = false;
      });
    }
  }

  void _resetAll() {
    setState(() {
      _currentStep = 0;
      _selectedEquipment = null;
      _selectedPadWidth = null;
      _selectedShoeType = null;
      _keywordController.clear();
      _validationError = null;
      _resultsError = null;
      _result = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.bg,
      body: SafeArea(
        child: Column(
          children: [
            SelectorHeader(
              title: 'RUBBER PAD SELECTOR',
              subtitle: 'Find compatible rubber pads',
              onReset: _resetAll,
            ),
            SelectorStepIndicator(
              steps: const ['Pad Criteria', 'Compatible Pads'],
              currentStep: _currentStep,
            ),
            const Divider(height: 1, color: AppColors.border),
            Expanded(
              child: _loadingOptions
                  ? const Center(
                      child: CircularProgressIndicator(color: AppColors.blue),
                    )
                  : _optionsError != null
                      ? _buildOptionsError()
                      : SingleChildScrollView(
                          padding: const EdgeInsets.all(20),
                          child: _currentStep == 0
                              ? _buildFormStep()
                              : _buildResultsStep(),
                        ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildOptionsError() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.cloud_off_outlined,
                size: 36, color: Color(0xFFDC2626)),
            const SizedBox(height: 12),
            Text(_optionsError!, textAlign: TextAlign.center),
            const SizedBox(height: 16),
            ElevatedButton.icon(
              onPressed: _loadOptions,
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

  Widget _buildFormStep() {
    return Form(
      key: _formKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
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
                Text(
                  'EQUIPMENT & PAD ATTRIBUTES',
                  style: AppTypography.heading(18, color: AppColors.blue),
                ),
                const SizedBox(height: 4),
                Text(
                  'Select equipment or pad specifications available in the current catalogue.',
                  style: AppTypography.body(12, color: AppColors.body),
                ),
                const SizedBox(height: 16),
                if (_options.equipmentModels.isNotEmpty) ...[
                  SelectorDropdownField(
                    label: 'Equipment Model',
                    hint: 'Select equipment model',
                    value: _selectedEquipment,
                    items: _options.equipmentModels,
                    onChanged: (val) =>
                        setState(() => _selectedEquipment = val),
                  ),
                  const SizedBox(height: 16),
                ],
                if (_options.padWidths.isNotEmpty) ...[
                  SelectorDropdownField(
                    label: 'Pad Width',
                    hint: 'Select pad width',
                    value: _selectedPadWidth,
                    items: _options.padWidths,
                    onChanged: (val) =>
                        setState(() => _selectedPadWidth = val),
                  ),
                  const SizedBox(height: 16),
                ],
                if (_options.shoeTypes.isNotEmpty) ...[
                  SelectorDropdownField(
                    label: 'Shoe Type',
                    hint: 'Select shoe type',
                    value: _selectedShoeType,
                    items: _options.shoeTypes,
                    onChanged: (val) =>
                        setState(() => _selectedShoeType = val),
                  ),
                  const SizedBox(height: 16),
                ],
                SelectorTextField(
                  label: 'Keyword / Mounting Note (Optional)',
                  hint: 'e.g. replaceable pad, bolt-on, 430 mm',
                  controller: _keywordController,
                ),
              ],
            ),
          ),
          if (_validationError != null) ...[
            const SizedBox(height: 12),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: const Color(0xFFFEF2F2),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: const Color(0xFFFCA5A5)),
              ),
              child: Row(
                children: [
                  const Icon(Icons.error_outline,
                      size: 18, color: Color(0xFFDC2626)),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      _validationError!,
                      style: AppTypography.body(
                        12,
                        color: const Color(0xFF991B1B),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 20),
          SizedBox(
            width: double.infinity,
            height: 48,
            child: ElevatedButton(
              onPressed: _submit,
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.orange,
                foregroundColor: Colors.white,
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              child: const Text('Find Rubber Pads'),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildResultsStep() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SelectorResultsView(
          isLoading: _loadingResults,
          errorMessage: _resultsError,
          result: _result,
          emptyTitle: 'No Matching Rubber Pads Found',
          emptyMessage:
              'No rubber pad products or pad-equipped assemblies in the current catalogue match your criteria.',
          onRetry: _submit,
          onModifySelections: () => setState(() => _currentStep = 0),
        ),
        if (!_loadingResults &&
            _resultsError == null &&
            (_result?.items.isNotEmpty ?? false)) ...[
          const SizedBox(height: 8),
          SizedBox(
            width: double.infinity,
            height: 46,
            child: OutlinedButton(
              onPressed: () => setState(() => _currentStep = 0),
              style: OutlinedButton.styleFrom(
                foregroundColor: AppColors.blue,
                side: const BorderSide(color: AppColors.blue),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              child: const Text('Modify Criteria'),
            ),
          ),
        ],
      ],
    );
  }
}
