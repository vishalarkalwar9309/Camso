import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/utils/ui_feedback.dart';
import '../models/technical_calculator.dart';
import '../repositories/technical_calculator_repository.dart';
import '../state/app_state.dart';
import '../theme/colors.dart';
import '../theme/typography.dart';
import 'product_card.dart';

/// Numeric/text field with a clear inline unit badge matching CAMSO styling.
class CalculatorUnitField extends StatelessWidget {
  final String label;
  final String hint;
  final String unit;
  final TextEditingController controller;
  final TextInputType keyboardType;
  final String? Function(String?)? validator;
  final CalculatorNumericBound? approvedBound;

  const CalculatorUnitField({
    super.key,
    required this.label,
    required this.hint,
    required this.unit,
    required this.controller,
    this.keyboardType = const TextInputType.numberWithOptions(decimal: true),
    this.validator,
    this.approvedBound,
  });

  @override
  Widget build(BuildContext context) {
    final boundText = approvedBound != null &&
            (approvedBound!.min != null || approvedBound!.max != null)
        ? ' (${approvedBound!.min ?? '—'}–${approvedBound!.max ?? '—'} $unit)'
        : '';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          '$label$boundText',
          style: AppTypography.body(
            12,
            color: AppColors.text,
            weight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 6),
        TextFormField(
          controller: controller,
          keyboardType: keyboardType,
          validator: (raw) {
            if (validator != null) {
              final custom = validator!(raw);
              if (custom != null) return custom;
            }
            if (approvedBound != null && raw != null && raw.trim().isNotEmpty) {
              final numVal = double.tryParse(raw.trim());
              if (numVal != null) {
                if (approvedBound!.min != null &&
                    numVal < approvedBound!.min!) {
                  return 'Value must be at least ${approvedBound!.min} $unit.';
                }
                if (approvedBound!.max != null &&
                    numVal > approvedBound!.max!) {
                  return 'Value must not exceed ${approvedBound!.max} $unit.';
                }
              }
            }
            return null;
          },
          style: AppTypography.body(13, color: AppColors.text),
          decoration: InputDecoration(
            filled: true,
            fillColor: Colors.white,
            hintText: hint,
            hintStyle: AppTypography.body(13, color: AppColors.muted),
            contentPadding:
                const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            suffixIcon: Container(
              margin: const EdgeInsets.all(6),
              padding: const EdgeInsets.symmetric(horizontal: 10),
              decoration: BoxDecoration(
                color: AppColors.lightBlue,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    unit,
                    style: AppTypography.body(
                      11.5,
                      color: AppColors.blue,
                      weight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ),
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
        ),
      ],
    );
  }
}

/// Toggle pill row for unit selection (e.g., bar vs psi).
class CalculatorUnitToggle<T> extends StatelessWidget {
  final String label;
  final List<(T value, String title)> options;
  final T selected;
  final ValueChanged<T> onChanged;

  const CalculatorUnitToggle({
    super.key,
    required this.label,
    required this.options,
    required this.selected,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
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
        const SizedBox(height: 6),
        Row(
          children: options.map((opt) {
            final isSelected = opt.$1 == selected;
            return Expanded(
              child: Padding(
                padding: EdgeInsets.only(
                  right: opt == options.last ? 0 : 8,
                ),
                child: GestureDetector(
                  onTap: () => onChanged(opt.$1),
                  child: Container(
                    padding: const EdgeInsets.symmetric(vertical: 11),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: isSelected ? AppColors.blue : Colors.white,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: isSelected ? AppColors.blue : AppColors.border,
                      ),
                    ),
                    child: Text(
                      opt.$2,
                      style: AppTypography.body(
                        13,
                        color: isSelected ? Colors.white : AppColors.text,
                        weight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
              ),
            );
          }).toList(),
        ),
      ],
    );
  }
}

class CalculatorNoticeBanner extends StatelessWidget {
  final IconData icon;
  final String message;
  final bool isError;
  final VoidCallback? onRetry;

  const CalculatorNoticeBanner({
    super.key,
    required this.icon,
    required this.message,
    this.isError = false,
    this.onRetry,
  });

  @override
  Widget build(BuildContext context) {
    final bg = isError ? const Color(0xFFFEF2F2) : AppColors.lightBlue;
    final border = isError ? const Color(0xFFFCA5A5) : const Color(0xFFC8CEDF);
    final fg = isError ? const Color(0xFF991B1B) : AppColors.blue;

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: border),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 18, color: fg),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              message,
              style: AppTypography.body(12, color: fg),
            ),
          ),
          if (onRetry != null)
            TextButton(
              onPressed: onRetry,
              style: TextButton.styleFrom(
                padding: const EdgeInsets.symmetric(horizontal: 8),
                minimumSize: Size.zero,
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
              child: const Text('Retry', style: TextStyle(fontSize: 12)),
            ),
        ],
      ),
    );
  }
}

