import 'package:flutter/material.dart';

import '../models/claim.dart';
import '../theme/colors.dart';
import '../theme/typography.dart';

class ClaimStatusBadge extends StatelessWidget {
  final ClaimStatus status;
  final String label;

  const ClaimStatusBadge({
    super.key,
    required this.status,
    required this.label,
  });

  static (Color bg, Color fg, IconData icon) styleFor(ClaimStatus status) {
    switch (status) {
      case ClaimStatus.submitted:
        return (
          AppColors.lightBlue,
          AppColors.blue,
          Icons.upload_file_outlined,
        );
      case ClaimStatus.underReview:
        return (
          const Color(0xFFFEF0E7),
          AppColors.orange,
          Icons.manage_search_outlined,
        );
      case ClaimStatus.informationRequested:
        return (
          const Color(0xFFFFFBEB),
          const Color(0xFFB45309),
          Icons.info_outline,
        );
      case ClaimStatus.approved:
        return (
          const Color(0xFFECFDF5),
          const Color(0xFF059669),
          Icons.check_circle_outline,
        );
      case ClaimStatus.rejected:
        return (
          const Color(0xFFFEF2F2),
          const Color(0xFFDC2626),
          Icons.cancel_outlined,
        );
      case ClaimStatus.resolved:
        return (
          const Color(0xFFECFDF5),
          const Color(0xFF047857),
          Icons.verified_outlined,
        );
      case ClaimStatus.unknown:
        return (
          const Color(0xFFF3F4F6),
          AppColors.textSubtle,
          Icons.help_outline,
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    final (bg, fg, icon) = styleFor(status);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(6),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13, color: fg),
          const SizedBox(width: 4),
          Text(
            label,
            style: AppTypography.body(11, color: fg, weight: FontWeight.w700),
          ),
        ],
      ),
    );
  }
}

class ClaimSummaryCard extends StatelessWidget {
  final Claim claim;
  final VoidCallback onTap;
  final bool showOutcome;

  const ClaimSummaryCard({
    super.key,
    required this.claim,
    required this.onTap,
    this.showOutcome = false,
  });

