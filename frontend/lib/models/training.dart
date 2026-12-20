import 'document.dart';

enum TrainingModuleStatus {
  notStarted,
  inProgress,
  completed,
  unknown;

  String get label {
    switch (this) {
      case TrainingModuleStatus.notStarted:
        return 'Not Started';
      case TrainingModuleStatus.inProgress:
        return 'In Progress';
      case TrainingModuleStatus.completed:
        return 'Completed';
      case TrainingModuleStatus.unknown:
        return 'Status Pending';
    }
  }

  static TrainingModuleStatus fromString(String? raw) {
    final normalized = (raw ?? '').trim().toLowerCase().replaceAll('_', ' ');
    if (normalized == 'completed' || normalized == 'complete') {
      return TrainingModuleStatus.completed;
    }
    if (normalized == 'in progress' ||
        normalized == 'ongoing' ||
        normalized == 'started') {
      return TrainingModuleStatus.inProgress;
    }
    if (normalized == 'not started' || normalized == 'pending') {
      return TrainingModuleStatus.notStarted;
    }
    return TrainingModuleStatus.unknown;
  }
}

enum TrainingLessonType {
  video,
  text,
  document;

  String get label {
    switch (this) {
      case TrainingLessonType.video:
        return 'Video Lesson';
      case TrainingLessonType.text:
        return 'Text Lesson';
      case TrainingLessonType.document:
        return 'Document Lesson';
    }
  }

  static TrainingLessonType fromJson(Map<String, dynamic> json) {
    final raw = (json['lesson_type'] ?? json['type'] ?? '')
        .toString()
        .trim()
        .toLowerCase();
    final hasVideo = json['video_url'] != null &&
        json['video_url'].toString().trim().isNotEmpty;
    if (raw.contains('video') || hasVideo) return TrainingLessonType.video;
    if (raw.contains('doc') || raw.contains('pdf')) {
      return TrainingLessonType.document;
    }
    return TrainingLessonType.text;
  }
}

enum TrainingQuestionType {
  singleChoice,
  multipleChoice,
  trueFalse,
  shortText;

  static TrainingQuestionType fromString(String? raw) {
    final normalized = (raw ?? '').trim().toLowerCase();
    if (normalized.contains('multi')) {
      return TrainingQuestionType.multipleChoice;
    }
    if (normalized.contains('true') || normalized.contains('bool')) {
      return TrainingQuestionType.trueFalse;
    }
    if (normalized.contains('text') ||
        normalized.contains('open') ||
        normalized.contains('essay') ||
        normalized.contains('input')) {
      return TrainingQuestionType.shortText;
    }
    return TrainingQuestionType.singleChoice;
  }
}

class TrainingAnswerOption {
  final String id;
  final String label;

  const TrainingAnswerOption({
    required this.id,
    required this.label,
  });

  factory TrainingAnswerOption.fromJson(dynamic raw, int index) {
    if (raw is Map) {
      return TrainingAnswerOption(
        id: (raw['id'] ?? raw['value'] ?? raw['key'] ?? '$index').toString(),
        label: (raw['label'] ?? raw['text'] ?? raw['title'] ?? '').toString(),
      );
    }
    return TrainingAnswerOption(
      id: raw.toString(),
      label: raw.toString(),
    );
  }
}

class TrainingQuestion {
  final String id;
  final String prompt;
  final TrainingQuestionType type;
  final List<TrainingAnswerOption> options;
  final bool isRequired;
  final String? helperText;

  const TrainingQuestion({
    required this.id,
    required this.prompt,
    required this.type,
    this.options = const [],
    this.isRequired = true,
    this.helperText,
  });

