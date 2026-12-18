import 'package:flutter/material.dart';

import '../models/search_discovery_options.dart';
import '../services/search_media_service.dart';
import '../theme/colors.dart';
import '../theme/typography.dart';

/// Guided Search card replacing the old mock application chips with 5
/// structured, dependent dropdown controls.
class GuidedSearchSection extends StatelessWidget {
  final SearchDiscoveryOptions options;
  final String? selectedCategoryName;
  final String? selectedIndustrySegment;
  final String? selectedApplicationType;
  final String? selectedVehicleModel;
  final String? selectedEquipmentModel;
  final String? validationError;
  final ValueChanged<String?> onCategoryChanged;
  final ValueChanged<String?> onIndustryChanged;
  final ValueChanged<String?> onApplicationChanged;
  final ValueChanged<String?> onVehicleChanged;
  final ValueChanged<String?> onEquipmentChanged;
  final VoidCallback onSubmit;
  final VoidCallback onReset;

  const GuidedSearchSection({
    super.key,
    required this.options,
    required this.selectedCategoryName,
    required this.selectedIndustrySegment,
    required this.selectedApplicationType,
    required this.selectedVehicleModel,
    required this.selectedEquipmentModel,
    required this.validationError,
    required this.onCategoryChanged,
    required this.onIndustryChanged,
    required this.onApplicationChanged,
    required this.onVehicleChanged,
    required this.onEquipmentChanged,
    required this.onSubmit,
    required this.onReset,
  });

  bool get _hasAnySelection =>
      selectedCategoryName != null ||
      selectedIndustrySegment != null ||
      selectedApplicationType != null ||
      selectedVehicleModel != null ||
      selectedEquipmentModel != null;

  @override
  Widget build(BuildContext context) {
    final categoryItems = options.categoryNames;
    final industryItems = options.availableIndustrySegments(
      categoryName: selectedCategoryName,
      applicationType: selectedApplicationType,
    );
    final applicationItems = options.availableApplicationTypes(
      categoryName: selectedCategoryName,
      industrySegment: selectedIndustrySegment,
      vehicleModel: selectedVehicleModel,
    );
    final vehicleItems = options.availableVehicleModels(
      categoryName: selectedCategoryName,
      applicationType: selectedApplicationType,
      industrySegment: selectedIndustrySegment,
    );
    final equipmentItems = options.availableEquipmentModels(
      categoryName: selectedCategoryName,
      applicationType: selectedApplicationType,
      vehicleModel: selectedVehicleModel,
      industrySegment: selectedIndustrySegment,
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              'GUIDED SEARCH',
              style: AppTypography.body(
                11,
                color: AppColors.muted,
                weight: FontWeight.w700,
              ).copyWith(letterSpacing: 1.2),
            ),
            if (_hasAnySelection)
              TextButton(
                onPressed: onReset,
                style: TextButton.styleFrom(
                  padding: EdgeInsets.zero,
                  minimumSize: Size.zero,
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                child: Text(
                  'Reset',
                  style: AppTypography.body(
                    11,
                    color: AppColors.orange,
                    weight: FontWeight.w600,
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 10),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: AppColors.border),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _GuidedDropdown(
                label: 'Vehicle Model',
                hint: vehicleItems.isEmpty
                    ? 'No vehicle models available'
                    : 'Select vehicle model',
                value: selectedVehicleModel,
                items: vehicleItems,
                onChanged: onVehicleChanged,
              ),
              const SizedBox(height: 12),
              _GuidedDropdown(
                label: 'Equipment Model',
                hint: equipmentItems.isEmpty
                    ? 'No equipment models available'
                    : 'Select equipment model',
                value: selectedEquipmentModel,
                items: equipmentItems,
                onChanged: onEquipmentChanged,
              ),
              const SizedBox(height: 12),
              _GuidedDropdown(
                label: 'Application Type',
                hint: applicationItems.isEmpty
                    ? 'No application types available'
                    : 'Select application type',
                value: selectedApplicationType,
                items: applicationItems,
                onChanged: onApplicationChanged,
              ),
              const SizedBox(height: 12),
              _GuidedDropdown(
                label: 'Industry Segment',
                hint: industryItems.isEmpty
                    ? 'No industry segments available'
                    : 'Select industry segment',
                value: selectedIndustrySegment,
                items: industryItems,
                onChanged: onIndustryChanged,
              ),
              const SizedBox(height: 12),
              _GuidedDropdown(
                label: 'Category',
                hint: categoryItems.isEmpty
                    ? 'No categories available'
                    : 'Select category',
                value: selectedCategoryName,
                items: categoryItems,
                onChanged: onCategoryChanged,
              ),
              if (validationError != null) ...[
                const SizedBox(height: 12),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFEF2F2),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: const Color(0xFFFCA5A5)),
                  ),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.error_outline,
                        size: 16,
                        color: Color(0xFFDC2626),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          validationError!,
                          style: AppTypography.body(
                            11,
                            color: const Color(0xFF991B1B),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 14),
              SizedBox(
                width: double.infinity,
                height: 44,
                child: ElevatedButton.icon(
                  onPressed: onSubmit,
                  icon: const Icon(Icons.search, size: 17),
                  label: Text(
                    'Search Products',
                    style: AppTypography.body(
                      13,
                      color: Colors.white,
                      weight: FontWeight.w600,
                    ),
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
      ],
    );
  }
}

class _GuidedDropdown extends StatelessWidget {
  final String label;
  final String hint;
  final String? value;
  final List<String> items;
  final ValueChanged<String?> onChanged;

