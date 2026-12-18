import 'package:flutter/material.dart';

import '../models/product_availability.dart';
import '../theme/colors.dart';
import '../theme/typography.dart';

class StockStatusBadge extends StatelessWidget {
  final StockStatus status;
  final String? customLabel;

  const StockStatusBadge({
    super.key,
    required this.status,
    this.customLabel,
  });

  static Color colorFor(StockStatus status) {
    switch (status) {
      case StockStatus.inStock:
        return const Color(0xFF16A34A);
      case StockStatus.lowStock:
        return AppColors.orange;
      case StockStatus.outOfStock:
        return const Color(0xFFDC2626);
      case StockStatus.madeToOrder:
        return AppColors.blue;
      case StockStatus.unknown:
        return AppColors.textSubtle;
    }
  }

  @override
  Widget build(BuildContext context) {
    final color = colorFor(status);
    final text = (customLabel != null && customLabel!.trim().isNotEmpty)
        ? customLabel!.trim()
        : status.label;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        text,
        style: AppTypography.body(11.5, color: color, weight: FontWeight.w700),
      ),
    );
  }
}

class LeadTimeInfoBanner extends StatelessWidget {
  final String? leadTime;

  const LeadTimeInfoBanner({super.key, required this.leadTime});

  @override
  Widget build(BuildContext context) {
    final hasLeadTime = leadTime != null && leadTime!.trim().isNotEmpty;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: hasLeadTime ? AppColors.lightBlue : AppColors.bg,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: hasLeadTime ? const Color(0xFFC8CEDF) : AppColors.border,
        ),
      ),
      child: Row(
        children: [
          Icon(
            Icons.local_shipping_outlined,
            size: 18,
            color: hasLeadTime ? AppColors.blue : AppColors.muted,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  hasLeadTime ? 'Estimated Lead Time' : 'Lead Time Unavailable',
                  style: AppTypography.body(
                    11,
                    color: hasLeadTime ? AppColors.blue : AppColors.textSubtle,
                    weight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  hasLeadTime
                      ? leadTime!.trim()
                      : 'Delivery lead time is not currently confirmed by the supply source.',
                  style: AppTypography.body(
                    12,
                    color: hasLeadTime ? AppColors.text : AppColors.muted,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class DistributorAvailabilityTile extends StatelessWidget {
  final DistributorAvailability distributor;
  final VoidCallback? onTap;

  const DistributorAvailabilityTile({
    super.key,
    required this.distributor,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final color = StockStatusBadge.colorFor(distributor.status);
    final leadText = (distributor.leadTime != null &&
            distributor.leadTime!.trim().isNotEmpty)
        ? 'Lead time: ${distributor.leadTime!.trim()}'
        : 'Lead time unavailable';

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
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        distributor.distributorName,
                        style: AppTypography.body(
                          13.5,
                          color: AppColors.text,
                          weight: FontWeight.w700,
                        ),
                      ),
                      if (distributor.locationLabel.isNotEmpty) ...[
                        const SizedBox(height: 2),
                        Text(
                          distributor.locationLabel,
                          style: AppTypography.body(
                            11.5,
                            color: AppColors.textSubtle,
                          ),
                        ),
                      ],
                      const SizedBox(height: 4),
                      Text(
                        leadText,
                        style: AppTypography.body(
                          11,
                          color: AppColors.muted,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 10),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      distributor.status.label,
                      style: AppTypography.body(
                        11.5,
                        color: color,
                        weight: FontWeight.w700,
                      ),
                    ),
                    if (distributor.stockQuantity != null) ...[
                      const SizedBox(height: 2),
                      Text(
                        '${distributor.stockQuantity} units',
                        style: AppTypography.body(
                          11.5,
                          color: AppColors.text,
                          weight: FontWeight.w600,
                        ),
                      ),
                    ],
                    if (onTap != null) ...[
                      const SizedBox(height: 4),
                      const Icon(
                        Icons.chevron_right,
                        size: 18,
                        color: AppColors.muted,
                      ),
                    ],
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
