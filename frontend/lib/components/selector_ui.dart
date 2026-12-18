import 'package:flutter/material.dart';

import '../models/product.dart';
import '../services/product_discovery_service.dart';
import '../theme/colors.dart';
import '../theme/typography.dart';
import '../screens/contact_support_screen.dart';
import 'product_card.dart';

class SelectorHeader extends StatelessWidget {
  final String title;
  final String subtitle;
  final VoidCallback? onReset;

  const SelectorHeader({
    super.key,
    required this.title,
    required this.subtitle,
    this.onReset,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Container(
          width: double.infinity,
          color: AppColors.blue,
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
          child: Row(
            children: [
              GestureDetector(
                onTap: () => Navigator.pop(context),
                child: Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.14),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.chevron_left,
                    color: Colors.white,
                    size: 26,
                  ),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.heading(22).copyWith(
                        color: Colors.white,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.5,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.body(
                        12,
                        color: Colors.white.withValues(alpha: 0.7),
                      ),
                    ),
                  ],
                ),
              ),
              if (onReset != null)
                TextButton(
                  onPressed: onReset,
                  child: Text(
                    'Reset',
                    style: AppTypography.body(
                      12,
                      color: AppColors.orange,
                      weight: FontWeight.w700,
                    ),
                  ),
                ),
            ],
          ),
        ),
        Container(height: 3, width: double.infinity, color: AppColors.orange),
      ],
    );
  }
}

class SelectorStepIndicator extends StatelessWidget {
  final List<String> steps;
  final int currentStep;

  const SelectorStepIndicator({
    super.key,
    required this.steps,
    required this.currentStep,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      color: Colors.white,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: Row(
        children: List.generate(steps.length, (index) {
          final active = index == currentStep;
          final completed = index < currentStep;
          return Expanded(
            child: Row(
              children: [
                Container(
                  width: 24,
                  height: 24,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: active
                        ? AppColors.orange
                        : completed
                            ? AppColors.blue
                            : AppColors.bg,
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: active
                          ? AppColors.orange
                          : completed
                              ? AppColors.blue
                              : AppColors.border,
                    ),
                  ),
                  child: completed
                      ? const Icon(Icons.check, size: 14, color: Colors.white)
                      : Text(
                          '${index + 1}',
                          style: AppTypography.body(
                            11,
                            color: active ? Colors.white : AppColors.body,
                            weight: FontWeight.w700,
                          ),
                        ),
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    steps[index],
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTypography.body(
                      11,
                      color: active || completed
                          ? AppColors.blue
                          : AppColors.muted,
                      weight: active ? FontWeight.w700 : FontWeight.w500,
                    ),
                  ),
                ),
                if (index < steps.length - 1)
                  const SizedBox(width: 6),
              ],
            ),
          );
        }),
      ),
    );
  }
}

class SelectorDropdownField extends StatelessWidget {
  final String label;
  final String hint;
  final String? value;
  final List<String> items;
  final ValueChanged<String?> onChanged;
  final String? Function(String?)? validator;

  const SelectorDropdownField({
    super.key,
    required this.label,
    required this.hint,
    required this.value,
    required this.items,
    required this.onChanged,
    this.validator,
  });

  @override
  Widget build(BuildContext context) {
    final effectiveValue =
        (value != null && items.contains(value)) ? value : null;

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
        DropdownButtonFormField<String>(
          initialValue: effectiveValue,
          isExpanded: true,
          validator: validator,
          decoration: InputDecoration(
            filled: true,
            fillColor: Colors.white,
            hintText: hint,
            hintStyle: AppTypography.body(13, color: AppColors.muted),
            contentPadding:
                const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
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
          items: [
            DropdownMenuItem<String>(
              value: null,
              child: Text(
                hint,
                style: AppTypography.body(13, color: AppColors.muted),
              ),
            ),
            ...items.map(
              (item) => DropdownMenuItem<String>(
                value: item,
                child: Text(
                  item,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.body(13, color: AppColors.text),
                ),
              ),
            ),
          ],
          onChanged: onChanged,
        ),
      ],
    );
  }
}

class SelectorTextField extends StatelessWidget {
  final String label;
  final String hint;
  final TextEditingController controller;
  final TextInputType keyboardType;
  final String? Function(String?)? validator;

