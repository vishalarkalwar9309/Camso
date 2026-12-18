import 'package:flutter/material.dart';

import '../components/calculator_ui.dart';
import '../components/selector_ui.dart';
import '../core/utils/ui_feedback.dart';
import '../models/technical_calculator.dart';
import '../repositories/technical_calculator_repository.dart';
import '../theme/colors.dart';
import '../theme/typography.dart';

class MheIntensityCalculatorScreen extends StatefulWidget {
  final TechnicalCalculatorRepository? repository;
  final SavedCalculationEntry? initialEntry;

  const MheIntensityCalculatorScreen({
    super.key,
    this.repository,
    this.initialEntry,
  });

  @override
  State<MheIntensityCalculatorScreen> createState() =>
      _MheIntensityCalculatorScreenState();
}

class _MheIntensityCalculatorScreenState
    extends State<MheIntensityCalculatorScreen> {
  final _formKey = GlobalKey<FormState>();
  late final TechnicalCalculatorRepository _repo =
      widget.repository ?? TechnicalCalculatorRepository();

  final _equipmentTypeController = TextEditingController();
  final _loadController = TextEditingController();
  final _cycleDistanceController = TextEditingController();
  final _cyclesPerShiftController = TextEditingController();
  final _shiftHoursController = TextEditingController();

  String? _selectedEquipmentType;
  String? _selectedSurface;
  CalculatorSpecConfig? _config;
  bool _calculating = false;
  String? _errorMessage;
  bool _isPendingFormula = false;

  @override
  void initState() {
    super.initState();
    _restoreInitialInputs();
    _loadConfig();
  }

  void _restoreInitialInputs() {
    final inputs = widget.initialEntry?.inputs;
    if (inputs == null) return;
    if (inputs['equipment_type'] != null) {
      _selectedEquipmentType = inputs['equipment_type']?.toString();
      _equipmentTypeController.text = inputs['equipment_type'].toString();
    }
    if (inputs['rated_load_kg'] != null) {
      _loadController.text = inputs['rated_load_kg'].toString();
    }
    if (inputs['avg_distance_per_cycle_m'] != null) {
      _cycleDistanceController.text =
          inputs['avg_distance_per_cycle_m'].toString();
    }
    if (inputs['cycles_per_shift'] != null) {
      _cyclesPerShiftController.text = inputs['cycles_per_shift'].toString();
    }
    if (inputs['shift_duration_hrs'] != null) {
      _shiftHoursController.text = inputs['shift_duration_hrs'].toString();
    }
    if (inputs['surface_condition'] != null) {
      _selectedSurface = inputs['surface_condition']?.toString();
    }
  }

  Future<void> _loadConfig() async {
    final cfg =
        await _repo.getSpecConfig(TechnicalToolType.mheIntensityCalculator);
    if (!mounted) return;
    setState(() => _config = cfg);
  }

  @override
  void dispose() {
    _equipmentTypeController.dispose();
    _loadController.dispose();
    _cycleDistanceController.dispose();
    _cyclesPerShiftController.dispose();
    _shiftHoursController.dispose();
    super.dispose();
  }

  void _reset() {
    _formKey.currentState?.reset();
    _equipmentTypeController.clear();
    _loadController.clear();
    _cycleDistanceController.clear();
    _cyclesPerShiftController.clear();
    _shiftHoursController.clear();
    setState(() {
      _selectedEquipmentType = null;
      _selectedSurface = null;
      _errorMessage = null;
      _isPendingFormula = false;
    });
  }

  Future<void> _calculate() async {
    if (_calculating) return;
    if (!(_formKey.currentState?.validate() ?? false)) return;

    final equipmentTypeOptions =
        _config?.optionsFor('equipment_type') ?? const [];
    final equipmentType = equipmentTypeOptions.isNotEmpty
        ? (_selectedEquipmentType ?? '')
        : _equipmentTypeController.text.trim();

    final loadKg = double.parse(_loadController.text.trim());
    final distM = double.parse(_cycleDistanceController.text.trim());
    final cycles = double.parse(_cyclesPerShiftController.text.trim());
    final shiftHrs = double.parse(_shiftHoursController.text.trim());

    final inputs = <String, dynamic>{
      'equipment_type': equipmentType,
      'rated_load_kg': loadKg,
      'avg_distance_per_cycle_m': distM,
      'cycles_per_shift': cycles,
      'shift_duration_hrs': shiftHrs,
      if (_selectedSurface != null) 'surface_condition': _selectedSurface,
    };

    final summary =
        '$equipmentType · Load: $loadKg kg · $cycles cyc / $shiftHrs hrs';

    setState(() {
      _calculating = true;
      _errorMessage = null;
      _isPendingFormula = false;
    });

    try {
      final result = await _repo.calculate(
        toolType: TechnicalToolType.mheIntensityCalculator,
        inputs: inputs,
      );
      if (!mounted) return;
      setState(() => _calculating = false);
      await Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => CalculatorResultScreen(
            result: result,
            inputs: inputs,
            inputSummary: summary,
            repository: _repo,
          ),
        ),
      );
    } on CalculatorException catch (e) {
      if (!mounted) return;
      setState(() {
        _calculating = false;
        _errorMessage = e.message;
        _isPendingFormula = e.isFormulaPending;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _calculating = false;
        _errorMessage = CamsoFeedback.sanitizeError(e);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final equipmentOptions = _config?.optionsFor('equipment_type') ?? const [];
    final surfaceOptions = _config?.optionsFor('surface_condition') ?? const [];

    return Scaffold(
      backgroundColor: AppColors.bg,
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            SelectorHeader(
              title: 'MHE INTENSITY',
              subtitle: 'Material Handling Equipment operating intensity',
              onReset: _reset,
            ),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(16),
                child: Form(
                  key: _formKey,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (_errorMessage != null) ...[
                        CalculatorNoticeBanner(
                          icon: _isPendingFormula
                              ? Icons.info_outline
                              : Icons.error_outline,
                          message: _errorMessage!,
                          isError: !_isPendingFormula,
                          onRetry: _isPendingFormula ? null : _calculate,
                        ),
                        const SizedBox(height: 12),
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
                              'MHE OPERATING INPUTS',
                              style: AppTypography.heading(
                                15,
                                color: AppColors.navy,
                              ),
                            ),
                            const SizedBox(height: 14),
                            if (equipmentOptions.isNotEmpty)
                              SelectorDropdownField(
                                label: 'Equipment Type *',
                                hint: 'Select MHE equipment',
                                value: _selectedEquipmentType,
                                items: equipmentOptions,
                                validator: (v) => v == null
                                    ? 'Please select equipment type.'
                                    : null,
                                onChanged: (v) =>
                                    setState(() => _selectedEquipmentType = v),
                              )
                            else
                              SelectorTextField(
                                label: 'Equipment Type *',
                                hint: 'Enter MHE equipment model or type',
                                controller: _equipmentTypeController,
                                validator: (v) =>
                                    (v == null || v.trim().isEmpty)
                                        ? 'Enter equipment type.'
                                        : null,
                              ),
                            const SizedBox(height: 14),
                            CalculatorUnitField(
                              label: 'Operating / Carried Load *',
                              hint: 'e.g. 2500',
                              unit: 'kg',
                              controller: _loadController,
                              approvedBound:
                                  _config?.boundFor('rated_load_kg'),
                              validator: (v) {
                                final parsed = double.tryParse((v ?? '').trim());
                                if (parsed == null || parsed <= 0) {
                                  return 'Enter a valid positive load (kg).';
                                }
                                return null;
                              },
                            ),
                            const SizedBox(height: 14),
                            CalculatorUnitField(
                              label: 'Average Distance Per Cycle *',
                              hint: 'e.g. 120',
                              unit: 'm',
                              controller: _cycleDistanceController,
                              approvedBound: _config?.boundFor(
                                'avg_distance_per_cycle_m',
                              ),
                              validator: (v) {
                                final parsed = double.tryParse((v ?? '').trim());
                                if (parsed == null || parsed <= 0) {
                                  return 'Enter a valid positive cycle distance.';
                                }
                                return null;
                              },
                            ),
                            const SizedBox(height: 14),
                            CalculatorUnitField(
                              label: 'Cycles Per Shift *',
                              hint: 'e.g. 85',
                              unit: 'cycles',
                              controller: _cyclesPerShiftController,
                              keyboardType: TextInputType.number,
                              approvedBound:
                                  _config?.boundFor('cycles_per_shift'),
                              validator: (v) {
                                final parsed = double.tryParse((v ?? '').trim());
                                if (parsed == null || parsed <= 0) {
                                  return 'Enter a valid positive cycle count.';
                                }
                                return null;
                              },
                            ),
                            const SizedBox(height: 14),
                            CalculatorUnitField(
                              label: 'Shift Duration *',
                              hint: 'e.g. 8',
                              unit: 'hrs',
                              controller: _shiftHoursController,
                              approvedBound:
                                  _config?.boundFor('shift_duration_hrs'),
                              validator: (v) {
                                final parsed = double.tryParse((v ?? '').trim());
                                if (parsed == null || parsed <= 0) {
                                  return 'Enter a valid positive shift duration.';
                                }
                                return null;
                              },
                            ),
                            if (surfaceOptions.isNotEmpty) ...[
                              const SizedBox(height: 14),
                              SelectorDropdownField(
                                label: 'Floor / Surface Condition',
                                hint: 'Select floor condition (optional)',
                                value: _selectedSurface,
                                items: surfaceOptions,
                                onChanged: (v) =>
                                    setState(() => _selectedSurface = v),
                              ),
                            ],
                          ],
                        ),
                      ),
                      const SizedBox(height: 18),
                      SizedBox(
                        width: double.infinity,
                        height: 48,
                        child: ElevatedButton.icon(
                          onPressed: _calculating ? null : _calculate,
                          icon: _calculating
                              ? const SizedBox(
                                  width: 16,
                                  height: 16,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: Colors.white,
                                  ),
                                )
                              : const Icon(Icons.precision_manufacturing_outlined,
                                  size: 18),
                          label: Text(
                            _calculating
                                ? 'CALCULATING...'
                                : 'CALCULATE MHE INTENSITY',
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
      ),
    );
  }
}