  const _GuidedDropdown({
    required this.label,
    required this.hint,
    required this.value,
    required this.items,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final validValue = (value != null && items.contains(value)) ? value : null;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: AppTypography.body(
            12,
            color: AppColors.text,
            weight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 5),
        DropdownButtonFormField<String>(
          initialValue: validValue,
          isExpanded: true,
          decoration: InputDecoration(
            filled: true,
            fillColor: items.isEmpty ? AppColors.bg : Colors.white,
            hintText: hint,
            hintStyle: AppTypography.body(12, color: AppColors.muted),
            contentPadding:
                const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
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
          ),
          items: items.isEmpty
              ? null
              : [
                  DropdownMenuItem<String>(
                    value: null,
                    child: Text(
                      'All $label',
                      style: AppTypography.body(12, color: AppColors.muted),
                    ),
                  ),
                  ...items.map(
                    (item) => DropdownMenuItem<String>(
                      value: item,
                      child: Text(
                        item,
                        overflow: TextOverflow.ellipsis,
                        style: AppTypography.body(12, color: AppColors.text),
                      ),
                    ),
                  ),
                ],
          onChanged: items.isEmpty ? null : onChanged,
        ),
      ],
    );
  }
}

/// Multi-attribute Search Filter Bottom Sheet supporting Equipment Model,
/// Vehicle Model, Application Type, Industry Segment, and Category.
class SearchFilterSheet extends StatefulWidget {
  final SearchDiscoveryOptions options;
  final SearchFilterCriteria initialCriteria;
  final ValueChanged<SearchFilterCriteria> onApply;

  const SearchFilterSheet({
    super.key,
    required this.options,
    required this.initialCriteria,
    required this.onApply,
  });

  @override
  State<SearchFilterSheet> createState() => _SearchFilterSheetState();
}

class _SearchFilterSheetState extends State<SearchFilterSheet> {
  late Set<String> _categories;
  late Set<String> _applications;
  late Set<String> _equipment;
  late Set<String> _vehicles;
  late Set<String> _industries;

  @override
  void initState() {
    super.initState();
    _categories = Set<String>.from(widget.initialCriteria.categories);
    _applications = Set<String>.from(widget.initialCriteria.applicationTypes);
    _equipment = Set<String>.from(widget.initialCriteria.equipmentModels);
    _vehicles = Set<String>.from(widget.initialCriteria.vehicleModels);
    _industries = Set<String>.from(widget.initialCriteria.industrySegments);
  }

