import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../components/selector_ui.dart';
import '../models/product.dart';
import '../repositories/product_repository.dart';
import '../services/product_discovery_service.dart';
import '../state/app_state.dart';
import '../theme/colors.dart';
import '../theme/typography.dart';

class ReverseTrackSelectorScreen extends StatefulWidget {
  final ProductRepository? repository;
  final ProductDiscoveryService? discoveryService;

  const ReverseTrackSelectorScreen({
    super.key,
    this.repository,
    this.discoveryService,
  });

  @override
  State<ReverseTrackSelectorScreen> createState() =>
      _ReverseTrackSelectorScreenState();
}

class _ReverseTrackSelectorScreenState
    extends State<ReverseTrackSelectorScreen> {
  final _formKey = GlobalKey<FormState>();
  final _partOrSizeController = TextEditingController();

  late final ProductDiscoveryService _service;

  int _currentStep = 0; // 0 = Details, 1 = Results

  bool _loadingOptions = true;
  String? _optionsError;
  SelectorCatalogOptions _options = const SelectorCatalogOptions();

  String? _selectedEquipment;
  String? _selectedWidth;
  String? _selectedPitch;
  String? _selectedLinks;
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
    _partOrSizeController.dispose();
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

    final partQuery = _partOrSizeController.text.trim();
    final hasInput = (_selectedEquipment != null &&
            _selectedEquipment!.isNotEmpty) ||
        (_selectedWidth != null && _selectedWidth!.isNotEmpty) ||
        (_selectedPitch != null && _selectedPitch!.isNotEmpty) ||
        (_selectedLinks != null && _selectedLinks!.isNotEmpty) ||
        partQuery.isNotEmpty;

    if (!hasInput) {
      setState(() {
        _validationError =
            'Enter a track size / PID or select equipment or track dimensions.';
      });
      return;
    }

    setState(() {
      _currentStep = 1;
      _loadingResults = true;
      _resultsError = null;
    });

    try {
      final res = await _service.findReplacementTracks(
        ReverseTrackCriteria(
          equipmentModel: _selectedEquipment,
          width: _selectedWidth,
          pitch: _selectedPitch,
          links: _selectedLinks,
          partNumberOrSize: partQuery,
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
      _selectedWidth = null;
      _selectedPitch = null;
      _selectedLinks = null;
      _partOrSizeController.clear();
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
              title: 'REVERSE TRACK SELECTOR',
              subtitle: 'Identify replacement tracks',
              onReset: _resetAll,
            ),
            SelectorStepIndicator(
              steps: const ['Track Details', 'Replacement Tracks'],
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
                  'EQUIPMENT & TRACK DETAILS',
                  style: AppTypography.heading(18, color: AppColors.blue),
                ),
                const SizedBox(height: 4),
                Text(
                  'Enter an existing track size/PID or choose equipment and track dimensions.',
                  style: AppTypography.body(12, color: AppColors.body),
                ),
                const SizedBox(height: 16),
                SelectorTextField(
                  label: 'Track Size or Part Number / PID',
                  hint: 'e.g. 400x86x52 or CTL400',
                  controller: _partOrSizeController,
                ),
                if (_options.equipmentModels.isNotEmpty) ...[
                  const SizedBox(height: 16),
                  SelectorDropdownField(
                    label: 'Equipment Model',
                    hint: 'Select equipment model',
                    value: _selectedEquipment,
                    items: _options.equipmentModels,
                    onChanged: (val) =>
                        setState(() => _selectedEquipment = val),
                  ),
                ],
                if (_options.trackWidths.isNotEmpty) ...[
                  const SizedBox(height: 16),
                  SelectorDropdownField(
                    label: 'Track Width',
                    hint: 'Select track width',
                    value: _selectedWidth,
                    items: _options.trackWidths,
                    onChanged: (val) => setState(() => _selectedWidth = val),
                  ),
                ],
                if (_options.trackPitches.isNotEmpty) ...[
                  const SizedBox(height: 16),
                  SelectorDropdownField(
                    label: 'Track Pitch',
                    hint: 'Select track pitch',
                    value: _selectedPitch,
                    items: _options.trackPitches,
                    onChanged: (val) => setState(() => _selectedPitch = val),
                  ),
                ],
                if (_options.trackLinks.isNotEmpty) ...[
                  const SizedBox(height: 16),
                  SelectorDropdownField(
                    label: 'Number of Links',
                    hint: 'Select link count',
                    value: _selectedLinks,
                    items: _options.trackLinks,
                    onChanged: (val) => setState(() => _selectedLinks = val),
                  ),
                ],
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
              child: const Text('Find Replacement Tracks'),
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
          emptyTitle: 'No Replacement Tracks Found',
          emptyMessage:
              'No tracks in the current catalogue match those dimensions, PID, or equipment details.',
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
              child: const Text('Back to Track Details'),
            ),
          ),
        ],
      ],
    );
  }
}