  @override
  Widget build(BuildContext context) {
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
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        claim.claimReference,
                        style: AppTypography.body(
                          11.5,
                          color: AppColors.blue,
                          weight: FontWeight.w700,
                        ),
                      ),
                    ),
                    ClaimStatusBadge(
                      status: claim.status,
                      label: claim.statusLabel,
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        claim.productName,
                        style: AppTypography.heading(18, color: AppColors.text),
                      ),
                    ),
                    const Icon(Icons.chevron_right, color: AppColors.muted),
                  ],
                ),
                if ((claim.productCode?.isNotEmpty ?? false) ||
                    (claim.serialNumber?.isNotEmpty ?? false)) ...[
                  const SizedBox(height: 3),
                  Text(
                    [
                      if (claim.productCode?.isNotEmpty ?? false)
                        'Code: ${claim.productCode}',
                      if (claim.serialNumber?.isNotEmpty ?? false)
                        'Serial: ${claim.serialNumber}',
                    ].join(' · '),
                    style: AppTypography.body(11, color: AppColors.muted),
                  ),
                ],
                if (claim.description.trim().isNotEmpty) ...[
                  const SizedBox(height: 6),
                  Text(
                    claim.description,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: AppTypography.body(12, color: AppColors.textSubtle),
                  ),
                ],
                if (showOutcome &&
                    claim.outcomeSummary != null &&
                    claim.outcomeSummary!.trim().isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.bg,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      'Outcome: ${claim.outcomeSummary!}',
                      style: AppTypography.body(
                        11.5,
                        color: AppColors.text,
                        weight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
                if (claim.submittedAt != null &&
                    claim.submittedAt!.trim().isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      const Icon(
                        Icons.calendar_today_outlined,
                        size: 12,
                        color: AppColors.muted,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        'Submitted: ${claim.submittedAt!.split('T').first}',
                        style: AppTypography.body(11, color: AppColors.muted),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class ClaimStatusTracker extends StatelessWidget {
  final Claim claim;

  const ClaimStatusTracker({super.key, required this.claim});

  static const List<ClaimStatus> _orderedStages = [
    ClaimStatus.submitted,
    ClaimStatus.underReview,
    ClaimStatus.informationRequested,
    ClaimStatus.approved,
    ClaimStatus.rejected,
    ClaimStatus.resolved,
  ];

  int _stageRank(ClaimStatus s) => _orderedStages.indexOf(s);

  @override
  Widget build(BuildContext context) {
    final currentRank = _stageRank(claim.status);

    // Determine visible tracker pipeline: show Submitted -> Under Review ->
    // Information Requested (if reached/current) -> Approved/Rejected -> Resolved
    final steps = <ClaimStatus>[
      ClaimStatus.submitted,
      ClaimStatus.underReview,
      if (claim.status == ClaimStatus.informationRequested ||
          claim.statusHistory
              .any((h) => h.status == ClaimStatus.informationRequested))
        ClaimStatus.informationRequested,
      if (claim.status == ClaimStatus.rejected)
        ClaimStatus.rejected
      else
        ClaimStatus.approved,
      ClaimStatus.resolved,
    ];

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'CLAIM STATUS TRACKER',
                  style: AppTypography.heading(15, color: AppColors.navy),
                ),
              ),
              ClaimStatusBadge(
                status: claim.status,
                label: claim.statusLabel,
              ),
            ],
          ),
          if (claim.status == ClaimStatus.unknown) ...[
            const SizedBox(height: 10),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: AppColors.lightBlue,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(
                'Current status reported by server: ${claim.statusLabel}',
                style: AppTypography.body(
                  12,
                  color: AppColors.blue,
                  weight: FontWeight.w600,
                ),
              ),
            ),
          ],
          if (claim.statusExplanation != null &&
              claim.statusExplanation!.trim().isNotEmpty) ...[
            const SizedBox(height: 10),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: AppColors.bg,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: AppColors.border),
              ),
              child: Text(
                claim.statusExplanation!,
                style: AppTypography.body(12, color: AppColors.text),
              ),
            ),
          ],
          const SizedBox(height: 14),
          ...List.generate(steps.length, (i) {
            final step = steps[i];
            final isCurrent = claim.status == step;
            final reachedInHistory =
                claim.statusHistory.any((h) => h.status == step);
            final bool isCompleted;
            if (claim.status == ClaimStatus.rejected &&
                step == ClaimStatus.resolved) {
              isCompleted = false;
            } else {
              isCompleted = reachedInHistory ||
                  (currentRank >= 0 &&
                      _stageRank(step) <= currentRank &&
                      !(claim.status == ClaimStatus.approved &&
                          step == ClaimStatus.rejected));
            }
            final (_, fg, _) = ClaimStatusBadge.styleFor(step);

            return Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Column(
                  children: [
                    Container(
                      width: 24,
                      height: 24,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: isCurrent
                            ? fg
                            : (isCompleted
                                ? AppColors.blue
                                : const Color(0xFFE5E7EB)),
                      ),
                      child: Icon(
                        isCurrent || isCompleted ? Icons.check : Icons.circle,
                        size: isCurrent || isCompleted ? 14 : 6,
                        color: isCurrent || isCompleted
                            ? Colors.white
                            : AppColors.muted,
                      ),
                    ),
                    if (i < steps.length - 1)
                      Container(
                        width: 2,
                        height: 22,
                        color: isCompleted
                            ? AppColors.blue
                            : const Color(0xFFE5E7EB),
                      ),
                  ],
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: Text(
                      step.label,
                      style: AppTypography.body(
                        12.5,
                        color: isCurrent
                            ? fg
                            : (isCompleted ? AppColors.text : AppColors.muted),
                        weight: isCurrent ? FontWeight.w700 : FontWeight.w500,
                      ),
                    ),
                  ),
                ),
              ],
            );
          }),
          if (claim.statusHistory.isNotEmpty) ...[
            const SizedBox(height: 14),
            const Divider(color: AppColors.border, height: 1),
            const SizedBox(height: 12),
            Text(
              'STATUS HISTORY',
              style: AppTypography.body(
                11,
                color: AppColors.navy,
                weight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 8),
            ...claim.statusHistory.map(
              (entry) => Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(
                      Icons.history,
                      size: 14,
                      color: AppColors.muted,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            [
                              entry.statusLabel,
                              if (entry.timestamp != null)
                                entry.timestamp!.split('T').first,
                            ].join(' · '),
                            style: AppTypography.body(
                              12,
                              color: AppColors.text,
                              weight: FontWeight.w600,
                            ),
                          ),
                          if (entry.note != null &&
                              entry.note!.trim().isNotEmpty)
                            Text(
                              entry.note!,
                              style: AppTypography.body(
                                11.5,
                                color: AppColors.textSubtle,
                              ),
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
