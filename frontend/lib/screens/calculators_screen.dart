import 'package:flutter/material.dart';

import '../repositories/technical_calculator_repository.dart';
import '../theme/colors.dart';
import '../theme/typography.dart';
import 'ag_pressure_calculator_screen.dart';
import 'calculation_history_screen.dart';
import 'locs_calculator_screen.dart';
import 'mhe_intensity_calculator_screen.dart';
import 'product_selector_screen.dart';
import 'reverse_track_selector_screen.dart';
import 'rubber_pad_selector_screen.dart';
import 'tkph_calculator_screen.dart';

class CalculatorsScreen extends StatelessWidget {
  final TechnicalCalculatorRepository? calculatorRepository;

  const CalculatorsScreen({super.key, this.calculatorRepository});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.bg,
      body: SafeArea(
        bottom: false,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: double.infinity,
              color: AppColors.blue,
              padding: const EdgeInsets.fromLTRB(20, 18, 16, 18),
              child: Row(
                children: [
                  if (Navigator.of(context).canPop()) ...[
                    IconButton(
                      tooltip: 'Back',
                      onPressed: () => Navigator.of(context).pop(),
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints(),
                      icon: const Icon(Icons.arrow_back, color: Colors.white),
                    ),
                    const SizedBox(width: 10),
                  ],
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'TECHNICAL TOOLS',
                          style: AppTypography.heading(
                            24,
                            color: Colors.white,
                            weight: FontWeight.w800,
                          ).copyWith(letterSpacing: 1.1),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'Selectors & CEAT-approved engineering calculators',
                          style: AppTypography.body(
                            11.5,
                            color: Colors.white.withValues(alpha: 0.78),
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: 'Calculation History',
                    onPressed: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => CalculationHistoryScreen(
                            repository: calculatorRepository,
                          ),
                        ),
                      );
                    },
                    icon: const Icon(Icons.history, color: Colors.white),
                  ),
                ],
              ),
            ),
            Container(height: 2, color: AppColors.orange),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(16, 18, 16, 24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'EQUIPMENT & FITMENT SELECTORS',
                      style: AppTypography.heading(15, color: AppColors.navy),
                    ),
                    const SizedBox(height: 8),
                    _CalculatorTile(
                      title: 'Product Selector',
                      subtitle:
                          'Step-by-step tire & track recommendation by equipment.',
                      icon: Icons.manage_search_outlined,
                      onTap: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => const ProductSelectorScreen(),
                          ),
                        );
                      },
                    ),
                    _CalculatorTile(
                      title: 'Reverse Track Selector',
                      subtitle:
                          'Find replacement rubber tracks by equipment or size.',
                      icon: Icons.swap_horiz,
                      onTap: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => const ReverseTrackSelectorScreen(),
                          ),
                        );
                      },
                    ),
                    _CalculatorTile(
                      title: 'Rubber Pad Selector',
                      subtitle:
                          'Identify compatible rubber pads by machine & shoe.',
                      icon: Icons.layers_outlined,
                      onTap: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => const RubberPadSelectorScreen(),
                          ),
                        );
                      },
                    ),
                    const SizedBox(height: 18),
                    Text(
                      'ENGINEERING CALCULATORS',
                      style: AppTypography.heading(15, color: AppColors.navy),
                    ),
                    const SizedBox(height: 8),
                    _CalculatorTile(
                      title: 'Pressure Advisor',
                      subtitle:
                          'Inflation pressure guidance in bar or psi by load.',
                      icon: Icons.speed_outlined,
                      onTap: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => AgPressureCalculatorScreen(
                              repository: calculatorRepository,
                            ),
                          ),
                        );
                      },
                    ),
                    _CalculatorTile(
                      title: 'TKPH Selector',
                      subtitle:
                          'Calculate tonne-kilometres per hour & tyre match.',
                      icon: Icons.calculate_outlined,
                      onTap: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => TkphCalculatorScreen(
                              repository: calculatorRepository,
                            ),
                          ),
                        );
                      },
                    ),
                    _CalculatorTile(
                      title: 'LOCS Calculator',
                      subtitle:
                          'Operational evaluation using CEAT-approved LOCS inputs.',
                      icon: Icons.analytics_outlined,
                      onTap: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => LocsCalculatorScreen(
                              repository: calculatorRepository,
                            ),
                          ),
                        );
                      },
                    ),
                    _CalculatorTile(
                      title: 'MHE Intensity Calculator',
                      subtitle:
                          'Material handling equipment duty & intensity analysis.',
                      icon: Icons.precision_manufacturing_outlined,
                      onTap: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => MheIntensityCalculatorScreen(
                              repository: calculatorRepository,
                            ),
                          ),
                        );
                      },
                    ),
                    const SizedBox(height: 14),
                    _CalculatorTile(
                      title: 'Saved Calculation History',
                      subtitle:
                          'Review and reopen saved calculations and results.',
                      icon: Icons.history,
                      accentColor: AppColors.orange,
                      onTap: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => CalculationHistoryScreen(
                              repository: calculatorRepository,
                            ),
                          ),
                        );
                      },
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CalculatorTile extends StatelessWidget {
  final String title;
  final String subtitle;
  final IconData icon;
  final Color accentColor;
  final VoidCallback onTap;

  const _CalculatorTile({
    required this.title,
    required this.subtitle,
    required this.icon,
    this.accentColor = AppColors.blue,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.border),
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Row(
              children: [
                Container(
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(
                    color: accentColor.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Icon(icon, size: 22, color: accentColor),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: AppTypography.body(
                          14.5,
                          color: AppColors.text,
                          weight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        subtitle,
                        style: AppTypography.body(
                          12,
                          color: AppColors.textSubtle,
                        ),
                      ),
                    ],
                  ),
                ),
                const Icon(Icons.chevron_right, color: AppColors.muted),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
