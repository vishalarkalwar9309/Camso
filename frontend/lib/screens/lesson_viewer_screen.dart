import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../components/document_card.dart';
import '../core/utils/ui_feedback.dart';
import '../models/training.dart';
import '../repositories/training_repository.dart';
import '../state/app_state.dart';
import '../theme/colors.dart';
import '../theme/typography.dart';
import 'document_detail_screen.dart';
import 'video_player_screen.dart';

class LessonViewerScreen extends StatefulWidget {
  final TrainingModule module;
  final List<TrainingLesson> lessons;
  final int initialIndex;
  final TrainingRepository? repository;
  final VideoSessionFactory? videoSessionFactory;
  final void Function(TrainingLesson updatedLesson, TrainingLessonCompletionResult? progress)?
      onLessonCompleted;

  const LessonViewerScreen({
    super.key,
    required this.module,
    required this.lessons,
    required this.initialIndex,
    this.repository,
    this.videoSessionFactory,
    this.onLessonCompleted,
  });

  @override
  State<LessonViewerScreen> createState() => _LessonViewerScreenState();
}

class _LessonViewerScreenState extends State<LessonViewerScreen> {
  late final TrainingRepository _repo =
      widget.repository ?? TrainingRepository();
  late List<TrainingLesson> _lessons;
  late int _currentIndex;

  VideoPlayerSession? _videoSession;
  bool _videoLoading = false;
  String? _videoError;
  bool _markingComplete = false;
  int _lastSyncedSecond = -1;

  TrainingLesson get _currentLesson => _lessons[_currentIndex];

  bool get _hasVideo =>
      _currentLesson.lessonType == TrainingLessonType.video ||
      (_currentLesson.videoUrl != null &&
          _currentLesson.videoUrl!.trim().isNotEmpty);

  @override
  void initState() {
    super.initState();
    _lessons = List<TrainingLesson>.from(widget.lessons);
    _currentIndex = widget.initialIndex.clamp(0, _lessons.length - 1);
    _initVideoForCurrentLesson();
  }

  @override
  void dispose() {
    _syncVideoProgress();
    _disposeVideoSession();
    super.dispose();
  }

  void _disposeVideoSession() {
    _videoSession?.removeListener(_onVideoTick);
    _videoSession?.dispose();
    _videoSession = null;
  }

  bool _isValidHttpUrl(String? raw) {
    if (raw == null || raw.trim().isEmpty) return false;
    final uri = Uri.tryParse(raw.trim());
    return uri != null &&
        (uri.scheme == 'http' || uri.scheme == 'https') &&
        uri.host.isNotEmpty;
  }

  Future<void> _initVideoForCurrentLesson() async {
    _disposeVideoSession();
    _lastSyncedSecond = -1;

    if (!_hasVideo) {
      setState(() {
        _videoLoading = false;
        _videoError = null;
      });
      return;
    }

    var src = _currentLesson.videoUrl?.trim();
    if (!_isValidHttpUrl(src)) {
      src = await _repo.getLessonVideoUrl(_currentLesson.id);
    }
    if (!_isValidHttpUrl(src)) {
      if (!mounted) return;
      setState(() {
        _videoLoading = false;
        _videoError = 'Video lesson source URL is unavailable or invalid.';
      });
      return;
    }

    setState(() {
      _videoLoading = true;
      _videoError = null;
    });

    final factory = widget.videoSessionFactory ??
        (String source, {required bool isLocalFile}) =>
            ChewieVideoPlayerSession(source: source, isLocalFile: isLocalFile);

    final session = factory(src!, isLocalFile: false);
    _videoSession = session;

    try {
      await session.initialize();
      if (!mounted || _videoSession != session) {
        session.dispose();
        return;
      }
      if (session.hasError) {
        setState(() {
          _videoLoading = false;
          _videoError =
              session.errorDescription ?? 'Unable to play this video lesson.';
        });
        return;
      }

      final resumeSec = _currentLesson.resumePositionSeconds ?? 0;
      if (resumeSec > 0 && session.duration.inSeconds > resumeSec) {
        await session.seekTo(Duration(seconds: resumeSec));
      }

      session.addListener(_onVideoTick);
      setState(() {
        _videoLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _videoLoading = false;
        _videoError = 'Failed to load video lesson: $e';
      });
    }
  }

  void _onVideoTick() {
    if (!mounted) return;
    final s = _videoSession;
    if (s != null && s.hasError && _videoError == null) {
      setState(() {
        _videoError = s.errorDescription ?? 'Playback error occurred.';
      });
      return;
    }
    if (s != null) {
      final sec = s.position.inSeconds;
      if ((sec - _lastSyncedSecond).abs() >= 15) {
        _lastSyncedSecond = sec;
        _syncVideoProgress();
      }
    }
    setState(() {});
  }

