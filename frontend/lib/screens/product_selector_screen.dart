import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../components/selector_ui.dart';
import '../models/product.dart';
import '../repositories/product_repository.dart';
import '../services/product_discovery_service.dart';
import '../state/app_state.dart';
import '../theme/colors.dart';
import '../theme/typography.dart';

class ProductSelectorScreen extends StatefulWidget {
  final ProductRepository? repository;
  final ProductDiscoveryService? discoveryService;

  const ProductSelectorScreen({
    super.key,
    this.repository,
    this.discoveryService,
  });

  @override
  State<ProductSelectorScreen> createState() => _ProductSelectorScreenState();
}

class _ProductSelectorScreenState extends State<ProductSelectorScreen> {
  final _step1FormKey = GlobalKey<FormState>();
  final _step2FormKey = GlobalKey<FormState>();

  late final ProductDiscoveryService _service;

  int _currentStep = 0; // 0 = Range & Category, 1 = Equipment & App, 2 = Results

  bool _loadingOptions = true;
  String? _optionsError;
  SelectorCatalogOptions _options = const SelectorCatalogOptions();

  // Step 1 selections (retained when navigating backwards)
  String? _selectedProductType; // 'tires', 'tracks', 'all'
  String? _selectedCategoryId;
  String? _selectedCategoryName;

  // Step 2 selections (retained when navigating backwards)
  String? _selectedApplication;
  String? _selectedEquipment;
  String? _selectedSize;
  String? _stepValidationError;

  // Step 3 results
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

  List<Map<String, dynamic>> get _filteredCategories {
    if (_selectedProductType == null || _selectedProductType == 'all') {
      return _options.categories;
    }
    return _options.categories.where((cat) {
      final text =
          '${cat['name'] ?? ''} ${cat['slug'] ?? ''}'.toLowerCase();
      final isTrack = text.contains('track') || text.contains('excavator');
      return _selectedProductType == 'tracks' ? isTrack : !isTrack;
    }).toList();
  }

  void _nextFromStep1() {
    setState(() => _stepValidationError = null);
    if (!(_step1FormKey.currentState?.validate() ?? false)) return;
    if (_selectedProductType == null && _selectedCategoryId == null) {
      setState(() {
        _stepValidationError =
            'Please select a product range or category to continue.';
      });
      return;
    }
    setState(() {
      _currentStep = 1;
    });
  }

