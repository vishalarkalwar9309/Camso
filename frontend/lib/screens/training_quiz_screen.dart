import 'package:flutter/material.dart';

import '../components/training_question_widgets.dart';
import '../models/training.dart';
import '../repositories/training_repository.dart';
import '../theme/colors.dart';
import '../theme/typography.dart';

class TrainingQuizScreen extends StatefulWidget {
  final TrainingQuiz quiz;
  final TrainingRepository? repository;

  const TrainingQuizScreen({
    super.key,
    required this.quiz,
    this.repository,
  });

  @override
  State<TrainingQuizScreen> createState() => _TrainingQuizScreenState();
}

class _TrainingQuizScreenState extends State<TrainingQuizScreen> {
  late final TrainingRepository _repo =
      widget.repository ?? TrainingRepository();
  final Map<String, dynamic> _answers = {};
  final Map<String, TextEditingController> _textControllers = {};
  final Map<String, String> _validationErrors = {};

  int _currentIndex = 0;
  bool _submitting = false;
  String? _submitError;
  TrainingSubmissionResult? _submissionResult;

  @override
  void initState() {
    super.initState();
    _submissionResult = widget.quiz.lastSubmission;
    for (final q in widget.quiz.questions) {
      if (q.type == TrainingQuestionType.shortText) {
        _textControllers[q.id] = TextEditingController();
      }
    }
  }

  @override
  void dispose() {
    for (final controller in _textControllers.values) {
      controller.dispose();
    }
    super.dispose();
  }

  bool _isQuestionAnswered(TrainingQuestion q) {
    final ans = _answers[q.id];
    if (ans == null) return false;
    if (ans is List) return ans.isNotEmpty;
    if (ans is String) return ans.trim().isNotEmpty;
    return true;
  }

  bool _validateQuestion(TrainingQuestion q) {
    final mustAnswer = !widget.quiz.allowUnanswered && q.isRequired;
    if (!mustAnswer) {
      _validationErrors.remove(q.id);
      return true;
    }
    if (!_isQuestionAnswered(q)) {
      setState(() {
        _validationErrors[q.id] = 'Please select or enter an answer before continuing.';
      });
      return false;
    }
    _validationErrors.remove(q.id);
    return true;
  }

  void _nextQuestion() {
    final questions = widget.quiz.questions;
    if (_currentIndex >= questions.length - 1) return;
    if (!_validateQuestion(questions[_currentIndex])) return;
    setState(() {
      _currentIndex++;
    });
  }

  void _previousQuestion() {
    if (_currentIndex <= 0) return;
    setState(() {
      _currentIndex--;
    });
  }