  factory TrainingQuestion.fromJson(Map<String, dynamic> json, int index) {
    final qType = TrainingQuestionType.fromString(
      (json['question_type'] ?? json['type'])?.toString(),
    );
    final rawOptions = json['options'] ?? json['choices'];
    List<TrainingAnswerOption> parsedOptions = [];
    if (rawOptions is List) {
      parsedOptions = [
        for (int i = 0; i < rawOptions.length; i++)
          TrainingAnswerOption.fromJson(rawOptions[i], i),
      ];
    } else if (qType == TrainingQuestionType.trueFalse) {
      parsedOptions = const [
        TrainingAnswerOption(id: 'true', label: 'True'),
        TrainingAnswerOption(id: 'false', label: 'False'),
      ];
    }

    return TrainingQuestion(
      id: (json['id'] ?? 'q_$index').toString(),
      prompt: (json['prompt'] ?? json['question'] ?? json['title'] ?? '')
          .toString(),
      type: qType,
      options: parsedOptions,
      isRequired:
          json['is_required'] != false && json['required'] != false,
      helperText: json['helper_text']?.toString(),
    );
  }
}

class TrainingSubmissionResult {
  final String? submissionId;
  final String status;
  final bool? passed;
  final String? scoreText;
  final String? feedback;
  final String? submittedAt;

  const TrainingSubmissionResult({
    this.submissionId,
    required this.status,
    this.passed,
    this.scoreText,
    this.feedback,
    this.submittedAt,
  });

  factory TrainingSubmissionResult.fromJson(Map<String, dynamic> json) {
    final rawScore = json['score_text'] ?? json['score_display'];
    final numScore = json['score'];
    final maxScore = json['max_score'];
    String? resolvedScore;
    if (rawScore != null && rawScore.toString().trim().isNotEmpty) {
      resolvedScore = rawScore.toString().trim();
    } else if (numScore is num && maxScore is num) {
      resolvedScore = '$numScore / $maxScore';
    } else if (numScore is num) {
      resolvedScore = '$numScore%';
    }

    return TrainingSubmissionResult(
      submissionId: json['submission_id']?.toString() ?? json['id']?.toString(),
      status: (json['status'] ?? 'Submitted').toString(),
      passed: json['passed'] is bool ? json['passed'] as bool : null,
      scoreText: resolvedScore,
      feedback: (json['feedback'] ?? json['message'])?.toString(),
      submittedAt: json['submitted_at']?.toString(),
    );
  }
}

class TrainingQuiz {
  final String id;
  final String title;
  final String description;
  final int revision;
  final List<TrainingQuestion> questions;
  final bool allowUnanswered;
  final TrainingSubmissionResult? lastSubmission;

  const TrainingQuiz({
    required this.id,
    required this.title,
    this.description = '',
    this.revision = 1,
    required this.questions,
    this.allowUnanswered = false,
    this.lastSubmission,
  });

  factory TrainingQuiz.fromJson(Map<String, dynamic> json) {
    final rawQs = json['questions'];
    final questions = rawQs is List
        ? [
            for (int i = 0; i < rawQs.length; i++)
              if (rawQs[i] is Map)
                TrainingQuestion.fromJson(
                  Map<String, dynamic>.from(rawQs[i] as Map),
                  i,
                ),
          ]
        : <TrainingQuestion>[];

    final rawLast = json['last_submission'];
    return TrainingQuiz(
      id: (json['id'] ?? '').toString(),
      title: (json['title'] ?? 'Module Quiz').toString(),
      description: (json['description'] ?? '').toString(),
      revision: json['revision'] is num ? (json['revision'] as num).toInt() : 1,
      questions: questions,
      allowUnanswered: json['allow_unanswered'] == true,
      lastSubmission: rawLast is Map
          ? TrainingSubmissionResult.fromJson(
              Map<String, dynamic>.from(rawLast),
            )
          : null,
    );
  }
}

class TrainingAssessment {
  final String id;
  final String title;
  final String instructions;
  final int revision;
  final List<TrainingQuestion> questions;
  final bool allowRetry;
  final TrainingSubmissionResult? lastSubmission;

  const TrainingAssessment({
    required this.id,
    required this.title,
    this.instructions = '',
    this.revision = 1,
    required this.questions,
    this.allowRetry = true,
    this.lastSubmission,
  });

