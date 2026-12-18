import 'package:flutter/material.dart';

import '../components/selector_ui.dart';
import '../core/utils/ui_feedback.dart';
import '../models/technical_calculator.dart';
import '../repositories/technical_calculator_repository.dart';
import '../theme/colors.dart';
import '../theme/typography.dart';
import 'ag_pressure_calculator_screen.dart';
import 'locs_calculator_screen.dart';
import 'mhe_intensity_calculator_screen.dart';
import 'tkph_calculator_screen.dart';

class CalculationHistoryScreen extends StatefulWidget {
  final TechnicalCalculatorRepository? repository;

  const CalculationHistoryScreen({super.key, this.repository});

  @override
  State<CalculationHistoryScreen> createState() =>
      _CalculationHistoryScreenState();
}

class _CalculationHistoryScreenState extends State<CalculationHistoryScreen> {
  late final TechnicalCalculatorRepository _repo =
      widget.repository ?? TechnicalCalculatorRepository();

  bool _loading = true;
  bool _integrationPending = false;
  String? _errorMessage;
  List<SavedCalculationEntry> _entries = [];

  @override
  void initState() {
    super.initState();
    _loadHistory();
  }

  Future<void> _loadHistory() async {
    setState(() {
      _loading = true;
      _integrationPending = false;
      _errorMessage = null;
    });

    try {
      final res = await _repo.getHistory();
      if (!mounted) return;
      setState(() {
        _entries = res.entries;
        _integrationPending = res.isIntegrationPending;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _errorMessage = CamsoFeedback.sanitizeError(e);
        _loading = false;
      });
    }
  }

  void _reopenEntry(SavedCalculationEntry entry) {
    final Widget destination;
    switch (entry.toolType) {
      case TechnicalToolType.pressureAdvisor:
        destination = AgPressureCalculatorScreen(
          repository: _repo,
          initialEntry: entry,
        );
        break;
      case TechnicalToolType.tkphSelector:
        destination = TkphCalculatorScreen(
          repository: _repo,
          initialEntry: entry,
        );
        break;
      case TechnicalToolType.locsCalculator:
        destination = LocsCalculatorScreen(
          repository: _repo,
          initialEntry: entry,
        );
        break;
      case TechnicalToolType.mheIntensityCalculator:
        destination = MheIntensityCalculatorScreen(
          repository: _repo,
          initialEntry: entry,
        );
        break;
    }

    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => destination),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.bg,
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            const SelectorHeader(
              title: 'CALCULATION HISTORY',
              subtitle: 'Reopen saved technical calculations & results',
            ),
            Expanded(
              child: _loading
                  ? const Center(
                      child: CircularProgressIndicator(color: AppColors.blue),
                    )
                  : _errorMessage != null
                      ? Center(
                          child: Padding(
                            padding: const EdgeInsets.all(24),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(Icons.error_outline,
                                    size: 44, color: AppColors.textSubtle),
                                const SizedBox(height: 10),
                                Text(
                                  _errorMessage!,
                                  textAlign: TextAlign.center,
                                  style: AppTypography.body(
                                    13,
                                    color: AppColors.textSubtle,
                                  ),
                                ),
                                const SizedBox(height: 14),
                                ElevatedButton.icon(
                                  onPressed: _loadHistory,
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
                        )
                      : _entries.isEmpty
                          ? Center(
                              child: SingleChildScrollView(
                                padding: const EdgeInsets.all(28),
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Container(
                                      width: 60,
                                      height: 60,
                                      decoration: const BoxDecoration(
                                        color: AppColors.lightBlue,
                                        shape: BoxShape.circle,
                                      ),
                                      child: const Icon(
                                        Icons.history,
                                        size: 30,
                                        color: AppColors.blue,
                                      ),
                                    ),
                                    const SizedBox(height: 14),
                                    Text(
                                      _integrationPending
                                          ? 'Calculation history awaiting backend integration'
                                          : 'No saved calculations yet',
                                      textAlign: TextAlign.center,
                                      style: AppTypography.body(
                                        14,
                                        color: AppColors.text,
                                        weight: FontWeight.w700,
                                      ),
                                    ),
                                    const SizedBox(height: 6),
                                    Text(
                                      _integrationPending
                                          ? 'The calculation history endpoint (/api/v1/calculators/history) is not yet available.'
                                          : 'Run any technical calculator and tap Save to History to access it later.',
                                      textAlign: TextAlign.center,
                                      style: AppTypography.body(
                                        12,
                                        color: AppColors.muted,
                                      ),
                                    ),
                                    const SizedBox(height: 16),
                                    OutlinedButton.icon(
                                      onPressed: _loadHistory,
                                      icon: const Icon(Icons.refresh, size: 16),
                                      label: const Text('Refresh'),
                                      style: OutlinedButton.styleFrom(
                                        foregroundColor: AppColors.blue,
                                        side: const BorderSide(
                                          color: AppColors.border,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            )
                          : ListView.builder(
                              padding: const EdgeInsets.all(16),
                              itemCount: _entries.length,
                              itemBuilder: (context, index) {
                                final entry = _entries[index];
                                return Container(
                                  margin: const EdgeInsets.only(bottom: 12),
                                  decoration: BoxDecoration(
                                    color: Colors.white,
                                    borderRadius: BorderRadius.circular(16),
                                    border: Border.all(color: AppColors.border),
                                  ),
                                  child: Material(
                                    color: Colors.transparent,
                                    borderRadius: BorderRadius.circular(16),
                                    child: InkWell(
                                      borderRadius: BorderRadius.circular(16),
                                      onTap: () => _reopenEntry(entry),
                                      child: Padding(
                                        padding: const EdgeInsets.all(16),
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Row(
                                              children: [
                                                Expanded(
                                                  child: Text(
                                                    entry.toolName,
                                                    style: AppTypography.heading(
                                                      17,
                                                      color: AppColors.blue,
                                                    ),
                                                  ),
                                                ),
                                                if (entry.createdAt.isNotEmpty)
                                                  Text(
                                                    entry.createdAt
                                                        .split('T')
                                                        .first,
                                                    style: AppTypography.body(
                                                      11,
                                                      color: AppColors.muted,
                                                    ),
                                                  ),
                                              ],
                                            ),
                                            if (entry
                                                .resultSummary.isNotEmpty) ...[
                                              const SizedBox(height: 6),
                                              Text(
                                                entry.resultSummary,
                                                style: AppTypography.body(
                                                  13,
                                                  color: AppColors.text,
                                                  weight: FontWeight.w700,
                                                ),
                                              ),
                                            ],
                                            if (entry
                                                .inputSummary.isNotEmpty) ...[
                                              const SizedBox(height: 4),
                                              Text(
                                                entry.inputSummary,
                                                style: AppTypography.body(
                                                  11.5,
                                                  color: AppColors.textSubtle,
                                                ),
                                              ),
                                            ],
                                          ],
                                        ),
                                      ),
                                    ),
                                  ),
                                );
                              },
                            ),
            ),
          ],
        ),
      ),
    );
  }
}