  String? get _singleSelectedCategoryName => _categories.length == 1
      ? widget.options.categoryNameForId(_categories.first) ?? _categories.first
      : null;

  void _pruneIncompatibleSelections() {
    final allowedApps = _computeAllowedApplications().toSet();
    final allowedEq = _computeAllowedEquipment().toSet();
    final allowedVeh = _computeAllowedVehicles().toSet();
    final allowedInd = _computeAllowedIndustries().toSet();

    _applications.removeWhere((a) => !allowedApps.contains(a));
    _equipment.removeWhere((e) => !allowedEq.contains(e));
    _vehicles.removeWhere((v) => !allowedVeh.contains(v));
    _industries.removeWhere((i) => !allowedInd.contains(i));
  }

  List<String> _computeAllowedApplications() {
    if (_categories.isEmpty && _industries.isEmpty && _vehicles.isEmpty) {
      return widget.options.applicationTypes;
    }
    if (_categories.length == 1 || _industries.length == 1 || _vehicles.length == 1) {
      return widget.options.availableApplicationTypes(
        categoryName: _singleSelectedCategoryName,
        industrySegment: _industries.length == 1 ? _industries.first : null,
        vehicleModel: _vehicles.length == 1 ? _vehicles.first : null,
      );
    }
    final set = <String>{};
    for (final cat in _categories) {
      final name = widget.options.categoryNameForId(cat) ?? cat;
      set.addAll(widget.options.availableApplicationTypes(categoryName: name));
    }
    return set.toList()..sort();
  }

  List<String> _computeAllowedEquipment() {
    if (_categories.isEmpty &&
        _applications.isEmpty &&
        _vehicles.isEmpty &&
        _industries.isEmpty) {
      return widget.options.equipmentModels;
    }
    if (_categories.length <= 1) {
      return widget.options.availableEquipmentModels(
        categoryName: _singleSelectedCategoryName,
        applicationType: _applications.length == 1 ? _applications.first : null,
        vehicleModel: _vehicles.length == 1 ? _vehicles.first : null,
        industrySegment: _industries.length == 1 ? _industries.first : null,
      );
    }
    final set = <String>{};
    for (final cat in _categories) {
      final name = widget.options.categoryNameForId(cat) ?? cat;
      set.addAll(widget.options.availableEquipmentModels(categoryName: name));
    }
    return set.toList()..sort();
  }

  List<String> _computeAllowedVehicles() {
    return widget.options.availableVehicleModels(
      categoryName: _singleSelectedCategoryName,
      applicationType: _applications.length == 1 ? _applications.first : null,
      industrySegment: _industries.length == 1 ? _industries.first : null,
    );
  }

  List<String> _computeAllowedIndustries() {
    return widget.options.availableIndustrySegments(
      categoryName: _singleSelectedCategoryName,
      applicationType: _applications.length == 1 ? _applications.first : null,
    );
  }

  void _resetDraft() {
    setState(() {
      _categories.clear();
      _applications.clear();
      _equipment.clear();
      _vehicles.clear();
      _industries.clear();
    });
  }