  const SelectorTextField({
    super.key,
    required this.label,
    required this.hint,
    required this.controller,
    this.keyboardType = TextInputType.text,
    this.validator,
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
        TextFormField(
          controller: controller,
          keyboardType: keyboardType,
          validator: validator,
          style: AppTypography.body(13, color: AppColors.text),
          decoration: InputDecoration(
            filled: true,
            fillColor: Colors.white,
            hintText: hint,
            hintStyle: AppTypography.body(13, color: AppColors.muted),
            contentPadding:
                const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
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

class SelectorResultsView extends StatelessWidget {
  final bool isLoading;
  final String? errorMessage;
  final SelectorResult<Product>? result;
  final String emptyTitle;
  final String emptyMessage;
  final VoidCallback onRetry;
  final VoidCallback onModifySelections;

  const SelectorResultsView({
    super.key,
    required this.isLoading,
    required this.errorMessage,
    required this.result,
    required this.emptyTitle,
    required this.emptyMessage,
    required this.onRetry,
    required this.onModifySelections,
  });

  @override
  Widget build(BuildContext context) {
    if (isLoading) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 48),
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              CircularProgressIndicator(color: AppColors.blue),
              SizedBox(height: 14),
              Text(
                'Finding matching products...',
                style: TextStyle(color: AppColors.body),
              ),
            ],
          ),
        ),
      );
    }

    if (errorMessage != null) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.all(22),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: AppColors.border),
        ),
        child: Column(
          children: [
            const Icon(
              Icons.cloud_off_outlined,
              size: 36,
              color: Color(0xFFDC2626),
            ),
            const SizedBox(height: 12),
            Text(
              'Unable to Fetch Recommendations',
              style: AppTypography.heading(18, color: AppColors.text),
            ),
            const SizedBox(height: 6),
            Text(
              errorMessage!,
              textAlign: TextAlign.center,
              style: AppTypography.body(13, color: AppColors.body),
            ),
            const SizedBox(height: 16),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                OutlinedButton(
                  onPressed: onModifySelections,
                  child: const Text('Back'),
                ),
                const SizedBox(width: 12),
                ElevatedButton.icon(
                  onPressed: onRetry,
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
          ],
        ),
      );
    }

    final items = result?.items ?? const [];
    final notice = result?.integrationNotice;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (notice != null && notice.isNotEmpty) ...[
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: AppColors.lightBlue,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: const Color(0xFFC8CEDF)),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(Icons.info_outline, size: 18, color: AppColors.blue),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    notice,
                    style: AppTypography.body(12, color: AppColors.blue)
                        .copyWith(height: 1.4),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
        ],
        if (items.isEmpty)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: AppColors.border),
            ),
            child: Column(
              children: [
                Container(
                  width: 56,
                  height: 56,
                  decoration: const BoxDecoration(
                    color: AppColors.lightBlue,
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.search_off,
                    size: 28,
                    color: AppColors.blue,
                  ),
                ),
                const SizedBox(height: 14),
                Text(
                  emptyTitle,
                  textAlign: TextAlign.center,
                  style: AppTypography.heading(18, color: AppColors.text),
                ),
                const SizedBox(height: 6),
                Text(
                  emptyMessage,
                  textAlign: TextAlign.center,
                  style: AppTypography.body(13, color: AppColors.body),
                ),
                const SizedBox(height: 18),
                Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  alignment: WrapAlignment.center,
                  children: [
                    OutlinedButton(
                      onPressed: onModifySelections,
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AppColors.blue,
                        side: const BorderSide(color: AppColors.blue),
                      ),
                      child: const Text('Modify Selections'),
                    ),
                    ElevatedButton(
                      onPressed: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => const ContactSupportScreen(),
                          ),
                        );
                      },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.blue,
                        foregroundColor: Colors.white,
                        elevation: 0,
                      ),
                      child: const Text('Contact Support'),
                    ),
                  ],
                ),
              ],
            ),
          )
        else ...[
          Text(
            '${items.length} matching product${items.length == 1 ? '' : 's'}',
            style: AppTypography.body(
              13,
              color: AppColors.body,
              weight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 12),
          ...items.map(
            (product) => Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: ProductCard(product: product, compact: true),
            ),
          ),
        ],
      ],
    );
  }
}
