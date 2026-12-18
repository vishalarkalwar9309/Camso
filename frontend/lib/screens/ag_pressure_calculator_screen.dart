import 'package:flutter/material.dart';

import '../components/calculator_ui.dart';
import '../components/selector_ui.dart';
import '../core/utils/ui_feedback.dart';
import '../models/technical_calculator.dart';
import '../repositories/technical_calculator_repository.dart';
import '../theme/colors.dart';
import '../theme/typography.dart';

typedef PressureAdvisorScreen = AgPressureCalculatorScreen;

class AgPressureCalculatorScreen extends StatefulWidget {
  final TechnicalCalculatorRepository? repository;
  final SavedCalculationEntry? initialEntry;

  const AgPressureCalculatorScreen({
    super.key,
    this.repository,
    this.initialEntry,
  });

  @override
  State<AgPressureCalculatorScreen> createState() =>
      _AgPressureCalculatorScreenState();
}

class _AgPressureCalculatorScreenState
    extends State<AgPressureCalculatorScreen> {
  final _formKey = GlobalKey<FormState>();
  late final TechnicalCalculatorRepository _repo =
      widget.repository ?? TechnicalCalculatorRepository();

  final _loadController = TextEditingController();
  final _tyreCountController = TextEditingController();
  final _speedController = TextEditingController();
  final _tyreSizeController = TextEditingController();

  PressureUnit _unit = PressureUnit.bar;
  String? _selectedSurface;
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
    if (inputs['unit'] != null) {
      _unit = PressureUnit.fromString(inputs['unit']?.toString());
    }
    if (inputs['axle_load_kg'] != null) {
      _loadController.text = inputs['axle_load_kg'].toString();
    }
    if (inputs['tyre_count'] != null) {
      _tyreCountController.text = inputs['tyre_count'].toString();
    }
    if (inputs['operating_speed_kmh'] != null) {
      _speedController.text = inputs['operating_speed_kmh'].toString();
    }
    if (inputs['tyre_size'] != null) {
      _tyreSizeController.text = inputs['tyre_size'].toString();
    }
    if (inputs['application_surface'] != null) {
      _selectedSurface = inputs['application_surface']?.toString();
    }
  }

  Future<void> _loadConfig() async {
    final cfg = await _repo.getSpecConfig(TechnicalToolType.pressureAdvisor);
    if (!mounted) return;
    setState(() {
      _config = cfg;
      _loadingConfig = false;
    });
  }

  @override
  void dispose() {
    _loadController.dispose();
    _tyreCountController.dispose();
    _speedController.dispose();
    _tyreSizeController.dispose();
    super.dispose();
  }

  void _reset() {
    _formKey.currentState?.reset();
    _loadController.clear();
    _tyreCountController.clear();
    _speedController.clear();
    _tyreSizeController.clear();
    setState(() {
      _unit = PressureUnit.bar;
      _selectedSurface = null;
      _errorMessage = null;
      _isPendingFormula = false;
    });
  }

  Future<void> _calculate() async {
    if (_calculating) return;
    if (!(_formKey.currentState?.validate() ?? false)) return;

    final loadKg = double.parse(_loadController.text.trim());
    final tyreCount = int.parse(_tyreCountController.text.trim());
    final speedText = _speedController.text.trim();
    final speedKmh = speedText.isNotEmpty ? double.tryParse(speedText) : null;

    final inputs = <String, dynamic>{
      'unit': _unit.symbol,
      'axle_load_kg': loadKg,
      'tyre_count': tyreCount,
      if (speedKmh != null) 'operating_speed_kmh': speedKmh,
      if (_tyreSizeController.text.trim().isNotEmpty)
        'tyre_size': _tyreSizeController.text.trim(),
      if (_selectedSurface != null) 'application_surface': _selectedSurface,
    };

    final summaryParts = [
      'Load: $loadKg kg',
      'Tyres: $tyreCount',
      if (speedKmh != null) 'Speed: $speedKmh km/h',
      'Unit: ${_unit.symbol}',
    ];

    setState(() {
      _calculating = true;
      _errorMessage = null;
      _isPendingFormula = false;
    });

    try {
      final result = await _repo.calculate(
        toolType: TechnicalToolType.pressureAdvisor,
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
            inputSummary: summaryParts.join(' · '),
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
    final surfaceOptions = _config?.optionsFor('application_surface') ?? const [];

    return Scaffold(
      backgroundColor: AppColors.bg,
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            SelectorHeader(
              title: 'PRESSURE ADVISOR',
              subtitle: 'Recommended inflation pressure by load & conditions',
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
                      if (!_loadingConfig && _config != null) ...[
                        if (_config!.safetyInformation.isNotEmpty) ...[
                          CalculatorNoticeBanner(
                            icon: Icons.health_and_safety_outlined,
                            message: _config!.safetyInformation.first,
                          ),
                          const SizedBox(height: 12),
                        ],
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
                              'OPERATING PARAMETERS',
                              style: AppTypography.heading(
                                15,
                                color: AppColors.navy,
                              ),
                            ),
                            const SizedBox(height: 14),
                            CalculatorUnitToggle<PressureUnit>(
                              label: 'Output Pressure Unit *',
                              options: const [
                                (PressureUnit.bar, 'bar'),
                                (PressureUnit.psi, 'psi'),
                              ],
                              selected: _unit,
                              onChanged: (u) => setState(() => _unit = u),
                            ),
                            const SizedBox(height: 14),
                            CalculatorUnitField(
                              label: 'Axle / Operating Load *',
                              hint: 'e.g. 4200',
                              unit: 'kg',
                              controller: _loadController,
                              approvedBound: _config?.boundFor('axle_load_kg'),
                              validator: (v) {
                                final parsed = double.tryParse((v ?? '').trim());
                                if (parsed == null || parsed <= 0) {
                                  return 'Enter a valid positive load in kg.';
                                }
                                return null;
                              },
                            ),
                            const SizedBox(height: 14),
                            CalculatorUnitField(
                              label: 'Number of Tyres on Axle *',
                              hint: 'e.g. 2',
                              unit: 'tyres',
                              controller: _tyreCountController,
                              keyboardType: TextInputType.number,
                              approvedBound: _config?.boundFor('tyre_count'),
                              validator: (v) {
                                final parsed = int.tryParse((v ?? '').trim());
                                if (parsed == null || parsed <= 0) {
                                  return 'Enter a valid positive number of tyres.';
                                }
                                return null;
                              },
                            ),
                            const SizedBox(height: 14),
                            CalculatorUnitField(
                              label: 'Operating Speed',
                              hint: 'e.g. 30',
                              unit: 'km/h',
                              controller: _speedController,
                              approvedBound:
                                  _config?.boundFor('operating_speed_kmh'),
                              validator: (v) {
                                final raw = (v ?? '').trim();
                                if (raw.isEmpty) return null;
                                final parsed = double.tryParse(raw);
                                if (parsed == null || parsed <= 0) {
                                  return 'Enter a valid positive speed in km/h.';
                                }
                                return null;
                              },
                            ),
                            const SizedBox(height: 14),
                            SelectorTextField(
                              label: 'Tyre Size / Specification',
                              hint: 'e.g. 460/70R24 (optional)',
                              controller: _tyreSizeController,
                            ),
                            if (surfaceOptions.isNotEmpty) ...[
                              const SizedBox(height: 14),
                              SelectorDropdownField(
                                label: 'Surface / Application',
                                hint: 'Select surface or application',
                                value: _selectedSurface,
                                items: surfaceOptions,
                                onChanged: (val) =>
                                    setState(() => _selectedSurface = val),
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
                              : const Icon(Icons.speed_outlined, size: 18),
                          label: Text(
                            _calculating
                                ? 'CALCULATING...'
                                : 'CALCULATE PRESSURE',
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