  factory TrainingAssessment.fromJson(Map<String, dynamic> json) {
    final rawQs = json['questions'];
    final questions = rawQs is List
        ? [
            for (int i = 0; i < rawQs.length; i++)
              if (rawQs[i] is Map)
                TrainingQuestion.fromJson(
                  Map<String, dynamic>.from(rawQs[i] as Map),
                  i,
                ),
          ]
        : <TrainingQuestion>[];

    final rawLast = json['last_submission'];
    return TrainingAssessment(
      id: (json['id'] ?? '').toString(),
      title: (json['title'] ?? 'Module Assessment').toString(),
      instructions:
          (json['instructions'] ?? json['description'] ?? '').toString(),
      revision: json['revision'] is num ? (json['revision'] as num).toInt() : 1,
      questions: questions,
      allowRetry: json['allow_retry'] != false,
      lastSubmission: rawLast is Map
          ? TrainingSubmissionResult.fromJson(
              Map<String, dynamic>.from(rawLast),
            )
          : null,
    );
  }
}

class TrainingLesson {
  final String id;
  final String moduleId;
  final int order;
  final String title;
  final String description;
  final TrainingLessonType lessonType;
  final String content;
  final String? videoUrl;
  final List<String> imageUrls;
  final List<Document> attachments;
  final String? durationLabel;
  final bool? isCompleted;
  final bool allowMarkComplete;
  final int? resumePositionSeconds;

  const TrainingLesson({
    required this.id,
    required this.moduleId,
    this.order = 0,
    required this.title,
    this.description = '',
    required this.lessonType,
    this.content = '',
    this.videoUrl,
    this.imageUrls = const [],
    this.attachments = const [],
    this.durationLabel,
    this.isCompleted,
    this.allowMarkComplete = true,
    this.resumePositionSeconds,
  });

  TrainingLesson copyWith({
    bool? isCompleted,
    int? resumePositionSeconds,
  }) {
    return TrainingLesson(
      id: id,
      moduleId: moduleId,
      order: order,
      title: title,
      description: description,
      lessonType: lessonType,
      content: content,
      videoUrl: videoUrl,
      imageUrls: imageUrls,
      attachments: attachments,
      durationLabel: durationLabel,
      isCompleted: isCompleted ?? this.isCompleted,
      allowMarkComplete: allowMarkComplete,
      resumePositionSeconds:
          resumePositionSeconds ?? this.resumePositionSeconds,
    );
  }

  factory TrainingLesson.fromJson(
    Map<String, dynamic> json, {
    String fallbackModuleId = '',
    int index = 0,
  }) {
    final rawImages = json['image_urls'] ?? json['images'];
    final images = <String>[];
    if (rawImages is List) {
      for (final img in rawImages) {
        final s = img?.toString().trim() ?? '';
        if (s.isNotEmpty) images.add(s);
      }
    }

    final rawDocs = json['attachments'] ?? json['documents'];
    final docs = <Document>[];
    if (rawDocs is List) {
      for (final d in rawDocs) {
        if (d is Map) {
          docs.add(Document.fromJson(Map<String, dynamic>.from(d)));
        }
      }
    }

    final rawOrder = json['order'] ?? json['sort_order'];
    final rawResume =
        json['resume_position_seconds'] ?? json['video_progress_seconds'];

    return TrainingLesson(
      id: (json['id'] ?? 'lesson_$index').toString(),
      moduleId: (json['module_id'] ?? fallbackModuleId).toString(),
      order: rawOrder is num ? rawOrder.toInt() : index + 1,
      title: (json['title'] ?? '').toString(),
      description: (json['description'] ?? json['summary'] ?? '').toString(),
      lessonType: TrainingLessonType.fromJson(json),
      content: (json['content'] ?? json['body'] ?? '').toString(),
      videoUrl: (json['video_url'] ?? json['stream_url'])?.toString(),
      imageUrls: images,
      attachments: docs,
      durationLabel: json['duration']?.toString(),
      isCompleted: json['is_completed'] is bool
          ? json['is_completed'] as bool
          : null,
      allowMarkComplete: json['allow_mark_complete'] != false,
      resumePositionSeconds: rawResume is num ? rawResume.toInt() : null,
    );
  }
}

class TrainingModule {
  final String id;
  final String title;
  final String description;
  final String category;
  final String? durationLabel;
  final int revision;
  final TrainingModuleStatus status;
  final int? completedLessonsCount;
  final int? totalLessonsCount;
  final double? progressPercent;
  final String? thumbnailUrl;
  final List<TrainingLesson> lessons;
  final TrainingQuiz? quiz;
  final TrainingAssessment? assessment;
  final String? updatedAt;

