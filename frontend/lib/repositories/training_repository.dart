import '../core/api/api_client.dart';
import '../models/training.dart';

class TrainingException implements Exception {
  final String message;
  final int statusCode;
  final bool isNetworkError;
  final bool isIntegrationPending;

  const TrainingException(
    this.message, {
    this.statusCode = 500,
    this.isNetworkError = false,
    this.isIntegrationPending = false,
  });

  @override
  String toString() => message;
}

class TrainingDashboardResult {
  final List<TrainingModule> modules;
  final TrainingOverallProgress? progress;
  final bool isIntegrationPending;
  final String? message;

  const TrainingDashboardResult({
    required this.modules,
    this.progress,
    this.isIntegrationPending = false,
    this.message,
  });
}

class TrainingCertificatesResult {
  final List<TrainingCertificate> certificates;
  final bool isIntegrationPending;
  final String? message;

  const TrainingCertificatesResult({
    required this.certificates,
    this.isIntegrationPending = false,
    this.message,
  });
}

class TrainingLessonCompletionResult {
  final bool isCompleted;
  final TrainingModuleStatus? moduleStatus;
  final int? completedLessonsCount;
  final int? totalLessonsCount;
  final double? progressPercent;

  const TrainingLessonCompletionResult({
    required this.isCompleted,
    this.moduleStatus,
    this.completedLessonsCount,
    this.totalLessonsCount,
    this.progressPercent,
  });
}

/// Training Centre Data Access Repository.
///
/// Consumes `/api/v1/training/*` (and optional CMS `/api/v1/content/training-centre`)
/// without fabricating modules, lessons, scores, progress, or certificates.
class TrainingRepository {
  final ApiClient _apiClient;

  TrainingRepository({ApiClient? apiClient})
      : _apiClient = apiClient ?? ApiClient();

  Future<TrainingDashboardResult> getTrainingDashboard() async {
    final res = await _apiClient.get('/training/modules');
    if (res.isSuccess) {
      return _parseDashboardData(res.data);
    }

    if (res.statusCode == 404 || res.statusCode == 501) {
      return const TrainingDashboardResult(
        modules: [],
        isIntegrationPending: true,
        message:
            'Training Centre endpoint (/api/v1/training/modules) is unavailable.',
      );
    }

    if (res.statusCode == 401 || res.statusCode == 403) {
      throw TrainingException(
        res.errorMessage ??
            'Access restricted. Sign in with an approved partner or employee account.',
        statusCode: res.statusCode,
      );
    }

    if (res.statusCode == 0 || res.statusCode == 408) {
      throw TrainingException(
        res.errorMessage ?? 'Network connection failed. Could not load modules.',
        statusCode: res.statusCode,
        isNetworkError: true,
      );
    }

    throw TrainingException(
      res.errorMessage ?? 'Failed to load Training Centre (${res.statusCode}).',
      statusCode: res.statusCode,
    );
  }

  Future<TrainingModule?> getModuleDetail(String moduleId) async {
    final res = await _apiClient.get('/training/modules/$moduleId');
    if (res.isSuccess && res.data is Map) {
      final map = Map<String, dynamic>.from(res.data as Map);
      final target = map['module'] is Map
          ? Map<String, dynamic>.from(map['module'] as Map)
          : map;
      final parsed = TrainingModule.fromJson(target);
      if (parsed.title.isEmpty && parsed.lessons.isEmpty) {
        return null;
      }
      return parsed;
    }
    if (res.statusCode == 404 || res.statusCode == 501) {
      return null;
    }
    if (res.statusCode == 0 || res.statusCode == 408) {
      throw TrainingException(
        res.errorMessage ?? 'Network connection failed while loading module.',
        statusCode: res.statusCode,
        isNetworkError: true,
      );
    }
    throw TrainingException(
      res.errorMessage ?? 'Failed to load module details (${res.statusCode}).',
      statusCode: res.statusCode,
    );
  }

  Future<String?> getLessonVideoUrl(String lessonId) async {
    final res = await _apiClient.get('/training/lessons/$lessonId/video');
    if (res.isSuccess && res.data is Map) {
      final map = res.data as Map;
      final url = (map['video_url'] ?? map['url'])?.toString().trim();
      if (url != null && url.isNotEmpty) {
        return ApiClient.resolveUrl(url);
      }
    }
    return null;
  }

