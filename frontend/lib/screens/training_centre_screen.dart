import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../components/training_question_widgets.dart';
import '../core/utils/ui_feedback.dart';
import '../models/training.dart';
import '../repositories/training_repository.dart';
import '../services/document_download_service.dart';
import '../state/app_state.dart';
import '../theme/colors.dart';
import '../theme/typography.dart';
import 'certifications_screen.dart';
import 'training_module_detail_screen.dart';
import 'video_player_screen.dart';

enum _ModuleFilter {
  all('All Modules'),
  ongoing('Ongoing'),
  completed('Completed');

  final String label;
  const _ModuleFilter(this.label);
}

class TrainingCentreScreen extends StatefulWidget {
  final TrainingRepository? repository;
  final DocumentDownloadService? downloadService;
  final VideoSessionFactory? videoSessionFactory;
  final int initialTabIndex;

  const TrainingCentreScreen({
    super.key,
    this.repository,
    this.downloadService,
    this.videoSessionFactory,
    this.initialTabIndex = 0,
  });

  @override
  State<TrainingCentreScreen> createState() => _TrainingCentreScreenState();
}

class _TrainingCentreScreenState extends State<TrainingCentreScreen>
    with SingleTickerProviderStateMixin {
  late final TrainingRepository _repo =
      widget.repository ?? TrainingRepository();
  late final TabController _tabController;

  bool _loading = true;
  bool _integrationPending = false;
  String? _errorMessage;
  List<TrainingModule> _modules = [];
  TrainingOverallProgress? _overallProgress;
  _ModuleFilter _filter = _ModuleFilter.all;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(
      length: 2,
      vsync: this,
      initialIndex: widget.initialTabIndex.clamp(0, 1),
    );
    _loadDashboard();
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  Future<void> _loadDashboard() async {
    final state = context.read<AppState>();
    final isDemo =
        state.session?.accessToken?.startsWith('demo_mode_') == true;
    if (isDemo) {
      setState(() {
        _loading = false;
        _integrationPending = false;
        _errorMessage =
            'Sign in with a CAMSO partner or employee account to access training modules and certifications.';
      });
      return;
    }

    setState(() {
      _loading = true;
      _integrationPending = false;
      _errorMessage = null;
    });

    try {
      final res = await _repo.getTrainingDashboard();
      if (!mounted) return;
      setState(() {
        _modules = res.modules;
        _overallProgress = res.progress;
        _integrationPending = res.isIntegrationPending;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      final lower = e.toString().toLowerCase();
      setState(() {
        _errorMessage = (lower.contains('401') ||
                lower.contains('403') ||
                lower.contains('access token') ||
                lower.contains('unauthorized'))
            ? 'Sign in with a CAMSO partner or employee account to access training modules and certifications.'
            : CamsoFeedback.sanitizeError(e);
        _loading = false;
      });
    }
  }

  List<TrainingModule> _filteredModules() {
    switch (_filter) {
      case _ModuleFilter.all:
        return _modules;
      case _ModuleFilter.ongoing:
        return _modules
            .where((m) => m.status == TrainingModuleStatus.inProgress)
            .toList();
      case _ModuleFilter.completed:
        return _modules
            .where((m) => m.status == TrainingModuleStatus.completed)
            .toList();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.bg,
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            // Header
            Container(
              width: double.infinity,
              color: AppColors.blue,
              padding: const EdgeInsets.fromLTRB(16, 10, 20, 10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      if (Navigator.of(context).canPop()) ...[
                        IconButton(
                          tooltip: 'Back',
                          onPressed: () => Navigator.of(context).pop(),
                          padding: EdgeInsets.zero,
                          constraints: const BoxConstraints(),
                          icon:
                              const Icon(Icons.arrow_back, color: Colors.white),
                        ),
                        const SizedBox(width: 10),
                      ],
                      Expanded(
                        child: Text(
                          'TRAINING CENTRE',
                          style: AppTypography.heading(
                            24,
                            color: Colors.white,
                            weight: FontWeight.w800,
                          ).copyWith(letterSpacing: 1.2),
                        ),
                      ),
                      IconButton(
                        tooltip: 'Refresh training centre',
                        onPressed: _loading ? null : _loadDashboard,
                        icon: const Icon(Icons.refresh, color: Colors.white),
                      ),
                    ],
                  ),
                  Padding(
                    padding: EdgeInsets.only(
                      left: Navigator.of(context).canPop() ? 34 : 0,
                    ),
                    child: Text(
                      'Product modules, video lessons, quizzes, assessments & certifications',
                      style: AppTypography.body(
                        11.5,
                        color: Colors.white.withValues(alpha: 0.78),
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  TabBar(
                    controller: _tabController,
                    indicatorColor: AppColors.orange,
                    indicatorWeight: 3,
                    labelColor: Colors.white,
                    unselectedLabelColor: Colors.white.withValues(alpha: 0.68),
                    labelStyle: AppTypography.heading(
                      15,
                      color: Colors.white,
                    ),
                    tabs: const [
                      Tab(text: 'MODULES'),
                      Tab(text: 'CERTIFICATIONS'),
                    ],
                  ),
                ],
              ),
            ),

            Expanded(
              child: TabBarView(
                controller: _tabController,
                children: [
                  _buildModulesTab(),
                  CertificationsView(
                    repository: _repo,
                    downloadService: widget.downloadService,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildModulesTab() {
    if (_loading) {
      return const Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            CircularProgressIndicator(color: AppColors.blue),
            SizedBox(height: 12),
            Text('Loading training modules...'),
          ],
        ),
      );
    }

    if (_errorMessage != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.error_outline,
                  size: 46, color: AppColors.textSubtle),
              const SizedBox(height: 12),
              Text(
                _errorMessage!,
                textAlign: TextAlign.center,
                style: AppTypography.body(13, color: AppColors.textSubtle),
              ),
              const SizedBox(height: 16),
              if (_errorMessage!.toLowerCase().contains('sign in'))
                ElevatedButton.icon(
                  onPressed: () => Navigator.pushNamed(context, '/login'),
                  icon: const Icon(Icons.login, size: 16),
                  label: const Text('Sign In'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.blue,
                    foregroundColor: Colors.white,
                    elevation: 0,
                  ),
                )
              else
                ElevatedButton.icon(
                  onPressed: _loadDashboard,
                  icon: const Icon(Icons.refresh, size: 16),
                  label: const Text('Retry'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.blue,
                    foregroundColor: Colors.white,
                    elevation: 0,
                  ),
                ),
            ],
          ),
        ),
      );
    }

    final filtered = _filteredModules();

    return Column(
      children: [
        // Module status filter chips
        if (_modules.isNotEmpty)
          Container(
            width: double.infinity,
            color: Colors.white,
            padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 16),
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: _ModuleFilter.values.map((f) {
                  final selected = _filter == f;
                  return Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: GestureDetector(
                      onTap: () => setState(() => _filter = f),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 7,
                        ),
                        decoration: BoxDecoration(
                          color: selected ? AppColors.blue : Colors.white,
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(
                            color: selected ? AppColors.blue : AppColors.border,
                          ),
                        ),
                        child: Text(
                          f.label,
                          style: AppTypography.body(
                            11.5,
                            color: selected
                                ? Colors.white
                                : const Color(0xFF555555),
                            weight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ),
                  );
                }).toList(),
              ),
            ),
          ),

        if (_modules.isNotEmpty) Container(height: 1, color: AppColors.border),

        Expanded(
          child: filtered.isEmpty
              ? _buildEmptyModulesState()
              : ListView(
                  padding: const EdgeInsets.all(16),
                  children: [
                    if (_overallProgress != null &&
                        _overallProgress!.hasAnyData) ...[
                      _buildOverallProgressCard(_overallProgress!),
                      const SizedBox(height: 14),
                    ],
                    ...filtered.map(_buildModuleCard),
                  ],
                ),
        ),
      ],
    );
  }

  Widget _buildOverallProgressCard(TrainingOverallProgress progress) {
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
          Text(
            'YOUR TRAINING PROGRESS',
            style: AppTypography.heading(15, color: AppColors.navy),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 12,
            runSpacing: 8,
            children: [
              if (progress.completedModules != null)
                _statChip('Completed Modules', '${progress.completedModules}'),
              if (progress.ongoingModules != null)
                _statChip('Ongoing Modules', '${progress.ongoingModules}'),
              if (progress.completedLessons != null)
                _statChip('Completed Lessons', '${progress.completedLessons}'),
              if (progress.pendingLessons != null)
                _statChip('Pending Lessons', '${progress.pendingLessons}'),
            ],
          ),
          if (progress.overallPercent != null) ...[
            const SizedBox(height: 12),
            TrainingProgressBar(progressPercent: progress.overallPercent),
          ],
        ],
      ),
    );
  }

  Widget _statChip(String label, String value) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: AppColors.lightBlue,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            value,
            style: AppTypography.heading(16, color: AppColors.blue),
          ),
          const SizedBox(width: 6),
          Text(
            label,
            style: AppTypography.body(
              11,
              color: AppColors.textSubtle,
              weight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildModuleCard(TrainingModule module) {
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
          onTap: () {
            Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => TrainingModuleDetailScreen(
                  module: module,
                  repository: _repo,
                  videoSessionFactory: widget.videoSessionFactory,
                ),
              ),
            ).then((_) {
              if (mounted && _modules.isNotEmpty) {
                _loadDashboard();
              }
            });
          },
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    if (module.category.isNotEmpty)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.lightBlue,
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          module.category,
                          style: AppTypography.body(
                            10.5,
                            color: AppColors.blue,
                            weight: FontWeight.w700,
                          ),
                        ),
                      ),
                    if (module.durationLabel != null &&
                        module.durationLabel!.isNotEmpty)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xFFF3F4F6),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          module.durationLabel!,
                          style: AppTypography.body(
                            10.5,
                            color: AppColors.textSubtle,
                            weight: FontWeight.w600,
                          ),
                        ),
                      ),
                    TrainingStatusPill(status: module.status),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        module.title,
                        style: AppTypography.heading(19, color: AppColors.blue),
                      ),
                    ),
                    const Icon(Icons.chevron_right, color: AppColors.muted),
                  ],
                ),
                if (module.description.trim().isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text(
                    module.description,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: AppTypography.body(
                      12,
                      color: AppColors.textSubtle,
                    ),
                  ),
                ],
                const SizedBox(height: 12),
                TrainingProgressBar(
                  progressPercent: module.progressPercent,
                  completedLessons: module.completedLessonsCount,
                  totalLessons: module.totalLessonsCount,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildEmptyModulesState() {
    final title = _integrationPending
        ? 'Training Centre awaiting backend integration'
        : (_filter == _ModuleFilter.all
            ? 'No training modules available'
            : 'No ${_filter.label.toLowerCase()} training modules');
    final subtitle = _integrationPending
        ? 'The Training Centre endpoint (/api/v1/training/modules) is not yet available. Modules, video lessons, quizzes, and assessments will appear here once connected.'
        : (_filter == _ModuleFilter.all
            ? 'Training courses and certification tracks will appear here once published.'
            : 'Switch tabs or clear the filter to view all available modules.');

    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 60,
              height: 60,
              decoration: const BoxDecoration(
                color: AppColors.lightBlue,
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.school_outlined,
                size: 30,
                color: AppColors.blue,
              ),
            ),
            const SizedBox(height: 14),
            Text(
              title,
              textAlign: TextAlign.center,
              style: AppTypography.body(
                14,
                color: AppColors.text,
                weight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              subtitle,
              textAlign: TextAlign.center,
              style: AppTypography.body(12, color: AppColors.muted),
            ),
            const SizedBox(height: 16),
            OutlinedButton.icon(
              onPressed: _loadDashboard,
              icon: const Icon(Icons.refresh, size: 16),
              label: const Text('Refresh'),
              style: OutlinedButton.styleFrom(
                foregroundColor: AppColors.blue,
                side: const BorderSide(color: AppColors.border),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