  const TrainingModule({
    required this.id,
    required this.title,
    this.description = '',
    this.category = '',
    this.durationLabel,
    this.revision = 1,
    this.status = TrainingModuleStatus.unknown,
    this.completedLessonsCount,
    this.totalLessonsCount,
    this.progressPercent,
    this.thumbnailUrl,
    this.lessons = const [],
    this.quiz,
    this.assessment,
    this.updatedAt,
  });

  bool get hasSuppliedProgress =>
      progressPercent != null ||
      (completedLessonsCount != null && totalLessonsCount != null);

  int? get pendingLessonsCount {
    if (totalLessonsCount != null && completedLessonsCount != null) {
      return (totalLessonsCount! - completedLessonsCount!)
          .clamp(0, totalLessonsCount!);
    }
    return null;
  }

  TrainingModule copyWith({
    TrainingModuleStatus? status,
    int? completedLessonsCount,
    int? totalLessonsCount,
    double? progressPercent,
    List<TrainingLesson>? lessons,
    TrainingQuiz? quiz,
    TrainingAssessment? assessment,
  }) {
    return TrainingModule(
      id: id,
      title: title,
      description: description,
      category: category,
      durationLabel: durationLabel,
      revision: revision,
      status: status ?? this.status,
      completedLessonsCount:
          completedLessonsCount ?? this.completedLessonsCount,
      totalLessonsCount: totalLessonsCount ?? this.totalLessonsCount,
      progressPercent: progressPercent ?? this.progressPercent,
      thumbnailUrl: thumbnailUrl,
      lessons: lessons ?? this.lessons,
      quiz: quiz ?? this.quiz,
      assessment: assessment ?? this.assessment,
      updatedAt: updatedAt,
    );
  }

  factory TrainingModule.fromJson(Map<String, dynamic> json) {
    final modId = (json['id'] ?? '').toString();
    final rawLessons = json['lessons'];
    final lessons = rawLessons is List
        ? [
            for (int i = 0; i < rawLessons.length; i++)
              if (rawLessons[i] is Map)
                TrainingLesson.fromJson(
                  Map<String, dynamic>.from(rawLessons[i] as Map),
                  fallbackModuleId: modId,
                  index: i,
                ),
          ]
        : <TrainingLesson>[];

    final rawCompleted = json['completed_lessons_count'] ??
        json['completed_lessons'];
    final rawTotal = json['total_lessons_count'] ?? json['total_lessons'];
    final rawPct = json['progress_percent'] ?? json['progress'];

    final rawQuiz = json['quiz'];
    final rawAssessment = json['assessment'];

    return TrainingModule(
      id: modId,
      title: (json['title'] ?? json['name'] ?? '').toString(),
      description: (json['description'] ?? '').toString(),
      category: (json['category'] ?? '').toString(),
      durationLabel: json['duration']?.toString(),
      revision: json['revision'] is num ? (json['revision'] as num).toInt() : 1,
      status: TrainingModuleStatus.fromString(json['status']?.toString()),
      completedLessonsCount:
          rawCompleted is num ? rawCompleted.toInt() : null,
      totalLessonsCount: rawTotal is num ? rawTotal.toInt() : null,
      progressPercent: rawPct is num ? rawPct.toDouble().clamp(0, 100) : null,
      thumbnailUrl: json['thumbnail_url']?.toString(),
      lessons: lessons,
      quiz: rawQuiz is Map
          ? TrainingQuiz.fromJson(Map<String, dynamic>.from(rawQuiz))
          : null,
      assessment: rawAssessment is Map
          ? TrainingAssessment.fromJson(
              Map<String, dynamic>.from(rawAssessment),
            )
          : null,
      updatedAt: json['updated_at']?.toString(),
    );
  }
}

class TrainingOverallProgress {
  final int? completedLessons;
  final int? pendingLessons;
  final int? completedModules;
  final int? ongoingModules;
  final double? overallPercent;

  const TrainingOverallProgress({
    this.completedLessons,
    this.pendingLessons,
    this.completedModules,
    this.ongoingModules,
    this.overallPercent,
  });

