import 'package:flutter/material.dart';

import '../components/calculator_ui.dart';
import '../components/selector_ui.dart';
import '../core/utils/ui_feedback.dart';
import '../models/technical_calculator.dart';
import '../repositories/technical_calculator_repository.dart';
import '../theme/colors.dart';
import '../theme/typography.dart';

class LocsCalculatorScreen extends StatefulWidget {
  final TechnicalCalculatorRepository? repository;
  final SavedCalculationEntry? initialEntry;

  const LocsCalculatorScreen({
    super.key,
    this.repository,
    this.initialEntry,
  });

  @override
  State<LocsCalculatorScreen> createState() => _LocsCalculatorScreenState();
}

class _LocsCalculatorScreenState extends State<LocsCalculatorScreen> {
  final _formKey = GlobalKey<FormState>();
  late final TechnicalCalculatorRepository _repo =
      widget.repository ?? TechnicalCalculatorRepository();

  final _loadController = TextEditingController();
  final _speedController = TextEditingController();
  final _distanceController = TextEditingController();

  String? _selectedClass;
  CalculatorSpecConfig? _config;
  bool _loadingConfig = true;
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
    if (inputs['operating_load_kg'] != null) {
      _loadController.text = inputs['operating_load_kg'].toString();
    }
    if (inputs['travel_speed_kmh'] != null) {
      _speedController.text = inputs['travel_speed_kmh'].toString();
    }
    if (inputs['haul_distance_m'] != null) {
      _distanceController.text = inputs['haul_distance_m'].toString();
    }
    if (inputs['equipment_class'] != null) {
      _selectedClass = inputs['equipment_class']?.toString();
    }
  }

  Future<void> _loadConfig() async {
    final cfg = await _repo.getSpecConfig(TechnicalToolType.locsCalculator);
    if (!mounted) return;
    setState(() {
      _config = cfg;
      _loadingConfig = false;
    });
  }

  @override
  void dispose() {
    _loadController.dispose();
    _speedController.dispose();
    _distanceController.dispose();
    super.dispose();
  }

  void _reset() {
    _formKey.currentState?.reset();
    _loadController.clear();
    _speedController.clear();
    _distanceController.clear();
    setState(() {
      _selectedClass = null;
      _errorMessage = null;
      _isPendingFormula = false;
    });
  }

  Future<void> _calculate() async {
    if (_calculating) return;
    if (!(_formKey.currentState?.validate() ?? false)) return;

    final loadKg = double.parse(_loadController.text.trim());
    final speedKmh = double.parse(_speedController.text.trim());
    final distM = double.parse(_distanceController.text.trim());

    final inputs = <String, dynamic>{
      'operating_load_kg': loadKg,
      'travel_speed_kmh': speedKmh,
      'haul_distance_m': distM,
      if (_selectedClass != null) 'equipment_class': _selectedClass,
    };

    final summary =
        'Load: $loadKg kg · Speed: $speedKmh km/h · Distance: $distM m';

    setState(() {
      _calculating = true;
      _errorMessage = null;
      _isPendingFormula = false;
    });

    try {
      final result = await _repo.calculate(
        toolType: TechnicalToolType.locsCalculator,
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
    final classOptions = _config?.optionsFor('equipment_class') ?? const [];

    return Scaffold(
      backgroundColor: AppColors.bg,
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            SelectorHeader(
              title: 'LOCS CALCULATOR',
              subtitle: 'CEAT-approved LOCS operational evaluation',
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
                      if (!_loadingConfig && _config == null) ...[
                        const CalculatorNoticeBanner(
                          icon: Icons.info_outline,
                          message:
                              'Approved LOCS specification & formula service is pending backend integration. Inputs remain validated and ready for evaluation.',
                        ),
                        const SizedBox(height: 12),
                      ] else if (_config?.specificationNotes != null &&
                          _config!.specificationNotes!.trim().isNotEmpty) ...[
                        CalculatorNoticeBanner(
                          icon: Icons.info_outline,
                          message: _config!.specificationNotes!,
                        ),
                        const SizedBox(height: 12),
                      ],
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
                              'LOCS INPUT PARAMETERS',
                              style: AppTypography.heading(
                                15,
                                color: AppColors.navy,
                              ),
                            ),
                            const SizedBox(height: 14),
                            if (classOptions.isNotEmpty) ...[
                              SelectorDropdownField(
                                label: 'Approved Operating Category *',
                                hint: 'Select category',
                                value: _selectedClass,
                                items: classOptions,
                                validator: (v) =>
                                    v == null ? 'Please select a category.' : null,
                                onChanged: (v) =>
                                    setState(() => _selectedClass = v),
                              ),
                              const SizedBox(height: 14),
                            ],
                            CalculatorUnitField(
                              label: 'Operating Load *',
                              hint: 'e.g. 5000',
                              unit: 'kg',
                              controller: _loadController,
                              approvedBound:
                                  _config?.boundFor('operating_load_kg'),
                              validator: (v) {
                                final parsed = double.tryParse((v ?? '').trim());
                                if (parsed == null || parsed <= 0) {
                                  return 'Enter a valid positive operating load.';
                                }
                                return null;
                              },
                            ),
                            const SizedBox(height: 14),
                            CalculatorUnitField(
                              label: 'Travel Speed *',
                              hint: 'e.g. 18',
                              unit: 'km/h',
                              controller: _speedController,
                              approvedBound:
                                  _config?.boundFor('travel_speed_kmh'),
                              validator: (v) {
                                final parsed = double.tryParse((v ?? '').trim());
                                if (parsed == null || parsed <= 0) {
                                  return 'Enter a valid positive travel speed.';
                                }
                                return null;
                              },
                            ),
                            const SizedBox(height: 14),
                            CalculatorUnitField(
                              label: 'One-Way Cycle Distance *',
                              hint: 'e.g. 250',
                              unit: 'm',
                              controller: _distanceController,
                              approvedBound:
                                  _config?.boundFor('haul_distance_m'),
                              validator: (v) {
                                final parsed = double.tryParse((v ?? '').trim());
                                if (parsed == null || parsed <= 0) {
                                  return 'Enter a valid positive distance (m).';
                                }
                                return null;
                              },
                            ),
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
                              : const Icon(Icons.analytics_outlined, size: 18),
                          label: Text(
                            _calculating
                                ? 'CALCULATING...'
                                : 'CALCULATE LOCS',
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
