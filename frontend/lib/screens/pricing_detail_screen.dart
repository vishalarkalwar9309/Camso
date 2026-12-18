import 'package:flutter/material.dart';

import '../models/dealer_stock_pricing.dart';
import '../theme/colors.dart';
import '../theme/typography.dart';

class PricingDetailScreen extends StatelessWidget {
  final PricingUpdateItem item;

  const PricingDetailScreen({super.key, required this.item});

  String _formatDate(String? raw) {
    if (raw == null || raw.trim().isEmpty) return 'Not specified';
    return raw.trim().split('T').first;
  }

  @override
  Widget build(BuildContext context) {
    final unconfirmed = !item.isConfirmed || !item.hasCompletePrice;

    return Scaffold(
      backgroundColor: AppColors.bg,
      appBar: AppBar(
        backgroundColor: AppColors.blue,
        foregroundColor: Colors.white,
        title: Text(
          'PRICING DETAILS',
          style: AppTypography.heading(20, color: Colors.white),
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
                  Container(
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
                        Wrap(
                          spacing: 6,
                          runSpacing: 6,
                          children: [
                            if (item.region.isNotEmpty)
                              _pill(
                                item.region,
                                bg: AppColors.lightBlue,
                                fg: AppColors.blue,
                              ),
                            if (item.currency.isNotEmpty)
                              _pill(
                                item.currency,
                                bg: const Color(0xFFF3F4F6),
                                fg: AppColors.text,
                              ),
                            if (item.statusLabel != null &&
                                item.statusLabel!.isNotEmpty)
                              _pill(
                                item.statusLabel!,
                                bg: unconfirmed
                                    ? const Color(0xFFFFFBEB)
                                    : const Color(0xFFECFDF5),
                                fg: unconfirmed
                                    ? const Color(0xFFB45309)
                                    : const Color(0xFF059669),
                              ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        Text(
                          item.productName,
                          style: AppTypography.heading(
                            22,
                            color: AppColors.blue,
                          ),
                        ),
                        if (item.productCode != null &&
                            item.productCode!.trim().isNotEmpty) ...[
                          const SizedBox(height: 4),
                          Text(
                            'Identifier: ${item.productCode!}',
                            style: AppTypography.body(
                              12,
                              color: AppColors.textSubtle,
                              weight: FontWeight.w600,
                            ),
                          ),
                        ],
                        const SizedBox(height: 16),
                        if (unconfirmed)
                          Container(
                            width: double.infinity,
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: const Color(0xFFFFFBEB),
                              borderRadius: BorderRadius.circular(12),
                              border:
                                  Border.all(color: const Color(0xFFFCD34D)),
                            ),
                            child: Row(
                              children: [
                                const Icon(Icons.info_outline,
                                    size: 18, color: Color(0xFF92400E)),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    item.hasCompletePrice
                                        ? 'Provisional pricing — pending final confirmation.'
                                        : 'Incomplete pricing data — do not treat as confirmed pricing.',
                                    style: AppTypography.body(
                                      12,
                                      color: const Color(0xFF92400E),
                                      weight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        if (item.hasCompletePrice) ...[
                          const SizedBox(height: 12),
                          Text(
                            'CURRENT LIST PRICE',
                            style: AppTypography.body(
                              10.5,
                              color: AppColors.muted,
                              weight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            item.displayPrice,
                            style: AppTypography.heading(
                              30,
                              color: AppColors.blue,
                              weight: FontWeight.w800,
                            ),
                          ),
                        ],
                        if (item.displayPreviousPrice != null) ...[
                          const SizedBox(height: 4),
                          Text(
                            'Previous Price: ${item.displayPreviousPrice!}',
                            style: AppTypography.body(
                              12,
                              color: AppColors.muted,
                            ),
                          ),
                        ],
                        const SizedBox(height: 16),
                        const Divider(color: AppColors.border, height: 1),
                        const SizedBox(height: 14),
                        _metaRow(
                          'Region',
                          item.region.isNotEmpty
                              ? item.region
                              : 'Not specified',
                        ),
                        _metaRow(
                          'Currency',
                          item.currency.isNotEmpty
                              ? item.currency
                              : 'Not specified',
                        ),
                        _metaRow(
                          'Effective Date',
                          _formatDate(item.effectiveDate),
                        ),
                        if (item.expiryDate != null &&
                            item.expiryDate!.trim().isNotEmpty)
                          _metaRow(
                            'Valid Until',
                            _formatDate(item.expiryDate),
                          ),
                      ],
                    ),
                  ),
                  if ((item.changeSummary != null &&
                          item.changeSummary!.trim().isNotEmpty) ||
                      (item.notes != null &&
                          item.notes!.trim().isNotEmpty)) ...[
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
                            'PRICING NOTES & SUMMARY',
                            style: AppTypography.heading(
                              15,
                              color: AppColors.navy,
                            ),
                          ),
                          if (item.changeSummary != null &&
                              item.changeSummary!.trim().isNotEmpty) ...[
                            const SizedBox(height: 8),
                            Text(
                              item.changeSummary!,
                              style: AppTypography.body(
                                12.5,
                                color: AppColors.text,
                              ),
                            ),
                          ],
                          if (item.notes != null &&
                              item.notes!.trim().isNotEmpty) ...[
                            const SizedBox(height: 8),
                            Text(
                              item.notes!,
                              style: AppTypography.body(
                                12,
                                color: AppColors.textSubtle,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _metaRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              style: AppTypography.body(12.5, color: AppColors.textSubtle),
            ),
          ),
          Text(
            value,
            style: AppTypography.body(
              12.5,
              color: AppColors.text,
              weight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }

  Widget _pill(String label, {required Color bg, required Color fg}) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        label,
        style: AppTypography.body(10.5, color: fg, weight: FontWeight.w700),
      ),
    );
  }
}