/// Shared Results Screen for Tools 4–7.
///
/// Preserves input screen state by sitting cleanly above it in navigation:
/// tapping "Modify Inputs" or back returns directly to the preserved inputs.
class CalculatorResultScreen extends StatefulWidget {
  final TechnicalCalculationResult result;
  final Map<String, dynamic> inputs;
  final String inputSummary;
  final TechnicalCalculatorRepository repository;

  const CalculatorResultScreen({
    super.key,
    required this.result,
    required this.inputs,
    required this.inputSummary,
    required this.repository,
  });

  @override
  State<CalculatorResultScreen> createState() => _CalculatorResultScreenState();
}

class _CalculatorResultScreenState extends State<CalculatorResultScreen> {
  bool _saving = false;
  bool _saved = false;

  String _resultSummaryText() {
    final r = widget.result;
    if (r.primaryValue != null && r.primaryValue!.isNotEmpty) {
      return '${r.primaryLabel ?? r.toolType.title}: ${r.primaryValue}'
          '${r.primaryUnit != null ? ' ${r.primaryUnit}' : ''}';
    }
    return r.summaryText ?? r.toolType.title;
  }

  Future<void> _saveToHistory() async {
    if (_saving || _saved) return;
    final appState = context.read<AppState>();
    if (!appState.loggedIn) {
      final shouldSignIn = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Sign in required'),
          content: const Text(
            'Sign in to save calculation results to your history. You can still use all technical tools as a guest.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Sign in'),
            ),
          ],
        ),
      );
      if (shouldSignIn == true && mounted) {
        Navigator.pushNamed(context, '/login');
      }
      return;
    }

    setState(() => _saving = true);
    try {
      await widget.repository.saveCalculation(
        toolType: widget.result.toolType,
        inputs: widget.inputs,
        result: widget.result,
        inputSummary: widget.inputSummary,
        resultSummary: _resultSummaryText(),
      );
      if (!mounted) return;
      setState(() {
        _saving = false;
        _saved = true;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Calculation saved to history.'),
          backgroundColor: Color(0xFF10B981),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => _saving = false);
      CamsoFeedback.showError(context, CamsoFeedback.sanitizeError(e));
    }
  }

  @override
  Widget build(BuildContext context) {
    final r = widget.result;

    return Scaffold(
      backgroundColor: AppColors.bg,
      appBar: AppBar(
        backgroundColor: AppColors.blue,
        foregroundColor: Colors.white,
        title: Text(
          '${r.toolType.title.toUpperCase()} RESULT',
          style: AppTypography.heading(19, color: Colors.white),
        ),
      ),
      body: Column(
        children: [
          Container(height: 2, color: AppColors.orange),
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (r.isNoResult)
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(20),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: AppColors.border),
                      ),
                      child: Column(
                        children: [
                          const Icon(Icons.search_off,
                              size: 40, color: AppColors.muted),
                          const SizedBox(height: 10),
                          Text(
                            'No matching results returned',
                            style: AppTypography.heading(
                              18,
                              color: AppColors.blue,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            r.summaryText ??
                                'Adjust your operating parameters and recalculate.',
                            textAlign: TextAlign.center,
                            style: AppTypography.body(
                              12.5,
                              color: AppColors.textSubtle,
                            ),
                          ),
                        ],
                      ),
                    )
                  else ...[
                    // Primary Result Card
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(20),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: AppColors.border),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          if (r.primaryLabel != null)
                            Text(
                              r.primaryLabel!.toUpperCase(),
                              style: AppTypography.body(
                                11,
                                color: AppColors.blue,
                                weight: FontWeight.w700,
                              ),
                            ),
                          if (r.primaryValue != null) ...[
                            const SizedBox(height: 6),
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.baseline,
                              textBaseline: TextBaseline.alphabetic,
                              children: [
                                Text(
                                  r.primaryValue!,
                                  style: AppTypography.heading(
                                    34,
                                    color: AppColors.blue,
                                    weight: FontWeight.w800,
                                  ),
                                ),
                                if (r.primaryUnit != null &&
                                    r.primaryUnit!.isNotEmpty) ...[
                                  const SizedBox(width: 8),
                                  Text(
                                    r.primaryUnit!,
                                    style: AppTypography.heading(
                                      18,
                                      color: AppColors.orange,
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ],
                          if (r.summaryText != null &&
                              r.summaryText!.trim().isNotEmpty) ...[
                            const SizedBox(height: 8),
                            Text(
                              r.summaryText!,
                              style: AppTypography.body(
                                12.5,
                                color: AppColors.textSubtle,
                              ),
                            ),
                          ],
                          if (widget.inputSummary.isNotEmpty) ...[
                            const SizedBox(height: 12),
                            Container(
                              width: double.infinity,
                              padding: const EdgeInsets.all(10),
                              decoration: BoxDecoration(
                                color: AppColors.bg,
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Text(
                                'Inputs: ${widget.inputSummary}',
                                style: AppTypography.body(
                                  11.5,
                                  color: AppColors.textSubtle,
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),

                    // Secondary Metrics
                    if (r.metrics.isNotEmpty) ...[
                      const SizedBox(height: 14),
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
                            Text(
                              'TECHNICAL PARAMETERS',
                              style: AppTypography.heading(
                                15,
                                color: AppColors.navy,
                              ),
                            ),
                            const SizedBox(height: 10),
                            ...r.metrics.map(
                              (m) => Padding(
                                padding: const EdgeInsets.only(bottom: 8),
                                child: Row(
                                  children: [
                                    Expanded(
                                      child: Text(
                                        m.label,
                                        style: AppTypography.body(
                                          12.5,
                                          color: AppColors.textSubtle,
                                        ),
                                      ),
                                    ),
                                    Text(
                                      m.unit != null && m.unit!.isNotEmpty
                                          ? '${m.value} ${m.unit}'
                                          : m.value,
                                      style: AppTypography.body(
                                        13,
                                        color: AppColors.text,
                                        weight: FontWeight.w700,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],

                    // Safety Information
                    if (r.safetyInformation.isNotEmpty) ...[
                      const SizedBox(height: 14),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: const Color(0xFFFFFBEB),
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: const Color(0xFFFCD34D)),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                const Icon(Icons.health_and_safety_outlined,
                                    size: 18, color: Color(0xFF92400E)),
                                const SizedBox(width: 6),
                                Text(
                                  'SAFETY INFORMATION',
                                  style: AppTypography.heading(
                                    14,
                                    color: const Color(0xFF92400E),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 6),
                            ...r.safetyInformation.map(
                              (s) => Padding(
                                padding: const EdgeInsets.only(bottom: 4),
                                child: Text(
                                  '• $s',
                                  style: AppTypography.body(
                                    12,
                                    color: const Color(0xFF92400E),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],

                    // Explanatory Notes
                    if (r.explanatoryNotes.isNotEmpty) ...[
                      const SizedBox(height: 14),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: AppColors.lightBlue,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: const Color(0xFFC8CEDF)),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'TECHNICAL NOTES',
                              style: AppTypography.heading(
                                14,
                                color: AppColors.blue,
                              ),
                            ),
                            const SizedBox(height: 6),
                            ...r.explanatoryNotes.map(
                              (n) => Padding(
                                padding: const EdgeInsets.only(bottom: 4),
                                child: Text(
                                  '• $n',
                                  style: AppTypography.body(
                                    12,
                                    color: AppColors.blue,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],

                    // Text Recommendations
                    if (r.recommendationTexts.isNotEmpty) ...[
                      const SizedBox(height: 14),
                      Text(
                        'RECOMMENDATIONS',
                        style: AppTypography.heading(15, color: AppColors.navy),
                      ),
                      const SizedBox(height: 8),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: AppColors.border),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: r.recommendationTexts
                              .map(
                                (rec) => Padding(
                                  padding: const EdgeInsets.only(bottom: 6),
                                  child: Text(
                                    '• $rec',
                                    style: AppTypography.body(
                                      12.5,
                                      color: AppColors.text,
                                    ),
                                  ),
                                ),
                              )
                              .toList(),
                        ),
                      ),
                    ],

                    // Product Recommendations
                    if (r.recommendedProducts.isNotEmpty) ...[
                      const SizedBox(height: 16),
                      Text(
                        'RECOMMENDED PRODUCTS (${r.recommendedProducts.length})',
                        style: AppTypography.heading(15, color: AppColors.navy),
                      ),
                      const SizedBox(height: 8),
                      ...r.recommendedProducts.map(
                        (p) => Padding(
                          padding: const EdgeInsets.only(bottom: 10),
                          child: ProductCard(product: p, expandWidth: true),
                        ),
                      ),
                    ],
                  ],

                  const SizedBox(height: 18),

                  if (!r.isNoResult) ...[
                    SizedBox(
                      width: double.infinity,
                      height: 46,
                      child: ElevatedButton.icon(
                        onPressed:
                            (_saving || _saved) ? null : _saveToHistory,
                        icon: Icon(
                          _saved
                              ? Icons.bookmark_added
                              : Icons.bookmark_add_outlined,
                          size: 18,
                        ),
                        label: Text(
                          _saving
                              ? 'SAVING...'
                              : (_saved ? 'SAVED TO HISTORY' : 'SAVE TO HISTORY'),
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
                    const SizedBox(height: 10),
                  ],

                  SizedBox(
                    width: double.infinity,
                    height: 46,
                    child: OutlinedButton.icon(
                      onPressed: () => Navigator.pop(context),
                      icon: const Icon(Icons.edit_outlined, size: 18),
                      label: const Text('MODIFY INPUTS'),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AppColors.blue,
                        side: const BorderSide(color: AppColors.border),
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
        ],
      ),
    );
  }
}