  Future<void> _submitQuiz() async {
    if (_submitting) return;

    final questions = widget.quiz.questions;
    for (int i = 0; i < questions.length; i++) {
      final q = questions[i];
      if (!widget.quiz.allowUnanswered && q.isRequired && !_isQuestionAnswered(q)) {
        setState(() {
          _currentIndex = i;
          _validationErrors[q.id] = 'Please complete this question before submitting.';
        });
        return;
      }
    }

    setState(() {
      _submitting = true;
      _submitError = null;
    });

    try {
      final idempotencyKey =
          'quiz-${widget.quiz.id}-rev${widget.quiz.revision}-${DateTime.now().millisecondsSinceEpoch}';
      final result = await _repo.submitQuiz(
        quizId: widget.quiz.id,
        answers: Map<String, dynamic>.from(_answers),
        revision: widget.quiz.revision,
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
    final questions = widget.quiz.questions;
    final answeredCount =
        questions.where(_isQuestionAnswered).length;

    return Scaffold(
      backgroundColor: AppColors.bg,
      appBar: AppBar(
        backgroundColor: AppColors.blue,
        foregroundColor: Colors.white,
        title: Text(
          widget.quiz.title.toUpperCase(),
          style: AppTypography.heading(19, color: Colors.white),
        ),
      ),
      body: Column(
        children: [
          Container(height: 2, color: AppColors.orange),
          Expanded(
            child: questions.isEmpty
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Text(
                        'No quiz questions are available for this module yet.',
                        textAlign: TextAlign.center,
                        style: AppTypography.body(13, color: AppColors.textSubtle),
                      ),
                    ),
                  )
                : ListView(
                    padding: const EdgeInsets.all(16),
                    children: [
                      if (widget.quiz.description.trim().isNotEmpty) ...[
                        Container(
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            color: AppColors.lightBlue,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: const Color(0xFFC8CEDF)),
                          ),
                          child: Text(
                            widget.quiz.description,
                            style: AppTypography.body(12.5, color: AppColors.blue),
                          ),
                        ),
                        const SizedBox(height: 12),
                      ],
                      // Quiz progress bar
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
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text(
                                  'Quiz Progress',
                                  style: AppTypography.body(
                                    12,
                                    color: AppColors.text,
                                    weight: FontWeight.w700,
                                  ),
                                ),
                                Text(
                                  '$answeredCount / ${questions.length} answered',
                                  style: AppTypography.body(
                                    11.5,
                                    color: AppColors.blue,
                                    weight: FontWeight.w600,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            ClipRRect(
                              borderRadius: BorderRadius.circular(4),
                              child: LinearProgressIndicator(
                                value: (_currentIndex + 1) / questions.length,
                                minHeight: 6,
                                backgroundColor: AppColors.lightBlue,
                                valueColor: const AlwaysStoppedAnimation<Color>(
                                  AppColors.orange,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 14),

                      if (_submissionResult != null) ...[
                        TrainingSubmissionResultCard(
                          title: 'Quiz Submitted',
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
                                onPressed: _submitting ? null : _submitQuiz,
                                child: const Text('Retry'),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 14),
                      ],

                      TrainingQuestionCard(
                        question: questions[_currentIndex],
                        questionNumber: _currentIndex + 1,
                        totalQuestions: questions.length,
                        currentAnswer: _answers[questions[_currentIndex].id],
                        textController:
                            _textControllers[questions[_currentIndex].id],
                        validationError:
                            _validationErrors[questions[_currentIndex].id],
                        onAnswerChanged: (value) {
                          setState(() {
                            _answers[questions[_currentIndex].id] = value;
                            _validationErrors.remove(questions[_currentIndex].id);
                          });
                        },
                      ),

                      const SizedBox(height: 16),

                      Row(
                        children: [
                          if (_currentIndex > 0)
                            Expanded(
                              child: OutlinedButton.icon(
                                onPressed: _submitting ? null : _previousQuestion,
                                icon: const Icon(Icons.arrow_back, size: 16),
                                label: const Text('Previous'),
                                style: OutlinedButton.styleFrom(
                                  foregroundColor: AppColors.blue,
                                  side: const BorderSide(color: AppColors.border),
                                  minimumSize: const Size.fromHeight(46),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                ),
                              ),
                            ),
                          if (_currentIndex > 0) const SizedBox(width: 10),
                          Expanded(
                            child: _currentIndex < questions.length - 1
                                ? ElevatedButton.icon(
                                    onPressed: _submitting ? null : _nextQuestion,
                                    icon: const Icon(Icons.arrow_forward, size: 16),
                                    label: const Text('Next Question'),
                                    style: ElevatedButton.styleFrom(
                                      backgroundColor: AppColors.blue,
                                      foregroundColor: Colors.white,
                                      minimumSize: const Size.fromHeight(46),
                                      elevation: 0,
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(12),
                                      ),
                                    ),
                                  )
                                : ElevatedButton.icon(
                                    onPressed: _submitting ? null : _submitQuiz,
                                    icon: _submitting
                                        ? const SizedBox(
                                            width: 16,
                                            height: 16,
                                            child: CircularProgressIndicator(
                                              strokeWidth: 2,
                                              color: Colors.white,
                                            ),
                                          )
                                        : const Icon(Icons.send_outlined, size: 16),
                                    label: Text(
                                      _submitting
                                          ? 'SUBMITTING...'
                                          : 'SUBMIT QUIZ',
                                    ),
                                    style: ElevatedButton.styleFrom(
                                      backgroundColor: AppColors.orange,
                                      foregroundColor: Colors.white,
                                      minimumSize: const Size.fromHeight(46),
                                      elevation: 0,
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(12),
                                      ),
                                    ),
                                  ),
                          ),
                        ],
                      ),
                    ],
                  ),
          ),
        ],
      ),
    );
  }
}