  void _syncVideoProgress() {
    final s = _videoSession;
    if (s == null || s.hasError || _videoLoading) return;
    final pos = s.position.inSeconds;
    if (pos <= 0) return;
    _lessons[_currentIndex] =
        _currentLesson.copyWith(resumePositionSeconds: pos);
    _repo.saveVideoProgress(
      moduleId: widget.module.id,
      lessonId: _currentLesson.id,
      positionSeconds: pos,
      revision: widget.module.revision,
      durationSeconds:
          s.duration.inSeconds > 0 ? s.duration.inSeconds : null,
    );
  }

  void _goToLesson(int index) {
    if (index < 0 || index >= _lessons.length || index == _currentIndex) {
      return;
    }
    _syncVideoProgress();
    setState(() {
      _currentIndex = index;
    });
    _initVideoForCurrentLesson();
  }

  Future<void> _markComplete() async {
    if (_markingComplete) return;
    setState(() {
      _markingComplete = true;
    });

    try {
      final result = await _repo.markLessonComplete(
        moduleId: widget.module.id,
        lessonId: _currentLesson.id,
        revision: widget.module.revision,
        videoPositionSeconds: _videoSession?.position.inSeconds,
      );
      if (!mounted) return;
      final updated = _currentLesson.copyWith(isCompleted: result.isCompleted);
      setState(() {
        _lessons[_currentIndex] = updated;
        _markingComplete = false;
      });
      widget.onLessonCompleted?.call(updated, result);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Lesson marked as completed.'),
          backgroundColor: Color(0xFF10B981),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _markingComplete = false;
      });
      CamsoFeedback.showError(context, CamsoFeedback.sanitizeError(e));
    }
  }

  String _formatDuration(Duration d) {
    final totalSecs = d.inSeconds.clamp(0, 86400);
    final mins = (totalSecs ~/ 60).toString().padLeft(2, '0');
    final secs = (totalSecs % 60).toString().padLeft(2, '0');
    return '$mins:$secs';
  }

  @override
  Widget build(BuildContext context) {
    final lesson = _currentLesson;
    final state = context.watch<AppState>();

    return Scaffold(
      backgroundColor: AppColors.bg,
      appBar: AppBar(
        backgroundColor: AppColors.blue,
        foregroundColor: Colors.white,
        title: Text(
          'LESSON ${_currentIndex + 1} OF ${_lessons.length}',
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
                // Metadata header card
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
                          _pill(
                            lesson.lessonType.label,
                            bg: AppColors.lightBlue,
                            fg: AppColors.blue,
                          ),
                          if (lesson.durationLabel != null &&
                              lesson.durationLabel!.isNotEmpty)
                            _pill(
                              lesson.durationLabel!,
                              bg: const Color(0xFFF3F4F6),
                              fg: AppColors.textSubtle,
                            ),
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
                        ],
                      ),
                      const SizedBox(height: 10),
                      Text(
                        lesson.title,
                        style: AppTypography.heading(22, color: AppColors.blue),
                      ),
                      if (lesson.description.trim().isNotEmpty) ...[
                        const SizedBox(height: 6),
                        Text(
                          lesson.description,
                          style: AppTypography.body(
                            12.5,
                            color: AppColors.textSubtle,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),

                if (_hasVideo) ...[
                  const SizedBox(height: 14),
                  _buildVideoSection(lesson),
                ],

                if (lesson.imageUrls.isNotEmpty) ...[
                  const SizedBox(height: 14),
                  for (final url in lesson.imageUrls) ...[
                    ClipRRect(
                      borderRadius: BorderRadius.circular(14),
                      child: Container(
                        color: Colors.white,
                        height: 200,
                        width: double.infinity,
                        child: Image.network(
                          url,
                          fit: BoxFit.contain,
                          loadingBuilder: (context, child, progress) {
                            if (progress == null) return child;
                            return const Center(
                              child: CircularProgressIndicator(
                                color: AppColors.blue,
                              ),
                            );
                          },
                          errorBuilder: (_, __, ___) => Center(
                            child: Text(
                              'Image unavailable',
                              style: AppTypography.body(
                                12,
                                color: AppColors.muted,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                  ],
                ],

                if (lesson.content.trim().isNotEmpty) ...[
                  const SizedBox(height: 14),
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: AppColors.border),
                    ),
                    child: Text(
                      lesson.content,
                      style: AppTypography.body(13, color: AppColors.text)
                          .copyWith(height: 1.55),
                    ),
                  ),
                ],

                if (lesson.attachments.isNotEmpty) ...[
                  const SizedBox(height: 16),
                  Text(
                    'LESSON MATERIALS',
                    style: AppTypography.heading(15, color: AppColors.navy),
                  ),
                  const SizedBox(height: 8),
                  ...lesson.attachments.map(
                    (doc) => DocumentCard(
                      doc: doc,
                      downloadService: state.documentDownloadService,
                      onTap: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => DocumentDetailScreen(
                              document: doc,
                              documentId: doc.id,
                              title: doc.title,
                              downloadService: state.documentDownloadService,
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                ],

                if (lesson.allowMarkComplete && lesson.isCompleted != true) ...[
                  const SizedBox(height: 18),
                  SizedBox(
                    width: double.infinity,
                    height: 46,
                    child: ElevatedButton.icon(
                      onPressed: _markingComplete ? null : _markComplete,
                      icon: _markingComplete
                          ? const SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                          : const Icon(Icons.check_circle_outline, size: 18),
                      label: Text(
                        _markingComplete
                            ? 'SAVING PROGRESS...'
                            : 'MARK LESSON COMPLETE',
                      ),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF10B981),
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

          // Previous / Next Lesson Navigation Footer
          Container(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 14),
            decoration: const BoxDecoration(
              color: Colors.white,
              border: Border(top: BorderSide(color: AppColors.border)),
            ),
            child: Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _currentIndex > 0
                        ? () => _goToLesson(_currentIndex - 1)
                        : null,
                    icon: const Icon(Icons.chevron_left, size: 18),
                    label: const Text('Previous Lesson'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppColors.blue,
                      side: const BorderSide(color: AppColors.border),
                      minimumSize: const Size.fromHeight(44),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: ElevatedButton.icon(
                    onPressed: _currentIndex < _lessons.length - 1
                        ? () => _goToLesson(_currentIndex + 1)
                        : null,
                    icon: const Icon(Icons.chevron_right, size: 18),
                    label: const Text('Next Lesson'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.blue,
                      foregroundColor: Colors.white,
                      minimumSize: const Size.fromHeight(44),
                      elevation: 0,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildVideoSection(TrainingLesson lesson) {
    final s = _videoSession;
    return Column(
      children: [
        Container(
          width: double.infinity,
          decoration: BoxDecoration(
            color: const Color(0xFF0F172A),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: AppColors.border),
          ),
          clipBehavior: Clip.antiAlias,
          child: AspectRatio(
            aspectRatio: s?.aspectRatio ?? (16 / 9),
            child: _videoLoading
                ? const Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        CircularProgressIndicator(color: AppColors.orange),
                        SizedBox(height: 10),
                        Text(
                          'Loading training video...',
                          style: TextStyle(color: Colors.white70, fontSize: 12),
                        ),
                      ],
                    ),
                  )
                : _videoError != null
                    ? Center(
                        child: Padding(
                          padding: const EdgeInsets.all(18),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(Icons.error_outline,
                                  color: Colors.white70, size: 32),
                              const SizedBox(height: 8),
                              Text(
                                _videoError!,
                                textAlign: TextAlign.center,
                                style: AppTypography.body(
                                  12,
                                  color: Colors.white,
                                ),
                              ),
                              const SizedBox(height: 10),
                              OutlinedButton.icon(
                                onPressed: _initVideoForCurrentLesson,
                                icon: const Icon(Icons.refresh, size: 15),
                                label: const Text('Retry Video'),
                                style: OutlinedButton.styleFrom(
                                  foregroundColor: Colors.white,
                                  side: const BorderSide(color: Colors.white54),
                                ),
                              ),
                            ],
                          ),
                        ),
                      )
                    : s == null
                        ? const SizedBox.shrink()
                        : s.buildPlayerWidget(context),
          ),
        ),
        if (!_videoLoading && _videoError == null && s != null) ...[
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: AppColors.border),
            ),
            child: Row(
              children: [
                IconButton(
                  tooltip: s.isPlaying ? 'Pause' : 'Play',
                  onPressed: () {
                    if (s.isPlaying) {
                      s.pause();
                      _syncVideoProgress();
                    } else {
                      s.play();
                    }
                  },
                  icon: Icon(
                    s.isPlaying
                        ? Icons.pause_circle_filled
                        : Icons.play_circle_filled,
                    color: AppColors.blue,
                    size: 30,
                  ),
                ),
                Expanded(
                  child: Slider(
                    value: s.duration.inMilliseconds > 0
                        ? s.position.inMilliseconds
                            .clamp(0, s.duration.inMilliseconds)
                            .toDouble()
                        : 0.0,
                    min: 0.0,
                    max: s.duration.inMilliseconds > 0
                        ? s.duration.inMilliseconds.toDouble()
                        : 1.0,
                    activeColor: AppColors.orange,
                    inactiveColor: AppColors.lightBlue,
                    onChanged: s.duration.inMilliseconds > 0
                        ? (v) {
                            s.seekTo(Duration(milliseconds: v.round()));
                          }
                        : null,
                  ),
                ),
                Text(
                  '${_formatDuration(s.position)} / ${_formatDuration(s.duration)}',
                  style: AppTypography.body(
                    10.5,
                    color: AppColors.muted,
                    weight: FontWeight.w600,
                  ),
                ),
                IconButton(
                  tooltip: 'Open fullscreen player',
                  onPressed: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => VideoPlayerScreen(
                          title: lesson.title,
                          videoSource: lesson.videoUrl,
                          description: lesson.description,
                          sessionFactory: widget.videoSessionFactory,
                        ),
                      ),
                    );
                  },
                  icon: const Icon(
                    Icons.fullscreen,
                    color: AppColors.blue,
                    size: 22,
                  ),
                ),
              ],
            ),
          ),
        ],
      ],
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
