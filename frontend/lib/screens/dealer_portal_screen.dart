import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../components/portal_summary_widgets.dart';
import '../core/utils/ui_feedback.dart';
import '../models/app_role.dart';
import '../models/document.dart';
import '../state/app_state.dart';
import '../theme/colors.dart';
import '../theme/typography.dart';
import 'contact_support_screen.dart';
import 'claims_portal_screen.dart';
import 'dealer_stock_report_screen.dart';
import 'dealer_support_screen.dart';
import 'support_screen.dart';

/// Authorized Dealer Portal Screen.
///
/// Implements Dealer dashboard summaries, promotions, territory/organization
/// context, open claims summary, dealer-only documents, and dealer operations.
class DealerPortalScreen extends StatefulWidget {
  const DealerPortalScreen({super.key});

  @override
  State<DealerPortalScreen> createState() => _DealerPortalScreenState();
}

class _DealerPortalScreenState extends State<DealerPortalScreen> {
  Map<String, dynamic>? _portalData;
  Map<String, dynamic>? _organization;
  List<Document> _portalDocuments = [];
  bool _isLoading = false;
  String? _errorMessage;
  bool _hasLoaded = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final state = context.watch<AppState>();
    if (state.isRoleLoading) return;
    final isAuthorized =
        state.role == AppRole.dealer || state.role == AppRole.admin;
    if (isAuthorized && !_hasLoaded && !_isLoading) {
      _hasLoaded = true;
      _loadDealerData();
    } else if (!isAuthorized && _hasLoaded) {
      _hasLoaded = false;
      _portalData = null;
      _organization = null;
      _portalDocuments = [];
      _errorMessage = null;
    }
  }

  Future<void> _loadDealerData() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final repo = context.read<AppState>().contentRepository;
      final portal = await repo.getDealerPortal();
      Map<String, dynamic>? org;
      List<Document> docs = [];
      try {
        org = await repo.getBusinessOrganization();
      } catch (_) {}
      try {
        docs = await repo.getDealerDocuments(roleOnly: true);
      } catch (_) {}

      if (mounted) {
        setState(() {
          _portalData = portal;
          _organization = org;
          _portalDocuments = docs;
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _errorMessage = CamsoFeedback.sanitizeError(e);
          _isLoading = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final isRoleLoading = state.isRoleLoading;
    final isAuthorized =
        state.role == AppRole.dealer || state.role == AppRole.admin;

    return Scaffold(
      backgroundColor: AppColors.bg,
      appBar: AppBar(
        backgroundColor: AppColors.blue,
        foregroundColor: Colors.white,
        title: Text(
          'AUTHORIZED DEALER PORTAL',
          style: AppTypography.heading(20, color: Colors.white),
        ),
        actions: [
          if (!isRoleLoading && isAuthorized)
            IconButton(
              tooltip: 'Refresh portal',
              onPressed: _isLoading ? null : _loadDealerData,
              icon: const Icon(Icons.refresh, color: Colors.white),
            ),
        ],
      ),
      body: isRoleLoading
          ? const PortalRoleLoadingView()
          : !isAuthorized
              ? _buildUnauthorizedView(context)
              : _isLoading
                  ? const Center(
                      child: CircularProgressIndicator(color: AppColors.blue),
                    )
                  : _errorMessage != null
                      ? _buildErrorView()
                      : _buildAuthorizedContent(context, state),
    );
  }

  Widget _buildErrorView() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.error_outline,
                size: 48, color: AppColors.textSubtle),
            const SizedBox(height: 12),
            Text(
              _errorMessage!,
              textAlign: TextAlign.center,
              style: AppTypography.body(14, color: AppColors.textSubtle),
            ),
            const SizedBox(height: 16),
            ElevatedButton(
              onPressed: _loadDealerData,
              style: ElevatedButton.styleFrom(backgroundColor: AppColors.blue),
              child: const Text('Retry', style: TextStyle(color: Colors.white)),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildUnauthorizedView(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.all(20),
              decoration: const BoxDecoration(
                color: Color(0xFFFEE2E2),
                shape: BoxShape.circle,
              ),
              child: const Icon(Icons.lock_outline,
                  size: 44, color: Color(0xFFEF4444)),
            ),
            const SizedBox(height: 18),
            Text(
              'Dealer Authorization Required',
              style: AppTypography.heading(18),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 8),
            Text(
              'This portal requires an approved Authorized Dealer account. Switch role or sign in with your dealer credentials.',
              style: AppTypography.body(13, color: AppColors.textSubtle),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 20),
            ElevatedButton(
              onPressed: () => Navigator.pushNamed(context, '/login'),
              style: ElevatedButton.styleFrom(backgroundColor: AppColors.blue),
              child: const Text('Sign in as Dealer',
                  style: TextStyle(color: Colors.white)),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildAuthorizedContent(BuildContext context, AppState state) {
    final orgName = _organization?['name']?.toString().trim().isNotEmpty == true
        ? _organization!['name'].toString()
        : (state.organizationName?.trim().isNotEmpty == true
            ? state.organizationName!
            : 'Authorized Dealership');
    final orgCode = _organization?['code']?.toString().trim();
    final orgStatus = _organization?['status']?.toString().trim();
    final orgCity = _organization?['city']?.toString().trim() ?? '';
    final orgCountry = _organization?['country']?.toString().trim() ?? '';
    final locationText =
        [orgCity, orgCountry].where((s) => s.isNotEmpty).join(', ');
    final territory =
        (_portalData?['territory'] ?? _organization?['territory'])
            ?.toString()
            .trim();

    final features = (_portalData?['authorized_features'] as List?)
            ?.map((e) => e.toString().replaceAll('_', ' ').toUpperCase())
            .toList() ??
        const <String>[];

    // Strict dealer document isolation (never show distributor/employee/oem/admin docs)
    final mergedDealerDocs = <String, Document>{
      for (final d in state.getVisibleDocuments())
        if (d.accessLevel == DocumentAccessLevel.dealer) d.id: d,
      for (final d in _portalDocuments)
        if (d.accessLevel == DocumentAccessLevel.dealer) d.id: d,
    };
    final dealerDocs = mergedDealerDocs.values.toList();

    final promoNotifications = state.notificationItems
        .where((n) =>
            n.type.toLowerCase() == 'promotion' ||
            n.type.toLowerCase() == 'announcement')
        .toList();
    final rawPortalPromos =
        _portalData?['promotions'] ?? _portalData?['announcements'];
    final portalPromoCount =
        rawPortalPromos is List ? rawPortalPromos.length : 0;
    final totalPromoCount = promoNotifications.length + portalPromoCount;

    final rawClaims = _portalData?['open_claims'] ?? _portalData?['claims'];
    final claimsSummary = _portalData?['claims_summary'];
    final String claimsMetric = rawClaims is num
        ? rawClaims.toString()
        : rawClaims is List
            ? rawClaims.length.toString()
            : (claimsSummary is Map && claimsSummary['open_count'] is num)
                ? claimsSummary['open_count'].toString()
                : '—';

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        PortalHeaderCard(
          title: orgName,
          subtitle: locationText.isNotEmpty ? locationText : null,
          userLabel: state.userDisplayName,
          userEmail: state.userEmail,
          code: orgCode,
          status: orgStatus,
          territoryLabel: territory,
          roleBadgeText: 'AUTHORIZED DEALER',
          icon: Icons.storefront,
          gradientColors: const [Color(0xFF1E3A8A), Color(0xFF2563EB)],
        ),

        const SizedBox(height: 16),

        const PortalSectionHeader(title: 'DEALER DASHBOARD SUMMARY'),
        const SizedBox(height: 8),
        PortalMetricGrid(
          items: [
            PortalMetricItem(
              label: 'Dealer Docs',
              value: '${dealerDocs.length}',
              icon: Icons.description_outlined,
              accentColor: AppColors.blue,
            ),
            PortalMetricItem(
              label: 'Promotions',
              value: '$totalPromoCount',
              icon: Icons.campaign_outlined,
              accentColor: AppColors.orange,
            ),
            PortalMetricItem(
              label: 'Open Claims',
              value: claimsMetric,
              icon: Icons.assignment_outlined,
              accentColor: const Color(0xFF10B981),
            ),
            PortalMetricItem(
              label: 'Capabilities',
              value: features.isNotEmpty ? '${features.length}' : '—',
              icon: Icons.verified_user_outlined,
              accentColor: AppColors.navy,
            ),
          ],
        ),

        const SizedBox(height: 18),

        PortalTerritorySection(
          organization: _organization,
          portalData: _portalData,
        ),

        const SizedBox(height: 18),

        PortalPromotionsSection(
          portalData: _portalData,
          notifications: state.notificationItems,
          title: 'DEALER PROMOTIONS & ANNOUNCEMENTS',
        ),

        const SizedBox(height: 18),

        PortalOpenClaimsSection(
          portalData: _portalData,
          onOpenClaimsPortal: () {
            Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const ClaimsPortalScreen()),
            );
          },
          onContactSupport: () {
            Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const ContactSupportScreen()),
            );
          },
        ),

        const SizedBox(height: 18),

        PortalDocumentsSection(
          title: 'DEALER DOCUMENTS',
          documents: dealerDocs,
          isLoading: state.documentsLoading,
          emptyTitle: 'No dealer-specific documents available',
          emptySubtitle:
              'Authorized commercial schedules and dealer warranty guides will appear here once synced.',
        ),

        const SizedBox(height: 18),

        // Authorized Capabilities (only when returned by portal API)
        const PortalSectionHeader(title: 'AUTHORIZED DEALER CAPABILITIES'),
        const SizedBox(height: 8),
        if (features.isEmpty)
          const PortalEmptyCard(
            icon: Icons.verified_outlined,
            title: 'Capabilities not supplied',
            subtitle:
                'Portal feature entitlements were not provided in the current response.',
          )
        else
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: AppColors.border),
            ),
            child: Column(
              children: features
                  .map((f) => Padding(
                        padding: const EdgeInsets.symmetric(vertical: 6),
                        child: Row(
                          children: [
                            const Icon(Icons.check_circle_outline,
                                color: Color(0xFF10B981), size: 18),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                f,
                                style: AppTypography.body(12,
                                    weight: FontWeight.w600),
                              ),
                            ),
                          ],
                        ),
                      ))
                  .toList(),
            ),
          ),

        const SizedBox(height: 18),

        const PortalSectionHeader(title: 'DEALER SUPPORT & OPERATIONS'),
        const SizedBox(height: 8),

        Row(
          children: [
            Expanded(
              child: _actionTile(
                icon: Icons.map_outlined,
                title: 'Dealer Locator',
                subtitle: 'Find network partners',
                onTap: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                        builder: (_) => const DealerSupportScreen()),
                  );
                },
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _actionTile(
                icon: Icons.menu_book_outlined,
                title: 'Support Library',
                subtitle: 'Catalogues & guides',
                onTap: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => const SupportScreen()),
                  );
                },
              ),
            ),
          ],
        ),

        const SizedBox(height: 10),

        _actionTile(
          icon: Icons.inventory_2_outlined,
          title: 'Report Stock & Availability',
          subtitle: 'Submit dealer inventory quantities and lead times',
          onTap: () {
            Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => const DealerStockReportScreen(),
              ),
            );
          },
        ),

        const SizedBox(height: 10),

        _actionTile(
          icon: Icons.support_agent_outlined,
          title: 'Dealer Support Desk',
          subtitle: 'Direct technical, commercial & warranty claim channels',
          onTap: () {
            Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const ContactSupportScreen()),
            );
          },
        ),
      ],
    );
  }

  Widget _actionTile({
    required IconData icon,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
  }) {
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: AppColors.border),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(icon, color: AppColors.blue, size: 26),
              const SizedBox(height: 8),
              Text(title,
                  style: AppTypography.heading(13, weight: FontWeight.w700)),
              const SizedBox(height: 2),
              Text(subtitle,
                  style: AppTypography.body(10, color: AppColors.textSubtle)),
            ],
          ),
        ),
      ),
    );
  }
}
