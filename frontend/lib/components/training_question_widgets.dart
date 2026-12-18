import 'package:flutter/material.dart';

import '../models/training.dart';
import '../theme/colors.dart';
import '../theme/typography.dart';

class TrainingStatusPill extends StatelessWidget {
  final TrainingModuleStatus status;

  const TrainingStatusPill({super.key, required this.status});

  @override
  Widget build(BuildContext context) {
    final (Color bg, Color fg, IconData icon) = switch (status) {
      TrainingModuleStatus.completed => (
          const Color(0xFFECFDF5),
          const Color(0xFF059669),
          Icons.check_circle_outline,
        ),
      TrainingModuleStatus.inProgress => (
          const Color(0xFFFEF0E7),
          AppColors.orange,
          Icons.timelapse_outlined,
        ),
      TrainingModuleStatus.notStarted => (
          AppColors.lightBlue,
          AppColors.blue,
          Icons.radio_button_unchecked,
        ),
      TrainingModuleStatus.unknown => (
          const Color(0xFFF3F4F6),
          AppColors.textSubtle,
          Icons.help_outline,
        ),
    };

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(6),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 12, color: fg),
          const SizedBox(width: 4),
          Text(
            status.label,
            style: AppTypography.body(10.5, color: fg, weight: FontWeight.w700),
          ),
        ],
      ),
    );
  }
}

class TrainingProgressBar extends StatelessWidget {
  final double? progressPercent;
  final int? completedLessons;
  final int? totalLessons;

  const TrainingProgressBar({
    super.key,
    this.progressPercent,
    this.completedLessons,
    this.totalLessons,
  });

  @override
  Widget build(BuildContext context) {
    if (progressPercent == null &&
        (completedLessons == null || totalLessons == null)) {
      return Text(
        'Progress tracking unavailable',
        style: AppTypography.body(11, color: AppColors.muted),
      );
    }

    final pending = (completedLessons != null && totalLessons != null)
        ? (totalLessons! - completedLessons!).clamp(0, totalLessons!)
        : null;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            if (completedLessons != null && totalLessons != null)
              Expanded(
                child: Text(
                  '$completedLessons / $totalLessons lessons completed'
                  '${pending != null ? ' · $pending pending' : ''}',
                  style: AppTypography.body(
                    11,
                    color: AppColors.textSubtle,
                    weight: FontWeight.w600,
                  ),
                ),
              )
            else
              const Spacer(),
            if (progressPercent != null)
              Text(
                '${progressPercent!.round()}%',
                style: AppTypography.body(
                  11.5,
                  color: AppColors.blue,
                  weight: FontWeight.w700,
                ),
              ),
          ],
        ),
        if (progressPercent != null) ...[
          const SizedBox(height: 6),
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              value: (progressPercent! / 100).clamp(0.0, 1.0),
              minHeight: 6,
              backgroundColor: AppColors.lightBlue,
              valueColor: AlwaysStoppedAnimation<Color>(
                progressPercent! >= 100
                    ? const Color(0xFF10B981)
                    : AppColors.orange,
              ),
            ),
          ),
        ],
      ],
    );
  }
}

class TrainingQuestionCard extends StatelessWidget {
  final TrainingQuestion question;
  final int questionNumber;
  final int? totalQuestions;
  final dynamic currentAnswer;
  final TextEditingController? textController;
  final ValueChanged<dynamic> onAnswerChanged;
  final String? validationError;

  const TrainingQuestionCard({
    super.key,
    required this.question,
    required this.questionNumber,
    this.totalQuestions,
    required this.currentAnswer,
    this.textController,
    required this.onAnswerChanged,
    this.validationError,
  });

