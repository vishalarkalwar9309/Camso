import 'package:flutter/material.dart';

import '../components/calculator_ui.dart';
import '../components/selector_ui.dart';
import '../core/utils/ui_feedback.dart';
import '../models/technical_calculator.dart';
import '../repositories/technical_calculator_repository.dart';
import '../theme/colors.dart';
import '../theme/typography.dart';

class TkphCalculatorScreen extends StatefulWidget {
  final TechnicalCalculatorRepository? repository;
  final SavedCalculationEntry? initialEntry;

  const TkphCalculatorScreen({
    super.key,
    this.repository,
    this.initialEntry,
  });

  @override
  State<TkphCalculatorScreen> createState() => _TkphCalculatorScreenState();
}

class _TkphCalculatorScreenState extends State<TkphCalculatorScreen> {
  final _formKey = GlobalKey<FormState>();
  late final TechnicalCalculatorRepository _repo =
      widget.repository ?? TechnicalCalculatorRepository();

  final _emptyLoadController = TextEditingController();
  final _loadedLoadController = TextEditingController();
  final _cycleDistanceController = TextEditingController();
  final _cyclesPerHourController = TextEditingController();
  final _ambientTempController = TextEditingController();

  String? _selectedTyreSize;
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
    if (inputs['empty_tyre_load_t'] != null) {
      _emptyLoadController.text = inputs['empty_tyre_load_t'].toString();
    }
    if (inputs['loaded_tyre_load_t'] != null) {
      _loadedLoadController.text = inputs['loaded_tyre_load_t'].toString();
    }
    if (inputs['cycle_distance_km'] != null) {
      _cycleDistanceController.text = inputs['cycle_distance_km'].toString();
    }
    if (inputs['cycles_per_hour'] != null) {
      _cyclesPerHourController.text = inputs['cycles_per_hour'].toString();
    }
    if (inputs['ambient_temp_c'] != null) {
      _ambientTempController.text = inputs['ambient_temp_c'].toString();
    }
    if (inputs['tyre_size'] != null) {
      _selectedTyreSize = inputs['tyre_size']?.toString();
    }
  }

  Future<void> _loadConfig() async {
    final cfg = await _repo.getSpecConfig(TechnicalToolType.tkphSelector);
    if (!mounted) return;
    setState(() => _config = cfg);
  }

  @override
  void dispose() {
    _emptyLoadController.dispose();
    _loadedLoadController.dispose();
    _cycleDistanceController.dispose();
    _cyclesPerHourController.dispose();
    _ambientTempController.dispose();
    super.dispose();
  }

  void _reset() {
    _formKey.currentState?.reset();
    _emptyLoadController.clear();
    _loadedLoadController.clear();
    _cycleDistanceController.clear();
    _cyclesPerHourController.clear();
    _ambientTempController.clear();
    setState(() {
      _selectedTyreSize = null;
      _errorMessage = null;
      _isPendingFormula = false;
    });
  }

  Future<void> _calculate() async {
    if (_calculating) return;
    if (!(_formKey.currentState?.validate() ?? false)) return;

    final emptyLoad = double.parse(_emptyLoadController.text.trim());
    final loadedLoad = double.parse(_loadedLoadController.text.trim());
    final distanceKm = double.parse(_cycleDistanceController.text.trim());
    final cyclesPerHour = double.parse(_cyclesPerHourController.text.trim());
    final ambientTemp = _ambientTempController.text.trim().isNotEmpty
        ? double.tryParse(_ambientTempController.text.trim())
        : null;

    final inputs = <String, dynamic>{
      'empty_tyre_load_t': emptyLoad,
      'loaded_tyre_load_t': loadedLoad,
      'cycle_distance_km': distanceKm,
      'cycles_per_hour': cyclesPerHour,
      if (ambientTemp != null) 'ambient_temp_c': ambientTemp,
      if (_selectedTyreSize != null) 'tyre_size': _selectedTyreSize,
    };

    final summary =
        'Empty: $emptyLoad t · Loaded: $loadedLoad t · Dist: $distanceKm km · $cyclesPerHour cyc/hr';

    setState(() {
      _calculating = true;
      _errorMessage = null;
      _isPendingFormula = false;
    });

    try {
      final result = await _repo.calculate(
        toolType: TechnicalToolType.tkphSelector,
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
    final tyreSizes = _config?.optionsFor('tyre_size') ?? const [];

    return Scaffold(
      backgroundColor: AppColors.bg,
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            SelectorHeader(
              title: 'TKPH SELECTOR',
              subtitle: 'Tonne-Kilometres Per Hour & tyre match guidance',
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
                              'OPERATING DUTY PARAMETERS',
                              style: AppTypography.heading(
                                15,
                                color: AppColors.navy,
                              ),
                            ),
                            const SizedBox(height: 14),
                            CalculatorUnitField(
                              label: 'Empty Tyre Load *',
                              hint: 'e.g. 3.5',
                              unit: 't',
                              controller: _emptyLoadController,
                              approvedBound:
                                  _config?.boundFor('empty_tyre_load_t'),
                              validator: (v) {
                                final parsed = double.tryParse((v ?? '').trim());
                                if (parsed == null || parsed <= 0) {
                                  return 'Enter a valid positive empty load (t).';
                                }
                                return null;
                              },
                            ),
                            const SizedBox(height: 14),
                            CalculatorUnitField(
                              label: 'Loaded Tyre Load *',
                              hint: 'e.g. 6.2',
                              unit: 't',
                              controller: _loadedLoadController,
                              approvedBound:
                                  _config?.boundFor('loaded_tyre_load_t'),
                              validator: (v) {
                                final parsed = double.tryParse((v ?? '').trim());
                                if (parsed == null || parsed <= 0) {
                                  return 'Enter a valid positive loaded load (t).';
                                }
                                return null;
                              },
                            ),
                            const SizedBox(height: 14),
                            CalculatorUnitField(
                              label: 'Round-Trip Cycle Distance *',
                              hint: 'e.g. 2.4',
                              unit: 'km',
                              controller: _cycleDistanceController,
                              approvedBound:
                                  _config?.boundFor('cycle_distance_km'),
                              validator: (v) {
                                final parsed = double.tryParse((v ?? '').trim());
                                if (parsed == null || parsed <= 0) {
                                  return 'Enter a valid positive cycle distance (km).';
                                }
                                return null;
                              },
                            ),
                            const SizedBox(height: 14),
                            CalculatorUnitField(
                              label: 'Cycles Per Hour *',
                              hint: 'e.g. 6',
                              unit: 'cyc/hr',
                              controller: _cyclesPerHourController,
                              approvedBound:
                                  _config?.boundFor('cycles_per_hour'),
                              validator: (v) {
                                final parsed = double.tryParse((v ?? '').trim());
                                if (parsed == null || parsed <= 0) {
                                  return 'Enter a valid positive cycle rate.';
                                }
                                return null;
                              },
                            ),
                            const SizedBox(height: 14),
                            CalculatorUnitField(
                              label: 'Ambient Temperature',
                              hint: 'e.g. 32 (optional)',
                              unit: '°C',
                              controller: _ambientTempController,
                              approvedBound:
                                  _config?.boundFor('ambient_temp_c'),
                              validator: (v) {
                                final raw = (v ?? '').trim();
                                if (raw.isEmpty) return null;
                                if (double.tryParse(raw) == null) {
                                  return 'Enter a valid numeric temperature.';
                                }
                                return null;
                              },
                            ),
                            if (tyreSizes.isNotEmpty) ...[
                              const SizedBox(height: 14),
                              SelectorDropdownField(
                                label: 'Target Tyre Size',
                                hint: 'Select tyre size (optional)',
                                value: _selectedTyreSize,
                                items: tyreSizes,
                                onChanged: (v) =>
                                    setState(() => _selectedTyreSize = v),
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
                              : const Icon(Icons.calculate_outlined, size: 18),
                          label: Text(
                            _calculating ? 'CALCULATING...' : 'CALCULATE TKPH',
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
