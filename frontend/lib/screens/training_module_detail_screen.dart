import 'package:flutter/material.dart';

import '../components/training_question_widgets.dart';
import '../core/utils/ui_feedback.dart';
import '../models/training.dart';
import '../repositories/training_repository.dart';
import '../theme/colors.dart';
import '../theme/typography.dart';
import 'lesson_viewer_screen.dart';
import 'training_assessment_screen.dart';
import 'training_quiz_screen.dart';
import 'video_player_screen.dart';

class TrainingModuleDetailScreen extends StatefulWidget {
  final TrainingModule module;
  final TrainingRepository? repository;
  final VideoSessionFactory? videoSessionFactory;

  const TrainingModuleDetailScreen({
    super.key,
    required this.module,
    this.repository,
    this.videoSessionFactory,
  });

  @override
  State<TrainingModuleDetailScreen> createState() =>
      _TrainingModuleDetailScreenState();
}

class _TrainingModuleDetailScreenState
    extends State<TrainingModuleDetailScreen> {
  late final TrainingRepository _repo =
      widget.repository ?? TrainingRepository();

  late TrainingModule _module;
  bool _loadingDetail = false;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _module = widget.module;
    _refreshDetail();
  }

  Future<void> _refreshDetail() async {
    setState(() {
      _loadingDetail = true;
      _errorMessage = null;
    });

    try {
      final detailed = await _repo.getModuleDetail(_module.id);
      if (!mounted) return;
      setState(() {
        if (detailed != null) {
          _module = detailed;
        }
        _loadingDetail = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loadingDetail = false;
        // Keep existing summary module visible if detail fails cleanly
        if (_module.lessons.isEmpty) {
          _errorMessage = CamsoFeedback.sanitizeError(e);
        }
      });
    }
  }

  void _openLesson(int index) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => LessonViewerScreen(
          module: _module,
          lessons: _module.lessons,
          initialIndex: index,
          repository: _repo,
          videoSessionFactory: widget.videoSessionFactory,
          onLessonCompleted: (updatedLesson, progress) {
            if (!mounted) return;
            final updatedLessons = List<TrainingLesson>.from(_module.lessons);
            final idx =
                updatedLessons.indexWhere((l) => l.id == updatedLesson.id);
            if (idx >= 0) {
              updatedLessons[idx] = updatedLesson;
            }
            setState(() {
              _module = _module.copyWith(
                lessons: updatedLessons,
                status: progress?.moduleStatus,
                completedLessonsCount: progress?.completedLessonsCount,
                totalLessonsCount: progress?.totalLessonsCount,
                progressPercent: progress?.progressPercent,
              );
            });
          },
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final lessons = _module.lessons;

    return Scaffold(
      backgroundColor: AppColors.bg,
      appBar: AppBar(
        backgroundColor: AppColors.blue,
        foregroundColor: Colors.white,
        title: Text(
          'TRAINING MODULE',
          style: AppTypography.heading(20, color: Colors.white),
        ),
        actions: [
          IconButton(
            tooltip: 'Refresh module',
            onPressed: _loadingDetail ? null : _refreshDetail,
            icon: const Icon(Icons.refresh, color: Colors.white),
          ),
        ],
      ),
      body: Column(
        children: [
          Container(height: 2, color: AppColors.orange),
          Expanded(
            child: _loadingDetail && lessons.isEmpty
                ? const Center(
                    child: CircularProgressIndicator(color: AppColors.blue),
                  )
                : _errorMessage != null && lessons.isEmpty
                    ? Center(
                        child: Padding(
                          padding: const EdgeInsets.all(24),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(Icons.error_outline,
                                  size: 42, color: AppColors.textSubtle),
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
                                onPressed: _refreshDetail,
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
                    : ListView(
                        padding: const EdgeInsets.all(16),
                        children: [
                          // Module Overview & Progress Card
                          Container(
                            padding: const EdgeInsets.all(16),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(color: AppColors.border),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Wrap(
                                  spacing: 8,
                                  runSpacing: 6,
                                  children: [
                                    if (_module.category.isNotEmpty)
                                      _pill(
                                        _module.category,
                                        bg: AppColors.lightBlue,
                                        fg: AppColors.blue,
                                      ),
                                    if (_module.durationLabel != null &&
                                        _module.durationLabel!.isNotEmpty)
                                      _pill(
                                        _module.durationLabel!,
                                        bg: const Color(0xFFF3F4F6),
                                        fg: AppColors.textSubtle,
                                      ),
                                    TrainingStatusPill(status: _module.status),
                                  ],
                                ),
                                const SizedBox(height: 10),
                                Text(
                                  _module.title,
                                  style: AppTypography.heading(
                                    22,
                                    color: AppColors.blue,
                                  ),
                                ),
                                if (_module.description.trim().isNotEmpty) ...[
                                  const SizedBox(height: 6),
                                  Text(
                                    _module.description,
                                    style: AppTypography.body(
                                      12.5,
                                      color: AppColors.textSubtle,
                                    ),
                                  ),
                                ],
                                const SizedBox(height: 14),
                                TrainingProgressBar(
                                  progressPercent: _module.progressPercent,
                                  completedLessons:
                                      _module.completedLessonsCount,
                                  totalLessons: _module.totalLessonsCount,
                                ),
                              ],
                            ),
                          ),

                          const SizedBox(height: 18),

                          // Lessons Section
                          Text(
                            'LESSONS (${lessons.length})',
                            style: AppTypography.heading(
                              16,
                              color: AppColors.navy,
                            ),
                          ),
                          const SizedBox(height: 8),

                          if (lessons.isEmpty)
                            Container(
                              padding: const EdgeInsets.all(20),
                              decoration: BoxDecoration(
                                color: Colors.white,
                                borderRadius: BorderRadius.circular(14),
                                border: Border.all(color: AppColors.border),
                              ),
                              child: Text(
                                'No lessons are currently available in this training module.',
                                textAlign: TextAlign.center,
                                style: AppTypography.body(
                                  12.5,
                                  color: AppColors.textSubtle,
                                ),
                              ),
                            )
                          else
                            ...List.generate(lessons.length, (i) {
                              final lesson = lessons[i];
                              return _lessonCard(lesson, i);
                            }),

                          if (_module.quiz != null) ...[
                            const SizedBox(height: 18),
                            _evaluationActionCard(
                              title: _module.quiz!.title,
                              subtitle:
                                  '${_module.quiz!.questions.length} question(s)'
                                  '${_module.quiz!.lastSubmission != null ? ' · ${_module.quiz!.lastSubmission!.status}' : ''}',
                              badgeText: 'QUIZ',
                              accent: AppColors.orange,
                              icon: Icons.quiz_outlined,
                              onTap: () {
                                Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                    builder: (_) => TrainingQuizScreen(
                                      quiz: _module.quiz!,
                                      repository: _repo,
                                    ),
                                  ),
                                );
                              },
                            ),
                          ],

                          if (_module.assessment != null) ...[
                            const SizedBox(height: 12),
                            _evaluationActionCard(
                              title: _module.assessment!.title,
                              subtitle:
                                  '${_module.assessment!.questions.length} item(s)'
                                  '${_module.assessment!.lastSubmission != null ? ' · ${_module.assessment!.lastSubmission!.status}' : ''}',
                              badgeText: 'ASSESSMENT',
                              accent: AppColors.blue,
                              icon: Icons.assignment_turned_in_outlined,
                              onTap: () {
                                Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                    builder: (_) => TrainingAssessmentScreen(
                                      assessment: _module.assessment!,
                                      repository: _repo,
                                    ),
                                  ),
                                );
                              },
                            ),
                          ],
                        ],
                      ),
          ),
        ],
      ),
    );
  }

  Widget _lessonCard(TrainingLesson lesson, int index) {
    final IconData typeIcon = switch (lesson.lessonType) {
      TrainingLessonType.video => Icons.play_circle_outline,
      TrainingLessonType.document => Icons.description_outlined,
      TrainingLessonType.text => Icons.menu_book_outlined,
    };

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
          onTap: () => _openLesson(index),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Row(
              children: [
                Container(
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(
                    color: lesson.isCompleted == true
                        ? const Color(0xFFECFDF5)
                        : AppColors.lightBlue,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Icon(
                    lesson.isCompleted == true ? Icons.check_circle : typeIcon,
                    size: 22,
                    color: lesson.isCompleted == true
                        ? const Color(0xFF059669)
                        : AppColors.blue,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Text(
                            lesson.lessonType.label,
                            style: AppTypography.body(
                              10.5,
                              color: AppColors.blue,
                              weight: FontWeight.w700,
                            ),
                          ),
                          if (lesson.durationLabel != null &&
                              lesson.durationLabel!.isNotEmpty) ...[
                            const SizedBox(width: 8),
                            Text(
                              lesson.durationLabel!,
                              style: AppTypography.body(
                                10.5,
                                color: AppColors.muted,
                              ),
                            ),
                          ],
                        ],
                      ),
                      const SizedBox(height: 3),
                      Text(
                        lesson.title,
                        style: AppTypography.body(
                          13.5,
                          color: AppColors.text,
                          weight: FontWeight.w700,
                        ),
                      ),
                      if (lesson.description.trim().isNotEmpty) ...[
                        const SizedBox(height: 3),
                        Text(
                          lesson.description,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: AppTypography.body(
                            11.5,
                            color: AppColors.textSubtle,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    if (lesson.isCompleted == true)
                      _pill(
                        'Completed',
                        bg: const Color(0xFFECFDF5),
                        fg: const Color(0xFF059669),
                      )
                    else if (lesson.isCompleted == false)
                      _pill(
                        'Pending',
                        bg: const Color(0xFFFEF0E7),
                        fg: AppColors.orange,
                      ),
                    const SizedBox(height: 4),
                    const Icon(Icons.chevron_right,
                        size: 20, color: AppColors.muted),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _evaluationActionCard({
    required String title,
    required String subtitle,
    required String badgeText,
    required Color accent,
    required IconData icon,
    required VoidCallback onTap,
  }) {
    return Container(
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
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: accent.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(icon, color: accent, size: 22),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        badgeText,
                        style: AppTypography.body(
                          10,
                          color: accent,
                          weight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        title,
                        style: AppTypography.heading(17, color: AppColors.text),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        subtitle,
                        style: AppTypography.body(
                          11.5,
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