  @override
  Widget build(BuildContext context) {
    final hasError = validationError != null && validationError!.isNotEmpty;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: hasError ? const Color(0xFFDC2626) : AppColors.border,
          width: hasError ? 1.5 : 1,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: AppColors.lightBlue,
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  totalQuestions != null
                      ? 'QUESTION $questionNumber OF $totalQuestions'
                      : 'QUESTION $questionNumber',
                  style: AppTypography.body(
                    10.5,
                    color: AppColors.blue,
                    weight: FontWeight.w700,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              if (question.isRequired)
                Text(
                  '* Required',
                  style: AppTypography.body(
                    10.5,
                    color: AppColors.orange,
                    weight: FontWeight.w700,
                  ),
                ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            question.prompt,
            style: AppTypography.heading(17, color: AppColors.text),
          ),
          if (question.helperText != null &&
              question.helperText!.trim().isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(
              question.helperText!,
              style: AppTypography.body(11.5, color: AppColors.textSubtle),
            ),
          ],
          const SizedBox(height: 14),
          if (question.type == TrainingQuestionType.shortText)
            TextField(
              controller: textController,
              maxLines: 3,
              minLines: 2,
              onChanged: onAnswerChanged,
              style: AppTypography.body(13, color: AppColors.text),
              decoration: InputDecoration(
                hintText: 'Enter your response...',
                hintStyle: AppTypography.body(12.5, color: AppColors.muted),
                filled: true,
                fillColor: AppColors.bg,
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
            )
          else if (question.options.isEmpty)
            Text(
              'No answer options provided for this question.',
              style: AppTypography.body(12, color: AppColors.muted),
            )
          else
            ...question.options.map((opt) {
              if (question.type == TrainingQuestionType.multipleChoice) {
                final selectedSet = currentAnswer is List
                    ? currentAnswer.map((e) => e.toString()).toSet()
                    : <String>{};
                final isSelected = selectedSet.contains(opt.id);
                return _optionTile(
                  label: opt.label,
                  isSelected: isSelected,
                  isMulti: true,
                  onTap: () {
                    final next = Set<String>.from(selectedSet);
                    if (isSelected) {
                      next.remove(opt.id);
                    } else {
                      next.add(opt.id);
                    }
                    onAnswerChanged(next.toList());
                  },
                );
              }

              final isSelected = currentAnswer?.toString() == opt.id;
              return _optionTile(
                label: opt.label,
                isSelected: isSelected,
                isMulti: false,
                onTap: () => onAnswerChanged(opt.id),
              );
            }),
          if (hasError) ...[
            const SizedBox(height: 6),
            Text(
              validationError!,
              style: AppTypography.body(
                11.5,
                color: const Color(0xFFDC2626),
                weight: FontWeight.w600,
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _optionTile({
    required String label,
    required bool isSelected,
    required bool isMulti,
    required VoidCallback onTap,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Material(
        color: isSelected ? AppColors.lightBlue : AppColors.bg,
        borderRadius: BorderRadius.circular(12),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(12),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: isSelected ? AppColors.blue : AppColors.border,
                width: isSelected ? 1.5 : 1,
              ),
            ),
            child: Row(
              children: [
                Icon(
                  isMulti
                      ? (isSelected
                          ? Icons.check_box
                          : Icons.check_box_outline_blank)
                      : (isSelected
                          ? Icons.radio_button_checked
                          : Icons.radio_button_unchecked),
                  size: 20,
                  color: isSelected ? AppColors.blue : AppColors.muted,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    label,
                    style: AppTypography.body(
                      12.5,
                      color: isSelected ? AppColors.blue : AppColors.text,
                      weight: isSelected ? FontWeight.w600 : FontWeight.w400,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class TrainingSubmissionResultCard extends StatelessWidget {
  final String title;
  final TrainingSubmissionResult result;

  const TrainingSubmissionResultCard({
    super.key,
    required this.title,
    required this.result,
  });

  @override
  Widget build(BuildContext context) {
    final bool? passed = result.passed;
    final Color accent = passed == true
        ? const Color(0xFF059669)
        : (passed == false ? const Color(0xFFDC2626) : AppColors.blue);
    final Color bg = passed == true
        ? const Color(0xFFECFDF5)
        : (passed == false ? const Color(0xFFFEF2F2) : AppColors.lightBlue);

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(
              color: bg,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  passed == true
                      ? Icons.verified_outlined
                      : (passed == false
                          ? Icons.error_outline
                          : Icons.check_circle_outline),
                  size: 16,
                  color: accent,
                ),
                const SizedBox(width: 6),
                Text(
                  result.status.toUpperCase(),
                  style: AppTypography.body(
                    11,
                    color: accent,
                    weight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Text(
            title,
            style: AppTypography.heading(20, color: AppColors.blue),
          ),
          if (result.scoreText != null) ...[
            const SizedBox(height: 8),
            Text(
              'Result: ${result.scoreText!}',
              style: AppTypography.body(
                14,
                color: AppColors.text,
                weight: FontWeight.w700,
              ),
            ),
          ],
          if (result.feedback != null && result.feedback!.trim().isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(
              result.feedback!,
              style: AppTypography.body(12.5, color: AppColors.textSubtle),
            ),
          ],
          if (result.submissionId != null) ...[
            const SizedBox(height: 10),
            Text(
              'Reference ID: ${result.submissionId!}',
              style: AppTypography.body(11, color: AppColors.muted),
            ),
          ],
        ],
      ),
    );
  }
}
