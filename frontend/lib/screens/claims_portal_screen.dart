import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../components/claims_widgets.dart';
import '../components/portal_summary_widgets.dart';
import '../core/utils/ui_feedback.dart';
import '../models/app_role.dart';
import '../models/claim.dart';
import '../repositories/claims_repository.dart';
import '../services/claim_attachment_service.dart';
import '../services/document_download_service.dart';
import '../state/app_state.dart';
import '../theme/colors.dart';
import '../theme/typography.dart';
import 'claim_detail_screen.dart';
import 'claim_registration_screen.dart';

class ClaimsPortalScreen extends StatefulWidget {
  final ClaimsRepository? repository;
  final ClaimAttachmentPicker? attachmentPicker;
  final DocumentDownloadService? downloadService;
  final int initialTabIndex;

  const ClaimsPortalScreen({
    super.key,
    this.repository,
    this.attachmentPicker,
    this.downloadService,
    this.initialTabIndex = 0,
  });

  @override
  State<ClaimsPortalScreen> createState() => _ClaimsPortalScreenState();
}

class _ClaimsPortalScreenState extends State<ClaimsPortalScreen>
    with SingleTickerProviderStateMixin {
  late final ClaimsRepository _repo = widget.repository ?? ClaimsRepository();
  late final TabController _tabController;

  bool _loading = false;
  bool _hasLoaded = false;
  bool _integrationPending = false;
  String? _errorMessage;
  String? _loadedUserId;
  List<Claim> _claims = [];
  ClaimConfig? _config;

  ClaimStatus? _dashboardStatusFilter;
  ClaimStatus? _historyStatusFilter;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(
      length: 2,
      vsync: this,
      initialIndex: widget.initialTabIndex.clamp(0, 1),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final state = context.watch<AppState>();
    if (state.isRoleLoading) return;

    final uid = state.session?.userId;
    final isDemo =
        state.session?.accessToken?.startsWith('demo_mode_') == true;
    final isEligibleRole = state.role == AppRole.dealer ||
        state.role == AppRole.distributor ||
        state.role == AppRole.oemPartner ||
        state.role == AppRole.admin;
    if (state.loggedIn && !isDemo && isEligibleRole) {
      if (!_hasLoaded || _loadedUserId != uid) {
        _hasLoaded = true;
        _loadedUserId = uid;
        _loadClaims(uid);
      }
    } else if (_hasLoaded) {
      _hasLoaded = false;
      _loadedUserId = null;
      _claims = [];
      _errorMessage = null;
    }
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  Future<void> _loadClaims(String? currentUserId) async {
    setState(() {
      _loading = true;
      _integrationPending = false;
      _errorMessage = null;
    });

    try {
      final res = await _repo.getClaims(currentUserId: currentUserId);
      if (!mounted) return;
      setState(() {
        _claims = res.claims;
        _config = res.config;
        _integrationPending = res.isIntegrationPending;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _errorMessage = CamsoFeedback.sanitizeError(e);
        _loading = false;
      });
    }
  }

  Future<void> _openRegistration(AppState state) async {
    final created = await Navigator.push<Claim>(
      context,
      MaterialPageRoute(
        builder: (_) => ClaimRegistrationScreen(
          repository: _repo,
          attachmentPicker: widget.attachmentPicker,
          config: _config,
        ),
      ),
    );
    if (created != null && mounted) {
      await _loadClaims(state.session?.userId);
    }
  }

  void _openClaimDetail(Claim claim, AppState state) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => ClaimDetailScreen(
          claim: claim,
          repository: _repo,
          downloadService: widget.downloadService,
        ),
      ),
    ).then((_) {
      if (mounted && state.loggedIn) {
        _loadClaims(state.session?.userId);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final isRoleLoading = state.isRoleLoading;
    final isDemo =
        state.session?.accessToken?.startsWith('demo_mode_') == true;
    final eligible = state.loggedIn &&
        !isDemo &&
        (state.role == AppRole.dealer ||
            state.role == AppRole.distributor ||
            state.role == AppRole.oemPartner ||
            state.role == AppRole.admin);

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
                          'CLAIMS PORTAL',
                          style: AppTypography.heading(
                            24,
                            color: Colors.white,
                            weight: FontWeight.w800,
                          ).copyWith(letterSpacing: 1.2),
                        ),
                      ),
                      if (!isRoleLoading && eligible)
                        IconButton(
                          tooltip: 'Refresh claims',
                          onPressed: _loading
                              ? null
                              : () => _loadClaims(state.session?.userId),
                          icon: const Icon(Icons.refresh, color: Colors.white),
                        ),
                    ],
                  ),
                  Padding(
                    padding: EdgeInsets.only(
                      left: Navigator.of(context).canPop() ? 34 : 0,
                    ),
                    child: Text(
                      'Submit, track & communicate on warranty and product claims',
                      style: AppTypography.body(
                        11.5,
                        color: Colors.white.withValues(alpha: 0.78),
                      ),
                    ),
                  ),
                  if (!isRoleLoading && eligible) ...[
                    const SizedBox(height: 10),
                    TabBar(
                      controller: _tabController,
                      indicatorColor: AppColors.orange,
                      indicatorWeight: 3,
                      labelColor: Colors.white,
                      unselectedLabelColor:
                          Colors.white.withValues(alpha: 0.68),
                      labelStyle: AppTypography.heading(15, color: Colors.white),
                      tabs: const [
                        Tab(text: 'DASHBOARD'),
                        Tab(text: 'HISTORY'),
                      ],
                    ),
                  ],
                ],
              ),
            ),

            if (isRoleLoading || !eligible)
              Container(height: 2, color: AppColors.orange),

            Expanded(
              child: isRoleLoading
                  ? const PortalRoleLoadingView()
                  : !eligible
                      ? _buildSignInRequiredView(context)
                      : TabBarView(
                          controller: _tabController,
                          children: [
                            _buildDashboardTab(state),
                            _buildHistoryTab(state),
                          ],
                        ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSignInRequiredView(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Container(
          padding: const EdgeInsets.all(22),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: AppColors.border),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.lock_outline, color: AppColors.blue, size: 42),
              const SizedBox(height: 12),
              Text(
                'Sign In Required',
                style: AppTypography.heading(20, color: AppColors.blue),
              ),
              const SizedBox(height: 6),
              Text(
                'Sign in with an approved CAMSO partner or dealer account to submit and track your product claims.',
                textAlign: TextAlign.center,
                style: AppTypography.body(12.5, color: AppColors.textSubtle),
              ),
              const SizedBox(height: 16),
              ElevatedButton(
                onPressed: () => Navigator.pushNamed(context, '/login'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.blue,
                  foregroundColor: Colors.white,
                ),
                child: const Text('Go to Sign In'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildDashboardTab(AppState state) {
    if (_loading) {
      return const Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            CircularProgressIndicator(color: AppColors.blue),
            SizedBox(height: 12),
            Text('Loading your claims...'),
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
              ElevatedButton.icon(
                onPressed: () => _loadClaims(state.session?.userId),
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
      );
    }

    final activeClaims = _claims.where((c) => !c.status.isHistorical).toList();
    final filtered = _dashboardStatusFilter == null
        ? activeClaims
        : activeClaims.where((c) => c.status == _dashboardStatusFilter).toList();

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
          child: SizedBox(
            width: double.infinity,
            height: 46,
            child: ElevatedButton.icon(
              onPressed: () => _openRegistration(state),
              icon: const Icon(Icons.add_circle_outline, size: 18),
              label: const Text('REGISTER NEW CLAIM'),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.orange,
                foregroundColor: Colors.white,
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
            ),
          ),
        ),

        if (activeClaims.isNotEmpty)
          Container(
            width: double.infinity,
            color: Colors.white,
            padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 16),
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  _statusFilterChip(
                    'All Active',
                    null,
                    _dashboardStatusFilter,
                    (s) => setState(() => _dashboardStatusFilter = s),
                  ),
                  _statusFilterChip(
                    'Submitted',
                    ClaimStatus.submitted,
                    _dashboardStatusFilter,
                    (s) => setState(() => _dashboardStatusFilter = s),
                  ),
                  _statusFilterChip(
                    'Under Review',
                    ClaimStatus.underReview,
                    _dashboardStatusFilter,
                    (s) => setState(() => _dashboardStatusFilter = s),
                  ),
                  _statusFilterChip(
                    'Info Requested',
                    ClaimStatus.informationRequested,
                    _dashboardStatusFilter,
                    (s) => setState(() => _dashboardStatusFilter = s),
                  ),
                ],
              ),
            ),
          ),

        Expanded(
          child: filtered.isEmpty
              ? _buildEmptyClaimsState(
                  isHistory: false,
                  onRefresh: () => _loadClaims(state.session?.userId),
                )
              : ListView(
                  padding: const EdgeInsets.all(16),
                  children: filtered
                      .map(
                        (claim) => ClaimSummaryCard(
                          claim: claim,
                          onTap: () => _openClaimDetail(claim, state),
                        ),
                      )
                      .toList(),
                ),
        ),
      ],
    );
  }

  Widget _buildHistoryTab(AppState state) {
    if (_loading) {
      return const Center(
        child: CircularProgressIndicator(color: AppColors.blue),
      );
    }

    final historyClaims = _claims
        .where((c) => c.status.isHistorical)
        .toList();
    final filtered = _historyStatusFilter == null
        ? historyClaims
        : historyClaims
            .where((c) => c.status == _historyStatusFilter)
            .toList();

    return Column(
      children: [
        if (historyClaims.isNotEmpty)
          Container(
            width: double.infinity,
            color: Colors.white,
            padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 16),
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  _statusFilterChip(
                    'All History',
                    null,
                    _historyStatusFilter,
                    (s) => setState(() => _historyStatusFilter = s),
                  ),
                  _statusFilterChip(
                    'Resolved',
                    ClaimStatus.resolved,
                    _historyStatusFilter,
                    (s) => setState(() => _historyStatusFilter = s),
                  ),
                  _statusFilterChip(
                    'Approved',
                    ClaimStatus.approved,
                    _historyStatusFilter,
                    (s) => setState(() => _historyStatusFilter = s),
                  ),
                  _statusFilterChip(
                    'Rejected',
                    ClaimStatus.rejected,
                    _historyStatusFilter,
                    (s) => setState(() => _historyStatusFilter = s),
                  ),
                ],
              ),
            ),
          ),

        Expanded(
          child: filtered.isEmpty
              ? _buildEmptyClaimsState(
                  isHistory: true,
                  onRefresh: () => _loadClaims(state.session?.userId),
                )
              : ListView(
                  padding: const EdgeInsets.all(16),
                  children: filtered
                      .map(
                        (claim) => ClaimSummaryCard(
                          claim: claim,
                          showOutcome: true,
                          onTap: () => _openClaimDetail(claim, state),
                        ),
                      )
                      .toList(),
                ),
        ),
      ],
    );
  }

  Widget _statusFilterChip(
    String label,
    ClaimStatus? status,
    ClaimStatus? current,
    ValueChanged<ClaimStatus?> onSelected,
  ) {
    final selected = current == status;
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: GestureDetector(
        onTap: () => onSelected(status),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
          decoration: BoxDecoration(
            color: selected ? AppColors.blue : Colors.white,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: selected ? AppColors.blue : AppColors.border,
            ),
          ),
          child: Text(
            label,
            style: AppTypography.body(
              11.5,
              color: selected ? Colors.white : const Color(0xFF555555),
              weight: FontWeight.w600,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildEmptyClaimsState({
    required bool isHistory,
    required VoidCallback onRefresh,
  }) {
    final title = _integrationPending
        ? 'Claims Portal awaiting backend integration'
        : (isHistory ? 'No past claim history found' : 'No active claims found');
    final subtitle = _integrationPending
        ? 'The Claims endpoint (/api/v1/claims) is not yet available. Submitted claims, status updates, and claim threads will appear here once connected.'
        : (isHistory
            ? 'Resolved, approved, and rejected claims will appear in your claims history.'
            : 'Submit a new product claim to start tracking its inspection and resolution.');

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
                Icons.assignment_outlined,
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
              onPressed: onRefresh,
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
