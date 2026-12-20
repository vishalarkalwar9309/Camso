import 'package:flutter/material.dart';

import '../components/training_question_widgets.dart';
import '../models/training.dart';
import '../repositories/training_repository.dart';
import '../theme/colors.dart';
import '../theme/typography.dart';

class TrainingAssessmentScreen extends StatefulWidget {
  final TrainingAssessment assessment;
  final TrainingRepository? repository;

  const TrainingAssessmentScreen({
    super.key,
    required this.assessment,
    this.repository,
  });

  @override
  State<TrainingAssessmentScreen> createState() =>
      _TrainingAssessmentScreenState();
}

class _TrainingAssessmentScreenState extends State<TrainingAssessmentScreen> {
  late final TrainingRepository _repo =
      widget.repository ?? TrainingRepository();
  final Map<String, dynamic> _answers = {};
  final Map<String, TextEditingController> _textControllers = {};
  final Map<String, String> _validationErrors = {};

  bool _submitting = false;
  String? _submitError;
  TrainingSubmissionResult? _submissionResult;

  @override
  void initState() {
    super.initState();
    _submissionResult = widget.assessment.lastSubmission;
    for (final q in widget.assessment.questions) {
      if (q.type == TrainingQuestionType.shortText) {
        _textControllers[q.id] = TextEditingController();
      }
    }
  }

  @override
  void dispose() {
    for (final c in _textControllers.values) {
      c.dispose();
    }
    super.dispose();
  }

  bool _isAnswered(TrainingQuestion q) {
    final ans = _answers[q.id];
    if (ans == null) return false;
    if (ans is List) return ans.isNotEmpty;
    if (ans is String) return ans.trim().isNotEmpty;
    return true;
  }

  bool _validateAll() {
    final nextErrors = <String, String>{};
    for (final q in widget.assessment.questions) {
      if (q.isRequired && !_isAnswered(q)) {
        nextErrors[q.id] = 'This response is required.';
      }
    }
    setState(() {
      _validationErrors
        ..clear()
        ..addAll(nextErrors);
    });
    return nextErrors.isEmpty;
  }

  Future<void> _submit() async {
    if (_submitting) return;
    if (!_validateAll()) return;

    setState(() {
      _submitting = true;
      _submitError = null;
    });

    try {
      final idempotencyKey =
          'assess-${widget.assessment.id}-rev${widget.assessment.revision}-${DateTime.now().millisecondsSinceEpoch}';
      final result = await _repo.submitAssessment(
        assessmentId: widget.assessment.id,
        answers: Map<String, dynamic>.from(_answers),
        revision: widget.assessment.revision,
        idempotencyKey: idempotencyKey,
      );
      if (!mounted) return;
      setState(() {
        _submitting = false;
        _submissionResult = result;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _submitting = false;
        _submitError = e.toString();
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final questions = widget.assessment.questions;
    final locked = _submissionResult != null && !widget.assessment.allowRetry;

    return Scaffold(
      backgroundColor: AppColors.bg,
      appBar: AppBar(
        backgroundColor: AppColors.blue,
        foregroundColor: Colors.white,
        title: Text(
          widget.assessment.title.toUpperCase(),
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
                if (widget.assessment.instructions.trim().isNotEmpty) ...[
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: AppColors.border),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'ASSESSMENT INSTRUCTIONS',
                          style: AppTypography.heading(14, color: AppColors.blue),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          widget.assessment.instructions,
                          style: AppTypography.body(
                            12.5,
                            color: AppColors.textSubtle,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                ],

                if (_submissionResult != null) ...[
                  TrainingSubmissionResultCard(
                    title: 'Assessment Submitted',
                    result: _submissionResult!,
                  ),
                  const SizedBox(height: 14),
                ],

                if (_submitError != null) ...[
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFEF2F2),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: const Color(0xFFFCA5A5)),
                    ),
                    child: Row(
                      children: [
                        const Icon(Icons.error_outline,
                            size: 18, color: Color(0xFFDC2626)),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            _submitError!,
                            style: AppTypography.body(
                              12,
                              color: const Color(0xFF991B1B),
                            ),
                          ),
                        ),
                        TextButton(
                          onPressed: _submitting ? null : _submit,
                          child: const Text('Retry'),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                ],

                if (questions.isEmpty)
                  Padding(
                    padding: const EdgeInsets.all(24),
                    child: Text(
                      'No assessment questions are configured for this module.',
                      textAlign: TextAlign.center,
                      style: AppTypography.body(13, color: AppColors.textSubtle),
                    ),
                  )
                else ...[
                  for (int i = 0; i < questions.length; i++) ...[
                    TrainingQuestionCard(
                      question: questions[i],
                      questionNumber: i + 1,
                      totalQuestions: questions.length,
                      currentAnswer: _answers[questions[i].id],
                      textController: _textControllers[questions[i].id],
                      validationError: _validationErrors[questions[i].id],
                      onAnswerChanged: locked
                          ? (_) {}
                          : (value) {
                              setState(() {
                                _answers[questions[i].id] = value;
                                _validationErrors.remove(questions[i].id);
                              });
                            },
                    ),
                    const SizedBox(height: 12),
                  ],
                  const SizedBox(height: 6),
                  SizedBox(
                    width: double.infinity,
                    height: 48,
                    child: ElevatedButton.icon(
                      onPressed: (_submitting || locked) ? null : _submit,
                      icon: _submitting
                          ? const SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                          : const Icon(Icons.assignment_turned_in_outlined,
                              size: 18),
                      label: Text(
                        _submitting
                            ? 'SUBMITTING ASSESSMENT...'
                            : (locked
                                ? 'ASSESSMENT COMPLETED'
                                : 'SUBMIT ASSESSMENT'),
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
              ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