  @override
  Widget build(BuildContext context) {
    final categoryItems = widget.options.categories;
    final appItems = _computeAllowedApplications();
    final eqItems = _computeAllowedEquipment();
    final vehItems = _computeAllowedVehicles();
    final indItems = _computeAllowedIndustries();

    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.72,
      maxChildSize: 0.92,
      minChildSize: 0.45,
      builder: (_, scrollController) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 18, 20, 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text(
                      'Search Filters',
                      style: AppTypography.heading(21, color: AppColors.blue),
                    ),
                    const Spacer(),
                    TextButton(
                      onPressed: _resetDraft,
                      child: Text(
                        'Reset Filters',
                        style: AppTypography.body(
                          12,
                          color: AppColors.orange,
                          weight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Expanded(
                  child: ListView(
                    controller: scrollController,
                    children: [
                      _buildCategoryGroup(categoryItems),
                      _buildChipGroup(
                        title: 'Application Type',
                        options: appItems,
                        selected: _applications,
                        emptyMessage: 'No application types available for current selection.',
                        onToggle: (val, checked) {
                          setState(() {
                            if (checked) {
                              _applications.add(val);
                            } else {
                              _applications.remove(val);
                            }
                            _pruneIncompatibleSelections();
                          });
                        },
                      ),
                      _buildChipGroup(
                        title: 'Equipment Model',
                        options: eqItems,
                        selected: _equipment,
                        emptyMessage: 'No equipment models available for current selection.',
                        onToggle: (val, checked) {
                          setState(() {
                            if (checked) {
                              _equipment.add(val);
                            } else {
                              _equipment.remove(val);
                            }
                          });
                        },
                      ),
                      _buildChipGroup(
                        title: 'Vehicle Model',
                        options: vehItems,
                        selected: _vehicles,
                        emptyMessage: 'Vehicle model options are not supplied in the current catalogue.',
                        onToggle: (val, checked) {
                          setState(() {
                            if (checked) {
                              _vehicles.add(val);
                            } else {
                              _vehicles.remove(val);
                            }
                            _pruneIncompatibleSelections();
                          });
                        },
                      ),
                      _buildChipGroup(
                        title: 'Industry Segment',
                        options: indItems,
                        selected: _industries,
                        emptyMessage: 'Industry segment options are not supplied in the current catalogue.',
                        onToggle: (val, checked) {
                          setState(() {
                            if (checked) {
                              _industries.add(val);
                            } else {
                              _industries.remove(val);
                            }
                            _pruneIncompatibleSelections();
                          });
                        },
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                SizedBox(
                  width: double.infinity,
                  height: 46,
                  child: ElevatedButton(
                    onPressed: () {
                      widget.onApply(
                        SearchFilterCriteria(
                          categories: _categories,
                          applicationTypes: _applications,
                          equipmentModels: _equipment,
                          vehicleModels: _vehicles,
                          industrySegments: _industries,
                        ),
                      );
                      Navigator.pop(context);
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.blue,
                      foregroundColor: Colors.white,
                      elevation: 0,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    child: Text(
                      'Apply Filters',
                      style: AppTypography.body(
                        14,
                        color: Colors.white,
                        weight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildCategoryGroup(List<Map<String, dynamic>> categoryItems) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Category',
            style: AppTypography.body(
              13,
              color: AppColors.text,
              weight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 8),
          if (categoryItems.isEmpty)
            Text(
              'No categories available from catalogue.',
              style: AppTypography.body(12, color: AppColors.muted),
            )
          else
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: categoryItems.map((cat) {
                final id = cat['id']?.toString().isNotEmpty == true
                    ? cat['id'].toString()
                    : cat['slug']?.toString() ?? '';
                final name = cat['name']?.toString() ?? id;
                final isSelected = _categories.contains(id);
                return FilterChip(
                  label: Text(name),
                  selected: isSelected,
                  onSelected: (checked) {
                    setState(() {
                      if (checked) {
                        _categories.add(id);
                      } else {
                        _categories.remove(id);
                      }
                      _pruneIncompatibleSelections();
                    });
                  },
                  selectedColor: AppColors.lightBlue,
                  backgroundColor: Colors.white,
                  checkmarkColor: AppColors.blue,
                  labelStyle: AppTypography.body(
                    12,
                    color: isSelected ? AppColors.blue : AppColors.body,
                    weight: isSelected ? FontWeight.w600 : FontWeight.w400,
                  ),
                  side: BorderSide(
                    color: isSelected ? AppColors.blue : AppColors.border,
                  ),
                );
              }).toList(),
            ),
        ],
      ),
    );
  }

  Widget _buildChipGroup({
    required String title,
    required List<String> options,
    required Set<String> selected,
    required String emptyMessage,
    required void Function(String val, bool checked) onToggle,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: AppTypography.body(
              13,
              color: AppColors.text,
              weight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 8),
          if (options.isEmpty)
            Text(
              emptyMessage,
              style: AppTypography.body(12, color: AppColors.muted),
            )
          else
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: options.map((opt) {
                final isSelected = selected.contains(opt);
                return FilterChip(
                  label: Text(opt),
                  selected: isSelected,
                  onSelected: (checked) => onToggle(opt, checked),
                  selectedColor: AppColors.lightBlue,
                  backgroundColor: Colors.white,
                  checkmarkColor: AppColors.blue,
                  labelStyle: AppTypography.body(
                    12,
                    color: isSelected ? AppColors.blue : AppColors.body,
                    weight: isSelected ? FontWeight.w600 : FontWeight.w400,
                  ),
                  side: BorderSide(
                    color: isSelected ? AppColors.blue : AppColors.border,
                  ),
                );
              }).toList(),
            ),
        ],
      ),
    );
  }
}

/// Inline listening & transcription status banner for Voice Search.
class VoiceListeningCard extends StatelessWidget {
  final bool isListening;
  final String recognizedText;
  final String? statusMessage;
  final bool isPermissionDenied;
  final VoidCallback onStop;
  final VoidCallback onCancel;
  final VoidCallback onSearchRecognized;
  final VoidCallback onDismissStatus;

  const VoiceListeningCard({
    super.key,
    required this.isListening,
    required this.recognizedText,
    required this.statusMessage,
    required this.isPermissionDenied,
    required this.onStop,
    required this.onCancel,
    required this.onSearchRecognized,
    required this.onDismissStatus,
  });

  @override
  Widget build(BuildContext context) {
    if (!isListening && statusMessage == null) {
      return const SizedBox.shrink();
    }

    if (statusMessage != null && !isListening) {
      return Container(
        width: double.infinity,
        margin: const EdgeInsets.only(bottom: 16),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: isPermissionDenied
              ? const Color(0xFFFEF2F2)
              : AppColors.lightBlue,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: isPermissionDenied
                ? const Color(0xFFFCA5A5)
                : const Color(0xFFC8CEDF),
          ),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(
              isPermissionDenied ? Icons.mic_off_outlined : Icons.mic_none,
              size: 18,
              color: isPermissionDenied
                  ? const Color(0xFFDC2626)
                  : AppColors.blue,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                statusMessage!,
                style: AppTypography.body(
                  12,
                  color: isPermissionDenied
                      ? const Color(0xFF991B1B)
                      : AppColors.blue,
                ),
              ),
            ),
            IconButton(
              onPressed: onDismissStatus,
              padding: EdgeInsets.zero,
              constraints: const BoxConstraints(minWidth: 28, minHeight: 28),
              icon: const Icon(Icons.close, size: 16, color: AppColors.muted),
            ),
          ],
        ),
      );
    }

    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.orange, width: 1.5),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: AppColors.orange.withValues(alpha: 0.14),
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.mic,
                  size: 18,
                  color: AppColors.orange,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Listening... Speak product name, PID, or size',
                  style: AppTypography.body(
                    13,
                    color: AppColors.text,
                    weight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
          if (recognizedText.trim().isNotEmpty) ...[
            const SizedBox(height: 10),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: AppColors.bg,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(
                recognizedText,
                style: AppTypography.body(13, color: AppColors.blue, weight: FontWeight.w600),
              ),
            ),
          ],
          const SizedBox(height: 12),
          Wrap(
            spacing: 10,
            runSpacing: 8,
            children: [
              OutlinedButton(
                onPressed: onCancel,
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppColors.body,
                  side: const BorderSide(color: AppColors.border),
                ),
                child: const Text('Cancel'),
              ),
              ElevatedButton(
                onPressed: onStop,
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.blue,
                  foregroundColor: Colors.white,
                  elevation: 0,
                ),
                child: const Text('Stop & Edit'),
              ),
              if (recognizedText.trim().isNotEmpty)
                ElevatedButton(
                  onPressed: onSearchRecognized,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.orange,
                    foregroundColor: Colors.white,
                    elevation: 0,
                  ),
                  child: const Text('Search Now'),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Preview, validation, and submission card for Image Search.
class ImageSearchPreviewCard extends StatelessWidget {
  final PickedSearchImage? image;
  final String? errorMessage;
  final bool isPermissionDenied;
  final bool isSubmitting;
  final String? integrationPendingMessage;
  final VoidCallback onReplace;
  final VoidCallback onRemove;
  final VoidCallback onSubmit;
  final VoidCallback onDismissError;

  const ImageSearchPreviewCard({
    super.key,
    required this.image,
    required this.errorMessage,
    required this.isPermissionDenied,
    required this.isSubmitting,
    required this.integrationPendingMessage,
    required this.onReplace,
    required this.onRemove,
    required this.onSubmit,
    required this.onDismissError,
  });

  @override
  Widget build(BuildContext context) {
    if (image == null && errorMessage == null) {
      return const SizedBox.shrink();
    }

    if (image == null && errorMessage != null) {
      return Container(
        width: double.infinity,
        margin: const EdgeInsets.only(bottom: 16),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: const Color(0xFFFEF2F2),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: const Color(0xFFFCA5A5)),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(
              isPermissionDenied
                  ? Icons.no_photography_outlined
                  : Icons.broken_image_outlined,
              size: 18,
              color: const Color(0xFFDC2626),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                errorMessage!,
                style: AppTypography.body(12, color: const Color(0xFF991B1B)),
              ),
            ),
            IconButton(
              onPressed: onDismissError,
              padding: EdgeInsets.zero,
              constraints: const BoxConstraints(minWidth: 28, minHeight: 28),
              icon: const Icon(Icons.close, size: 16, color: AppColors.muted),
            ),
          ],
        ),
      );
    }

    final picked = image!;
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.all(14),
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
              Text(
                'IMAGE SEARCH PREVIEW',
                style: AppTypography.body(
                  11,
                  color: AppColors.blue,
                  weight: FontWeight.w700,
                ).copyWith(letterSpacing: 0.8),
              ),
              const Spacer(),
              Text(
                picked.formattedSize,
                style: AppTypography.body(11, color: AppColors.muted),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: SizedBox(
                  width: 96,
                  height: 96,
                  child: Image.memory(
                    picked.bytes,
                    fit: BoxFit.cover,
                    errorBuilder: (_, __, ___) => Container(
                      color: AppColors.bg,
                      child: const Icon(
                        Icons.broken_image_outlined,
                        color: AppColors.muted,
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      picked.filename,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.body(
                        12,
                        color: AppColors.text,
                        weight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      children: [
                        OutlinedButton.icon(
                          onPressed: isSubmitting ? null : onReplace,
                          icon: const Icon(Icons.swap_horiz, size: 15),
                          label: const Text('Replace'),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: AppColors.blue,
                            side: const BorderSide(color: AppColors.border),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 6,
                            ),
                            minimumSize: Size.zero,
                            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          ),
                        ),
                        OutlinedButton.icon(
                          onPressed: isSubmitting ? null : onRemove,
                          icon: const Icon(Icons.delete_outline, size: 15),
                          label: const Text('Remove'),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: const Color(0xFFDC2626),
                            side: const BorderSide(color: Color(0xFFFCA5A5)),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 6,
                            ),
                            minimumSize: Size.zero,
                            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (integrationPendingMessage != null) ...[
            const SizedBox(height: 10),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: AppColors.lightBlue,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(
                integrationPendingMessage!,
                style: AppTypography.body(11, color: AppColors.blue),
              ),
            ),
          ],
          if (errorMessage != null) ...[
            const SizedBox(height: 10),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: const Color(0xFFFEF2F2),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(
                errorMessage!,
                style: AppTypography.body(11, color: const Color(0xFF991B1B)),
              ),
            ),
          ],
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            height: 42,
            child: ElevatedButton.icon(
              onPressed: isSubmitting ? null : onSubmit,
              icon: isSubmitting
                  ? const SizedBox(
                      width: 15,
                      height: 15,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Icon(Icons.image_search, size: 17),
              label: Text(
                isSubmitting ? 'Searching by Image...' : 'Search by Image',
              ),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.orange,
                foregroundColor: Colors.white,
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