  bool get hasAnyData =>
      completedLessons != null ||
      pendingLessons != null ||
      completedModules != null ||
      ongoingModules != null ||
      overallPercent != null;

  factory TrainingOverallProgress.fromJson(Map<String, dynamic> json) {
    final rawPct = json['overall_progress_percent'] ?? json['progress_percent'];
    final rawCompLessons = json['completed_lessons'];
    final rawPendLessons = json['pending_lessons'];
    final rawCompModules = json['completed_modules'];
    final rawOngoing = json['ongoing_modules'] ?? json['in_progress_modules'];

    return TrainingOverallProgress(
      completedLessons:
          rawCompLessons is num ? rawCompLessons.toInt() : null,
      pendingLessons: rawPendLessons is num ? rawPendLessons.toInt() : null,
      completedModules:
          rawCompModules is num ? rawCompModules.toInt() : null,
      ongoingModules: rawOngoing is num ? rawOngoing.toInt() : null,
      overallPercent:
          rawPct is num ? rawPct.toDouble().clamp(0, 100) : null,
    );
  }
}

class TrainingCertificate {
  final String id;
  final String title;
  final String courseTitle;
  final String status;
  final String? issuedAt;
  final String? expiresAt;
  final String? certificateNumber;
  final String? downloadUrl;
  final String? viewUrl;
  final String format;
  final String fileSize;
  final int? fileSizeBytes;

  const TrainingCertificate({
    required this.id,
    required this.title,
    this.courseTitle = '',
    required this.status,
    this.issuedAt,
    this.expiresAt,
    this.certificateNumber,
    this.downloadUrl,
    this.viewUrl,
    this.format = 'PDF',
    this.fileSize = '—',
    this.fileSizeBytes,
  });

  bool get isDownloadable =>
      (downloadUrl != null && downloadUrl!.trim().isNotEmpty) ||
      (viewUrl != null && viewUrl!.trim().isNotEmpty);

  Document toDocument() {
    final url = (downloadUrl != null && downloadUrl!.trim().isNotEmpty)
        ? downloadUrl!.trim()
        : viewUrl?.trim();
    return Document(
      id: 'cert_$id',
      title: title,
      type: 'Certification · $status',
      category: 'certifications',
      fileSize: fileSize,
      format: format,
      date: issuedAt ?? '2026',
      version: certificateNumber ?? '1.0',
      description: courseTitle,
      productId: null,
      pages: 1,
      language: 'EN',
      isDownloaded: false,
      downloadUrl: url,
      fileName: 'certificate_$id.${format.toLowerCase()}',
      fileSizeBytes: fileSizeBytes,
    );
  }

  factory TrainingCertificate.fromJson(Map<String, dynamic> json) {
    final rawBytes = json['file_size_bytes'] ?? json['size_bytes'];
    final int? parsedBytes = rawBytes is num ? rawBytes.toInt() : null;
    final String sizeText;
    if (parsedBytes != null && parsedBytes > 0) {
      sizeText = parsedBytes >= 1048576
          ? '${(parsedBytes / 1048576).toStringAsFixed(1)} MB'
          : '${(parsedBytes / 1024).toStringAsFixed(0)} KB';
    } else {
      sizeText = json['file_size']?.toString() ?? '—';
    }

    return TrainingCertificate(
      id: (json['id'] ?? '').toString(),
      title: (json['title'] ?? json['name'] ?? '').toString(),
      courseTitle:
          (json['course_title'] ?? json['module_title'] ?? '').toString(),
      status: (json['status'] ?? 'Issued').toString(),
      issuedAt: (json['issued_at'] ?? json['date'])?.toString(),
      expiresAt: json['expires_at']?.toString(),
      certificateNumber:
          (json['certificate_number'] ?? json['code'])?.toString(),
      downloadUrl: (json['download_url'] ?? json['url'])?.toString(),
      viewUrl: (json['view_url'] ?? json['preview_url'])?.toString(),
      format: (json['format'] ?? 'PDF').toString().toUpperCase(),
      fileSize: sizeText,
      fileSizeBytes: parsedBytes,
    );
  }
}