  Future<TrainingLessonCompletionResult> markLessonComplete({
    required String moduleId,
    required String lessonId,
    int revision = 1,
    int? videoPositionSeconds,
  }) async {
    final res = await _apiClient.post(
      '/training/lessons/$lessonId/complete',
      body: {
        'module_id': moduleId,
        'revision': revision,
        if (videoPositionSeconds != null)
          'position_seconds': videoPositionSeconds,
      },
    );

    if (res.isSuccess) {
      final data =
          res.data is Map ? Map<String, dynamic>.from(res.data as Map) : {};
      final rawCompleted =
          data['completed_lessons_count'] ?? data['completed_lessons'];
      final rawTotal =
          data['total_lessons_count'] ?? data['total_lessons'];
      final rawPct = data['progress_percent'] ?? data['progress'];
      return TrainingLessonCompletionResult(
        isCompleted: data['is_completed'] != false,
        moduleStatus: data['module_status'] != null
            ? TrainingModuleStatus.fromString(data['module_status']?.toString())
            : null,
        completedLessonsCount:
            rawCompleted is num ? rawCompleted.toInt() : null,
        totalLessonsCount: rawTotal is num ? rawTotal.toInt() : null,
        progressPercent: rawPct is num ? rawPct.toDouble().clamp(0, 100) : null,
      );
    }

    if (res.statusCode == 404 || res.statusCode == 501) {
      throw const TrainingException(
        'Lesson completion sync (/api/v1/training/lessons/:id/complete) is awaiting backend integration.',
        statusCode: 501,
        isIntegrationPending: true,
      );
    }

    if (res.statusCode == 0 || res.statusCode == 408) {
      throw TrainingException(
        res.errorMessage ?? 'Network error while saving lesson completion.',
        statusCode: res.statusCode,
        isNetworkError: true,
      );
    }

    throw TrainingException(
      res.errorMessage ?? 'Unable to mark lesson complete (${res.statusCode}).',
      statusCode: res.statusCode,
    );
  }

  Future<void> saveVideoProgress({
    required String moduleId,
    required String lessonId,
    required int positionSeconds,
    int revision = 1,
    int? durationSeconds,
  }) async {
    try {
      await _apiClient.post(
        '/training/lessons/$lessonId/progress',
        body: {
          'module_id': moduleId,
          'revision': revision,
          'position_seconds': positionSeconds,
          if (durationSeconds != null) 'duration_seconds': durationSeconds,
        },
      );
    } catch (_) {
      // Best-effort video timestamp sync; playback continues uninterrupted.
    }
  }

  Future<TrainingSubmissionResult> submitQuiz({
    required String quizId,
    required Map<String, dynamic> answers,
    int revision = 1,
    String? idempotencyKey,
  }) async {
    final res = await _apiClient.post(
      '/training/quizzes/$quizId/submit',
      headers: {
        if (idempotencyKey != null && idempotencyKey.isNotEmpty)
          'Idempotency-Key': idempotencyKey,
      },
      body: {'revision': revision, 'answers': answers},
    );

    if (res.isSuccess) {
      final map = res.data is Map
          ? Map<String, dynamic>.from(res.data as Map)
          : <String, dynamic>{};
      return TrainingSubmissionResult.fromJson(map);
    }

    if (res.statusCode == 404 || res.statusCode == 501) {
      throw const TrainingException(
        'Quiz evaluation endpoint (/api/v1/training/quizzes/:id/submit) is awaiting backend integration.',
        statusCode: 501,
        isIntegrationPending: true,
      );
    }

    if (res.statusCode == 0 || res.statusCode == 408) {
      throw TrainingException(
        res.errorMessage ?? 'Network connection failed while submitting quiz.',
        statusCode: res.statusCode,
        isNetworkError: true,
      );
    }

    throw TrainingException(
      res.errorMessage ?? 'Failed to submit quiz (${res.statusCode}).',
      statusCode: res.statusCode,
    );
  }

