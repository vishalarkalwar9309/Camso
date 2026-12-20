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
import 'distributor_pricing_screen.dart';
import 'distributor_support_screen.dart';
import 'support_screen.dart';

/// Regional Distributor Portal Screen.
///
/// Implements Distributor dashboard summaries, territory context, promotions,
/// open claims summary, distributor-only documents, and Distributor Network access.
class DistributorPortalScreen extends StatefulWidget {
  const DistributorPortalScreen({super.key});

  @override
  State<DistributorPortalScreen> createState() =>
      _DistributorPortalScreenState();
}

class _DistributorPortalScreenState extends State<DistributorPortalScreen> {
  Map<String, dynamic>? _portalData;
  Map<String, dynamic>? _organization;
  List<Map<String, dynamic>> _networkPartners = [];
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
        state.role == AppRole.distributor || state.role == AppRole.admin;
    if (isAuthorized && !_hasLoaded && !_isLoading) {
      _hasLoaded = true;
      _loadDistributorData();
    } else if (!isAuthorized && _hasLoaded) {
      _hasLoaded = false;
      _portalData = null;
      _organization = null;
      _networkPartners = [];
      _portalDocuments = [];
      _errorMessage = null;
    }
  }

  Future<void> _loadDistributorData() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final repo = context.read<AppState>().contentRepository;
      final portal = await repo.getDistributorPortal();
      Map<String, dynamic>? org;
      List<Map<String, dynamic>> partners = [];
      List<Document> docs = [];
      try {
        org = await repo.getBusinessOrganization();
      } catch (_) {}
      try {
        partners = await repo.getDistributorNetwork();
      } catch (_) {}
      if (partners.isEmpty) {
        try {
          partners = await repo.getDealersLocator(type: 'DISTRIBUTOR');
        } catch (_) {}
      }
      try {
        docs = await repo.getDistributorDocuments(roleOnly: true);
      } catch (_) {}

      if (mounted) {
        setState(() {
          _portalData = portal;
          _organization = org;
          _networkPartners = partners;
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
        state.role == AppRole.distributor || state.role == AppRole.admin;

    return Scaffold(
      backgroundColor: AppColors.bg,
      appBar: AppBar(
        backgroundColor: AppColors.blue,
        foregroundColor: Colors.white,
        title: Text(
          'DISTRIBUTOR PORTAL',
          style: AppTypography.heading(20, color: Colors.white),
        ),
        actions: [
          if (!isRoleLoading && isAuthorized)
            IconButton(
              tooltip: 'Refresh portal',
              onPressed: _isLoading ? null : _loadDistributorData,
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
              onPressed: _loadDistributorData,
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
              'Distributor Authorization Required',
              style: AppTypography.heading(18),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 8),
            Text(
              'This portal requires an approved Regional Distributor account. Switch role or sign in with your distributor credentials.',
              style: AppTypography.body(13, color: AppColors.textSubtle),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 20),
            ElevatedButton(
              onPressed: () => Navigator.pushNamed(context, '/login'),
              style: ElevatedButton.styleFrom(backgroundColor: AppColors.blue),
              child: const Text('Sign in as Distributor',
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
            : 'Regional Distributor');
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

    // Strict distributor document isolation (never show dealer/employee/oem/admin docs)
    final mergedDistributorDocs = <String, Document>{
      for (final d in state.getVisibleDocuments())
        if (d.accessLevel == DocumentAccessLevel.distributor) d.id: d,
      for (final d in _portalDocuments)
        if (d.accessLevel == DocumentAccessLevel.distributor) d.id: d,
    };
    final distributorDocs = mergedDistributorDocs.values.toList();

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
          roleBadgeText: 'REGIONAL DISTRIBUTOR',
          icon: Icons.factory_outlined,
          gradientColors: const [Color(0xFF0F172A), Color(0xFF1E3A8A)],
        ),

        const SizedBox(height: 16),

        const PortalSectionHeader(title: 'DISTRIBUTOR DASHBOARD SUMMARY'),
        const SizedBox(height: 8),
        PortalMetricGrid(
          items: [
            PortalMetricItem(
              label: 'Distributor Docs',
              value: '${distributorDocs.length}',
              icon: Icons.description_outlined,
              accentColor: AppColors.blue,
            ),
            PortalMetricItem(
              label: 'Network Hubs',
              value: _networkPartners.isNotEmpty
                  ? '${_networkPartners.length}'
                  : '0',
              icon: Icons.hub_outlined,
              accentColor: AppColors.navy,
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
          title: 'DISTRIBUTOR PROMOTIONS & BULLETINS',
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

        // Distributor Network Preview
        PortalSectionHeader(
          title: 'DISTRIBUTOR NETWORK',
          trailing: TextButton(
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                    builder: (_) => const DistributorSupportScreen()),
              );
            },
            style: TextButton.styleFrom(
              padding: const EdgeInsets.symmetric(horizontal: 6),
              minimumSize: Size.zero,
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ),
            child: Text(
              'View All',
              style: AppTypography.body(
                11.5,
                color: AppColors.orange,
                weight: FontWeight.w700,
              ),
            ),
          ),
        ),
        const SizedBox(height: 8),
        if (_networkPartners.isEmpty)
          const PortalEmptyCard(
            icon: Icons.hub_outlined,
            title: 'No distributor network records loaded',
            subtitle:
                'Open Distributor Network to browse or refresh regional partner records.',
          )
        else
          ..._networkPartners.take(3).map(
                (item) => Card(
                  elevation: 0,
                  margin: const EdgeInsets.only(bottom: 8),
                  color: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                    side: const BorderSide(color: AppColors.border),
                  ),
                  child: ListTile(
                    leading: Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        color: AppColors.lightBlue,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: const Icon(Icons.hub_outlined,
                          color: AppColors.blue, size: 20),
                    ),
                    title: Text(
                      item['name']?.toString() ?? 'Distributor Partner',
                      style: AppTypography.body(13, weight: FontWeight.w700),
                    ),
                    subtitle: Text(
                      [item['city'], item['country']]
                          .where((v) => v != null && v.toString().isNotEmpty)
                          .join(', '),
                      style: AppTypography.body(11, color: AppColors.muted),
                    ),
                    trailing: const Icon(Icons.chevron_right,
                        color: AppColors.muted),
                    onTap: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                            builder: (_) => const DistributorSupportScreen()),
                      );
                    },
                  ),
                ),
              ),

        const SizedBox(height: 18),

        PortalDocumentsSection(
          title: 'DISTRIBUTOR DOCUMENTS',
          documents: distributorDocs,
          isLoading: state.documentsLoading,
          emptyTitle: 'No distributor-specific documents available',
          emptySubtitle:
              'Regional logistics allocations and distributor pricing guides will appear here when published.',
        ),

        const SizedBox(height: 18),

        // Authorized Capabilities (only when returned by portal API)
        const PortalSectionHeader(title: 'REGIONAL DISTRIBUTOR CAPABILITIES'),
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

        const PortalSectionHeader(title: 'DISTRIBUTOR OPERATIONS & RESOURCES'),
        const SizedBox(height: 8),

        Row(
          children: [
            Expanded(
              child: _actionTile(
                icon: Icons.hub_outlined,
                title: 'Regional Network',
                subtitle: 'View distributor hubs & contacts',
                onTap: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                        builder: (_) => const DistributorSupportScreen()),
                  );
                },
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _actionTile(
                icon: Icons.menu_book_outlined,
                title: 'Commercial Docs',
                subtitle: 'Full library & offline downloads',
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
          icon: Icons.price_change_outlined,
          title: 'Pricing Updates & Price Sheets',
          subtitle: 'Regional pricing changes, currencies & downloadable sheets',
          onTap: () {
            Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => const DistributorPricingScreen(),
              ),
            );
          },
        ),

        const SizedBox(height: 10),

        _actionTile(
          icon: Icons.support_agent_outlined,
          title: 'Distributor Support Desk',
          subtitle: 'Technical, claims & regional supply assistance',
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