  Future<void> _submitStep2() async {
    setState(() => _stepValidationError = null);
    if (!(_step2FormKey.currentState?.validate() ?? false)) return;

    final hasSelection = (_selectedApplication != null &&
            _selectedApplication!.isNotEmpty) ||
        (_selectedEquipment != null && _selectedEquipment!.isNotEmpty) ||
        (_selectedSize != null && _selectedSize!.isNotEmpty);

    if (!hasSelection &&
        (_options.applications.isNotEmpty ||
            _options.equipmentModels.isNotEmpty ||
            _options.sizes.isNotEmpty)) {
      setState(() {
        _stepValidationError =
            'Select at least an application, equipment model, or size.';
      });
      return;
    }

    setState(() {
      _currentStep = 2;
      _loadingResults = true;
      _resultsError = null;
    });

    try {
      final res = await _service.selectProducts(
        ProductSelectorCriteria(
          productType:
              _selectedProductType == 'all' ? null : _selectedProductType,
          categoryId: _selectedCategoryId,
          application: _selectedApplication,
          equipmentModel: _selectedEquipment,
          size: _selectedSize,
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
      _selectedProductType = null;
      _selectedCategoryId = null;
      _selectedCategoryName = null;
      _selectedApplication = null;
      _selectedEquipment = null;
      _selectedSize = null;
      _stepValidationError = null;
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
              title: 'PRODUCT SELECTOR',
              subtitle: 'Guided tire & track selection',
              onReset: _resetAll,
            ),
            SelectorStepIndicator(
              steps: const ['Product Range', 'Equipment', 'Results'],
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
                          child: _buildCurrentStep(),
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
        child: Container(
          padding: const EdgeInsets.all(22),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: AppColors.border),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.cloud_off_outlined,
                  size: 36, color: Color(0xFFDC2626)),
              const SizedBox(height: 12),
              Text(
                'Unable to Load Selector Data',
                style: AppTypography.heading(18, color: AppColors.text),
              ),
              const SizedBox(height: 6),
              Text(
                _optionsError!,
                textAlign: TextAlign.center,
                style: AppTypography.body(13, color: AppColors.body),
              ),
              const SizedBox(height: 16),
              ElevatedButton.icon(
                onPressed: _loadOptions,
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
      ),
    );
  }

  Widget _buildCurrentStep() {
    switch (_currentStep) {
      case 0:
        return _buildStep1();
      case 1:
        return _buildStep2();
      case 2:
      default:
        return _buildStep3();
    }
  }

  Widget _buildStep1() {
    final categoryNames = _filteredCategories
        .map((c) => c['name']?.toString() ?? '')
        .where((n) => n.isNotEmpty)
        .toList();

    return Form(
      key: _step1FormKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _sectionCard(
            title: 'STEP 1: SELECT PRODUCT LINE',
            subtitle:
                'Choose whether you are looking for Compact Construction Tires or Tracks.',
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  children: [
                    _rangeChoiceChip('tires', 'Compact Construction Tires'),
                    _rangeChoiceChip('tracks', 'Tracks'),
                    _rangeChoiceChip('all', 'All Ranges'),
                  ],
                ),
                const SizedBox(height: 18),
                SelectorDropdownField(
                  label: 'Category (Optional if range selected)',
                  hint: 'Any category in selected range',
                  value: _selectedCategoryName,
                  items: categoryNames,
                  onChanged: (selectedName) {
                    setState(() {
                      _selectedCategoryName = selectedName;
                      if (selectedName == null) {
                        _selectedCategoryId = null;
                      } else {
                        final match = _filteredCategories.firstWhere(
                          (c) => c['name']?.toString() == selectedName,
                          orElse: () => <String, dynamic>{},
                        );
                        final id = match['id']?.toString() ?? '';
                        final slug = match['slug']?.toString() ?? '';
                        _selectedCategoryId = id.isNotEmpty ? id : slug;
                      }
                    });
                  },
                ),
              ],
            ),
          ),
          if (_stepValidationError != null) ...[
            const SizedBox(height: 12),
            _validationBanner(_stepValidationError!),
          ],
          const SizedBox(height: 20),
          SizedBox(
            width: double.infinity,
            height: 48,
            child: ElevatedButton(
              onPressed: _nextFromStep1,
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.blue,
                foregroundColor: Colors.white,
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              child: const Text('Next: Equipment & Application'),
            ),
          ),
        ],
      ),
    );
  }

  Widget _rangeChoiceChip(String value, String label) {
    final selected = _selectedProductType == value;
    return ChoiceChip(
      label: Text(label),
      selected: selected,
      onSelected: (isSelected) {
        setState(() {
          _selectedProductType = isSelected ? value : null;
          // Reset category if it no longer matches the selected range
          if (_selectedCategoryName != null &&
              !_filteredCategories
                  .any((c) => c['name']?.toString() == _selectedCategoryName)) {
            _selectedCategoryName = null;
            _selectedCategoryId = null;
          }
        });
      },
      selectedColor: AppColors.lightBlue,
      backgroundColor: Colors.white,
      showCheckmark: false,
      labelStyle: AppTypography.body(
        12,
        color: selected ? AppColors.blue : AppColors.body,
        weight: selected ? FontWeight.w700 : FontWeight.w500,
      ),
      side: BorderSide(
        color: selected ? AppColors.blue : AppColors.border,
      ),
    );
  }

  Widget _buildStep2() {
    return Form(
      key: _step2FormKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _sectionCard(
            title: 'STEP 2: EQUIPMENT & APPLICATION',
            subtitle:
                'Specify the application, machine model, or size from available catalogue data.',
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (_options.applications.isNotEmpty) ...[
                  SelectorDropdownField(
                    label: 'Application',
                    hint: 'Select an application',
                    value: _selectedApplication,
                    items: _options.applications,
                    onChanged: (val) =>
                        setState(() => _selectedApplication = val),
                  ),
                  const SizedBox(height: 16),
                ],
                if (_options.equipmentModels.isNotEmpty) ...[
                  SelectorDropdownField(
                    label: 'Compatible Equipment Model',
                    hint: 'Select an equipment model',
                    value: _selectedEquipment,
                    items: _options.equipmentModels,
                    onChanged: (val) =>
                        setState(() => _selectedEquipment = val),
                  ),
                  const SizedBox(height: 16),
                ],
                if (_options.sizes.isNotEmpty)
                  SelectorDropdownField(
                    label: 'Tire / Track Size (Optional)',
                    hint: 'Any available size',
                    value: _selectedSize,
                    items: _options.sizes,
                    onChanged: (val) => setState(() => _selectedSize = val),
                  ),
                if (_options.applications.isEmpty &&
                    _options.equipmentModels.isEmpty &&
                    _options.sizes.isEmpty)
                  Text(
                    'No additional equipment or application attributes are currently available in the catalogue.',
                    style: AppTypography.body(13, color: AppColors.body),
                  ),
              ],
            ),
          ),
          if (_stepValidationError != null) ...[
            const SizedBox(height: 12),
            _validationBanner(_stepValidationError!),
          ],
          const SizedBox(height: 20),
          Row(
            children: [
              Expanded(
                child: SizedBox(
                  height: 48,
                  child: OutlinedButton(
                    onPressed: () {
                      setState(() {
                        _stepValidationError = null;
                        _currentStep = 0;
                      });
                    },
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppColors.blue,
                      side: const BorderSide(color: AppColors.border),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    child: const Text('Back'),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                flex: 2,
                child: SizedBox(
                  height: 48,
                  child: ElevatedButton(
                    onPressed: _submitStep2,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.orange,
                      foregroundColor: Colors.white,
                      elevation: 0,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    child: const Text('Find Products'),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildStep3() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SelectorResultsView(
          isLoading: _loadingResults,
          errorMessage: _resultsError,
          result: _result,
          emptyTitle: 'No Matching Products Found',
          emptyMessage:
              'No products in the current catalogue match your selected range, application, and equipment.',
          onRetry: _submitStep2,
          onModifySelections: () {
            setState(() => _currentStep = 1);
          },
        ),
        if (!_loadingResults && _resultsError == null && (_result?.items.isNotEmpty ?? false)) ...[
          const SizedBox(height: 8),
          SizedBox(
            width: double.infinity,
            height: 46,
            child: OutlinedButton(
              onPressed: () => setState(() => _currentStep = 1),
              style: OutlinedButton.styleFrom(
                foregroundColor: AppColors.blue,
                side: const BorderSide(color: AppColors.blue),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              child: const Text('Modify Selections'),
            ),
          ),
        ],
      ],
    );
  }

  Widget _sectionCard({
    required String title,
    required String subtitle,
    required Widget child,
  }) {
    return Container(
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
            title,
            style: AppTypography.heading(18, color: AppColors.blue),
          ),
          const SizedBox(height: 4),
          Text(
            subtitle,
            style: AppTypography.body(12, color: AppColors.body),
          ),
          const SizedBox(height: 16),
          child,
        ],
      ),
    );
  }

  Widget _validationBanner(String message) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFFFEF2F2),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: const Color(0xFFFCA5A5)),
      ),
      child: Row(
        children: [
          const Icon(Icons.error_outline, size: 18, color: Color(0xFFDC2626)),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              message,
              style: AppTypography.body(12, color: const Color(0xFF991B1B)),
            ),
          ),
        ],
      ),
    );
  }
}