  Future<TrainingSubmissionResult> submitAssessment({
    required String assessmentId,
    required Map<String, dynamic> answers,
    int revision = 1,
    String? idempotencyKey,
  }) async {
    final res = await _apiClient.post(
      '/training/modules/$assessmentId/assess',
      headers: {
        if (idempotencyKey != null && idempotencyKey.isNotEmpty)
          'Idempotency-Key': idempotencyKey,
      },
      body: {'revision': revision, 'answers': answers},
    );

    if (res.isSuccess) {
      final map = res.data is Map
          ? Map<String, dynamic>.from(res.data as Map)
          : <String, dynamic>{};
      return TrainingSubmissionResult.fromJson(map);
    }

    if (res.statusCode == 404 || res.statusCode == 501) {
      throw const TrainingException(
        'Assessment submission endpoint (/api/v1/training/assessments/:id/submit) is awaiting backend integration.',
        statusCode: 501,
        isIntegrationPending: true,
      );
    }

    if (res.statusCode == 0 || res.statusCode == 408) {
      throw TrainingException(
        res.errorMessage ??
            'Network connection failed while submitting assessment.',
        statusCode: res.statusCode,
        isNetworkError: true,
      );
    }

    throw TrainingException(
      res.errorMessage ?? 'Failed to submit assessment (${res.statusCode}).',
      statusCode: res.statusCode,
    );
  }

  Future<TrainingCertificatesResult> getCertificates() async {
    final res = await _apiClient.get('/training/certificates');
    if (res.isSuccess) {
      final List<dynamic> list;
      if (res.data is List) {
        list = res.data as List;
      } else if (res.data is Map) {
        final candidate = (res.data as Map)['certificates'] ??
            (res.data as Map)['items'] ??
            (res.data as Map)['data'];
        list = candidate is List ? candidate : const [];
      } else {
        list = const [];
      }
      final certs = list
          .whereType<Map>()
          .map((m) => TrainingCertificate.fromJson(Map<String, dynamic>.from(m)))
          .where((c) => c.title.isNotEmpty)
          .toList();
      return TrainingCertificatesResult(certificates: certs);
    }

    if (res.statusCode == 404 || res.statusCode == 501) {
      return const TrainingCertificatesResult(
        certificates: [],
        isIntegrationPending: true,
        message:
            'Certifications endpoint (/api/v1/training/certificates) is awaiting backend integration.',
      );
    }

    if (res.statusCode == 0 || res.statusCode == 408) {
      throw TrainingException(
        res.errorMessage ?? 'Network error while loading certificates.',
        statusCode: res.statusCode,
        isNetworkError: true,
      );
    }

    throw TrainingException(
      res.errorMessage ?? 'Failed to load certificates (${res.statusCode}).',
      statusCode: res.statusCode,
    );
  }

  Future<String> resolveCertificateDownloadUrl(
    TrainingCertificate certificate,
  ) async {
    final res = await _apiClient.get(
      '/training/certificates/${certificate.id}/download',
    );
    if (res.isSuccess) {
      if (res.data is Map) {
        final map = res.data as Map;
        final url = (map['download_url'] ?? map['url'])?.toString().trim();
        if (url != null && url.isNotEmpty) return url;
      }
      if (certificate.isDownloadable) {
        return (certificate.downloadUrl?.trim().isNotEmpty == true)
            ? certificate.downloadUrl!.trim()
            : certificate.viewUrl!.trim();
      }
    }

    if ((res.statusCode == 404 || res.statusCode == 501) &&
        certificate.isDownloadable) {
      final fallback = (certificate.downloadUrl?.trim().isNotEmpty == true)
          ? certificate.downloadUrl!.trim()
          : certificate.viewUrl!.trim();
      return fallback;
    }

    if (res.statusCode == 0 || res.statusCode == 408) {
      throw const TrainingException(
        'Network error while resolving certificate file.',
        statusCode: 0,
        isNetworkError: true,
      );
    }

    throw TrainingException(
      res.errorMessage ?? 'Certificate file is currently unavailable.',
      statusCode: res.statusCode,
    );
  }

  TrainingDashboardResult _parseDashboardData(dynamic raw) {
    List<dynamic> rawModules = const [];
    TrainingOverallProgress? progress;

    if (raw is List) {
      rawModules = raw;
    } else if (raw is Map) {
      final map = Map<String, dynamic>.from(raw);
      final candidate = map['modules'] ?? map['courses'] ?? map['items'];
      if (candidate is List) {
        rawModules = candidate;
      }
      final rawProgress = map['progress'] ?? map['summary'];
      if (rawProgress is Map) {
        progress = TrainingOverallProgress.fromJson(
          Map<String, dynamic>.from(rawProgress),
        );
      }
    }

    final modules = rawModules
        .whereType<Map>()
        .map((m) => TrainingModule.fromJson(Map<String, dynamic>.from(m)))
        .where((m) => m.title.isNotEmpty)
        .toList();

    return TrainingDashboardResult(
      modules: modules,
      progress: progress,
    );
  }
}
