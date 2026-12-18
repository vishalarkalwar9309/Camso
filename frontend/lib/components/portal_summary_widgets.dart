import 'package:flutter/material.dart';

import '../models/document.dart';
import '../models/notification.dart';
import '../theme/colors.dart';
import '../theme/typography.dart';
import 'document_card.dart';

class PortalRoleLoadingView extends StatelessWidget {
  final String message;

  const PortalRoleLoadingView({
    super.key,
    this.message = 'Verifying account access...',
  });

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const CircularProgressIndicator(color: AppColors.blue),
          const SizedBox(height: 14),
          Text(
            message,
            style: AppTypography.body(13, color: AppColors.textSubtle),
          ),
        ],
      ),
    );
  }
}

class PortalSectionHeader extends StatelessWidget {
  final String title;
  final Widget? trailing;

  const PortalSectionHeader({
    super.key,
    required this.title,
    this.trailing,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Text(
            title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppTypography.heading(14, color: AppColors.navy),
          ),
        ),
        if (trailing != null) ...[
          const SizedBox(width: 8),
          trailing!,
        ],
      ],
    );
  }
}

class PortalEmptyCard extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;

  const PortalEmptyCard({
    super.key,
    required this.icon,
    required this.title,
    required this.subtitle,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: AppColors.lightBlue,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, color: AppColors.blue, size: 20),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: AppTypography.body(
                    13,
                    color: AppColors.text,
                    weight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  subtitle,
                  style: AppTypography.body(11, color: AppColors.muted),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class PortalHeaderCard extends StatelessWidget {
  final String title;
  final String? subtitle;
  final String? userLabel;
  final String? userEmail;
  final String? code;
  final String? status;
  final String? territoryLabel;
  final String? roleBadgeText;
  final IconData icon;
  final List<Color> gradientColors;

  const PortalHeaderCard({
    super.key,
    required this.title,
    required this.icon,
    required this.gradientColors,
    this.subtitle,
    this.userLabel,
    this.userEmail,
    this.code,
    this.status,
    this.territoryLabel,
    this.roleBadgeText,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: gradientColors,
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.10),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.2),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(icon, color: Colors.white, size: 24),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (roleBadgeText != null &&
                        roleBadgeText!.trim().isNotEmpty) ...[
                      Container(
                        margin: const EdgeInsets.only(bottom: 4),
                        padding: const EdgeInsets.symmetric(
                            horizontal: 8, vertical: 2),
                        decoration: BoxDecoration(
                          color: AppColors.orange,
                          borderRadius: BorderRadius.circular(5),
                        ),
                        child: Text(
                          roleBadgeText!,
                          style: AppTypography.body(
                            9.5,
                            color: Colors.white,
                            weight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                    Text(
                      title,
                      style: AppTypography.heading(
                        18,
                        color: Colors.white,
                        weight: FontWeight.w700,
                      ),
                    ),
                    if (subtitle != null && subtitle!.trim().isNotEmpty)
                      Text(
                        subtitle!,
                        style: AppTypography.body(
                          12,
                          color: Colors.white.withValues(alpha: 0.85),
                        ),
                      ),
                  ],
                ),
              ),
              if (status != null && status!.trim().isNotEmpty)
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: const Color(0xFF10B981),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(
                    status!,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 10,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
            ],
          ),
          if (userLabel != null && userLabel!.trim().isNotEmpty) ...[
            const SizedBox(height: 12),
            Text(
              userEmail != null && userEmail!.trim().isNotEmpty
                  ? 'Account: $userLabel ($userEmail)'
                  : 'Account: $userLabel',
              style: AppTypography.body(
                11,
                color: Colors.white.withValues(alpha: 0.9),
                weight: FontWeight.w500,
              ),
            ),
          ],
          if ((code != null && code!.trim().isNotEmpty) ||
              (territoryLabel != null && territoryLabel!.trim().isNotEmpty)) ...[
            const SizedBox(height: 12),
            const Divider(color: Colors.white24, height: 1),
            const SizedBox(height: 10),
            Wrap(
              spacing: 16,
              runSpacing: 6,
              children: [
                if (code != null && code!.trim().isNotEmpty)
                  Text(
                    'Code: $code',
                    style: AppTypography.body(
                      11,
                      color: Colors.white.withValues(alpha: 0.9),
                    ),
                  ),
                if (territoryLabel != null &&
                    territoryLabel!.trim().isNotEmpty)
                  Text(
                    'Territory: $territoryLabel',
                    style: AppTypography.body(
                      11,
                      color: Colors.white.withValues(alpha: 0.9),
                    ),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class PortalMetricItem {
  final String label;
  final String value;
  final IconData icon;
  final Color accentColor;

  const PortalMetricItem({
    required this.label,
    required this.value,
    required this.icon,
    this.accentColor = AppColors.blue,
  });
}

class PortalMetricGrid extends StatelessWidget {
  final List<PortalMetricItem> items;

  const PortalMetricGrid({
    super.key,
    required this.items,
  });

  @override
  Widget build(BuildContext context) {
    if (items.isEmpty) return const SizedBox.shrink();

    return LayoutBuilder(
      builder: (context, constraints) {
        final columns = constraints.maxWidth > 540 ? 4 : 2;
        return GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: items.length,
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: columns,
            crossAxisSpacing: 10,
            mainAxisSpacing: 10,
            mainAxisExtent: 82,
          ),
          itemBuilder: (context, index) {
            final item = items[index];
            return Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: AppColors.border),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Row(
                    children: [
                      Icon(item.icon, size: 15, color: item.accentColor),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          item.label,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppTypography.body(
                            10.5,
                            color: AppColors.muted,
                            weight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    item.value,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTypography.heading(
                      20,
                      color: AppColors.text,
                      weight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }
}

class PortalPromotionsSection extends StatelessWidget {
  final Map<String, dynamic>? portalData;
  final List<AppNotification> notifications;
  final String title;

  const PortalPromotionsSection({
    super.key,
    required this.portalData,
    required this.notifications,
    this.title = 'PROMOTIONS & ANNOUNCEMENTS',
  });

  List<Map<String, String>> _extractPromotions() {
    final items = <Map<String, String>>[];

    final rawPortalPromos = portalData?['promotions'] ??
        portalData?['announcements'];
    if (rawPortalPromos is List) {
      for (final raw in rawPortalPromos) {
        if (raw is Map) {
          final t = raw['title']?.toString().trim() ?? '';
          final d = (raw['description'] ?? raw['body'] ?? '')
              .toString()
              .trim();
          final date =
              (raw['valid_until'] ?? raw['date'] ?? '').toString().trim();
          if (t.isNotEmpty) {
            items.add({'title': t, 'body': d, 'date': date, 'tag': 'PORTAL'});
          }
        }
      }
    }

    for (final n in notifications) {
      final typeLower = n.type.toLowerCase();
      if (typeLower == 'promotion' || typeLower == 'announcement') {
        items.add({
          'title': n.title,
          'body': n.body,
          'date': n.date.split('T').first,
          'tag': typeLower == 'promotion' ? 'PROMOTION' : 'ANNOUNCEMENT',
        });
      }
    }
    return items;
  }

  @override
  Widget build(BuildContext context) {
    final promos = _extractPromotions();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        PortalSectionHeader(
          title: title,
          trailing: promos.isNotEmpty
              ? Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFEF0E7),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    '${promos.length}',
                    style: AppTypography.body(
                      10,
                      color: AppColors.orange,
                      weight: FontWeight.w700,
                    ),
                  ),
                )
              : null,
        ),
        const SizedBox(height: 8),
        if (promos.isEmpty)
          const PortalEmptyCard(
            icon: Icons.campaign_outlined,
            title: 'No active promotions or announcements',
            subtitle:
                'Current partner promotions and commercial bulletins will appear here when published.',
          )
        else
          ...promos.map(
            (promo) => Container(
              margin: const EdgeInsets.only(bottom: 10),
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
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 7, vertical: 2),
                        decoration: BoxDecoration(
                          color: const Color(0xFFFEF0E7),
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: Text(
                          promo['tag'] ?? 'PROMOTION',
                          style: AppTypography.body(
                            9.5,
                            color: AppColors.orange,
                            weight: FontWeight.w700,
                          ),
                        ),
                      ),
                      const Spacer(),
                      if ((promo['date'] ?? '').isNotEmpty)
                        Text(
                          promo['date']!,
                          style: AppTypography.body(
                            10,
                            color: AppColors.muted,
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    promo['title'] ?? '',
                    style: AppTypography.body(
                      13,
                      color: AppColors.text,
                      weight: FontWeight.w700,
                    ),
                  ),
                  if ((promo['body'] ?? '').isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Text(
                      promo['body']!,
                      style: AppTypography.body(11.5, color: AppColors.muted),
                    ),
                  ],
                ],
              ),
            ),
          ),
      ],
    );
  }
}

class PortalTerritorySection extends StatelessWidget {
  final Map<String, dynamic>? organization;
  final Map<String, dynamic>? portalData;
  final String title;

  const PortalTerritorySection({
    super.key,
    required this.organization,
    required this.portalData,
    this.title = 'TERRITORY & ORGANIZATION',
  });

  @override
  Widget build(BuildContext context) {
    final territory =
        (portalData?['territory'] ?? organization?['territory'] ?? organization?['region'])
            ?.toString()
            .trim();
    final city = organization?['city']?.toString().trim() ?? '';
    final state = organization?['state']?.toString().trim() ?? '';
    final country = organization?['country']?.toString().trim() ?? '';
    final location =
        [city, state, country].where((s) => s.isNotEmpty).join(', ');
    final orgType = organization?['type']?.toString().trim() ?? '';
    final members = organization?['members'] is List
        ? (organization!['members'] as List).length
        : null;

    final hasData = (territory != null && territory.isNotEmpty) ||
        location.isNotEmpty ||
        orgType.isNotEmpty ||
        members != null;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        PortalSectionHeader(title: title),
        const SizedBox(height: 8),
        if (!hasData)
          const PortalEmptyCard(
            icon: Icons.public_outlined,
            title: 'Territory details unavailable',
            subtitle:
                'Assigned territory and organization details are not supplied for this session.',
          )
        else
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: AppColors.border),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (territory != null && territory.isNotEmpty)
                  _infoLine(Icons.map_outlined, 'Assigned Territory', territory),
                if (location.isNotEmpty)
                  _infoLine(
                      Icons.location_on_outlined, 'Location', location),
                if (orgType.isNotEmpty)
                  _infoLine(
                      Icons.business_outlined, 'Organization Type', orgType),
                if (members != null)
                  _infoLine(Icons.people_outline, 'Active Team Members',
                      '$members'),
              ],
            ),
          ),
      ],
    );
  }

  Widget _infoLine(IconData icon, String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 16, color: AppColors.blue),
          const SizedBox(width: 8),
          Text(
            '$label: ',
            style: AppTypography.body(
              12,
              color: AppColors.muted,
              weight: FontWeight.w600,
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: AppTypography.body(
                12,
                color: AppColors.text,
                weight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class PortalOpenClaimsSection extends StatelessWidget {
  final Map<String, dynamic>? portalData;
  final VoidCallback? onContactSupport;
  final VoidCallback? onOpenClaimsPortal;

  const PortalOpenClaimsSection({
    super.key,
    required this.portalData,
    this.onContactSupport,
    this.onOpenClaimsPortal,
  });

  @override
  Widget build(BuildContext context) {
    final rawClaims =
        portalData?['open_claims'] ?? portalData?['claims'];
    final claimsSummary = portalData?['claims_summary'];
    final claimsList = rawClaims is List
        ? rawClaims.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList()
        : <Map<String, dynamic>>[];

    final int? explicitCount = rawClaims is num
        ? rawClaims.toInt()
        : (claimsSummary is Map && claimsSummary['open_count'] is num)
            ? (claimsSummary['open_count'] as num).toInt()
            : (claimsList.isNotEmpty ? claimsList.length : null);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        PortalSectionHeader(
          title: 'OPEN CLAIMS SUMMARY',
          trailing: explicitCount != null
              ? Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                  decoration: BoxDecoration(
                    color: AppColors.lightBlue,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    '$explicitCount',
                    style: AppTypography.body(
                      10,
                      color: AppColors.blue,
                      weight: FontWeight.w700,
                    ),
                  ),
                )
              : null,
        ),
        const SizedBox(height: 8),
        if (explicitCount == null && claimsList.isEmpty)
          Container(
            width: double.infinity,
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
                  children: [
                    const Icon(Icons.assignment_outlined,
                        color: AppColors.blue, size: 18),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'No claims summary returned by the portal service.',
                        style: AppTypography.body(
                          12,
                          color: AppColors.text,
                          weight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  'Live warranty & RMA claim counts require backend claims API integration.',
                  style: AppTypography.body(11, color: AppColors.muted),
                ),
                if (onOpenClaimsPortal != null || onContactSupport != null) ...[
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 14,
                    runSpacing: 6,
                    children: [
                      if (onOpenClaimsPortal != null)
                        TextButton.icon(
                          onPressed: onOpenClaimsPortal,
                          style: TextButton.styleFrom(
                            padding: EdgeInsets.zero,
                            minimumSize: Size.zero,
                            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          ),
                          icon: const Icon(Icons.assignment_outlined, size: 15),
                          label: const Text('Open Claims Portal',
                              style: TextStyle(fontSize: 11.5)),
                        ),
                      if (onContactSupport != null)
                        TextButton.icon(
                          onPressed: onContactSupport,
                          style: TextButton.styleFrom(
                            padding: EdgeInsets.zero,
                            minimumSize: Size.zero,
                            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          ),
                          icon: const Icon(Icons.support_agent, size: 15),
                          label: const Text('Contact Warranty Claims Support',
                              style: TextStyle(fontSize: 11.5)),
                        ),
                    ],
                  ),
                ],
              ],
            ),
          )
        else if (claimsList.isEmpty && explicitCount != null)
          PortalEmptyCard(
            icon: Icons.assignment_turned_in_outlined,
            title: '$explicitCount Open Claims',
            subtitle: 'Active warranty and RMA claims linked to your account.',
          )
        else
          ...claimsList.map(
            (claim) => Container(
              margin: const EdgeInsets.only(bottom: 8),
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: AppColors.border),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          claim['reference']?.toString() ??
                              claim['title']?.toString() ??
                              'Claim',
                          style: AppTypography.body(12.5, weight: FontWeight.w700),
                        ),
                        if (claim['status'] != null)
                          Text(
                            'Status: ${claim['status']}',
                            style: AppTypography.body(11, color: AppColors.muted),
                          ),
                      ],
                    ),
                  ),
                  if (claim['updated_at'] != null)
                    Text(
                      claim['updated_at'].toString().split('T').first,
                      style: AppTypography.body(10, color: AppColors.muted),
                    ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

/// Reusable portal document listing organized by category and type using [DocumentCard].
class PortalDocumentsSection extends StatefulWidget {
  final String title;
  final List<Document> documents;
  final bool isLoading;
  final String? emptyTitle;
  final String? emptySubtitle;

  const PortalDocumentsSection({
    super.key,
    required this.title,
    required this.documents,
    this.isLoading = false,
    this.emptyTitle,
    this.emptySubtitle,
  });

  @override
  State<PortalDocumentsSection> createState() => _PortalDocumentsSectionState();
}

class _PortalDocumentsSectionState extends State<PortalDocumentsSection> {
  String _selectedCategory = 'All';

  List<String> _buildCategories() {
    final cats = <String>['All'];
    final seen = <String>{'all'};
    for (final doc in widget.documents) {
      final raw = doc.category.trim();
      if (raw.isNotEmpty && !seen.contains(raw.toLowerCase())) {
        seen.add(raw.toLowerCase());
        cats.add(raw[0].toUpperCase() + raw.substring(1).toLowerCase());
      }
    }
    return cats;
  }

  @override
  Widget build(BuildContext context) {
    final categories = _buildCategories();
    final activeCategory =
        categories.contains(_selectedCategory) ? _selectedCategory : 'All';

    final filtered = widget.documents.where((d) {
      if (activeCategory == 'All') return true;
      return d.category.toLowerCase() == activeCategory.toLowerCase();
    }).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        PortalSectionHeader(
          title: widget.title,
          trailing: Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
            decoration: BoxDecoration(
              color: AppColors.lightBlue,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Text(
              '${filtered.length} files',
              style: AppTypography.body(
                10,
                color: AppColors.blue,
                weight: FontWeight.w700,
              ),
            ),
          ),
        ),
        const SizedBox(height: 10),
        if (categories.length > 1) ...[
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: categories.map((cat) {
                final selected = activeCategory == cat;
                return Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: GestureDetector(
                    onTap: () => setState(() => _selectedCategory = cat),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 14, vertical: 7),
                      decoration: BoxDecoration(
                        color: selected ? AppColors.blue : Colors.white,
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(
                          color: selected ? AppColors.blue : AppColors.border,
                        ),
                      ),
                      child: Text(
                        cat,
                        style: AppTypography.body(
                          11,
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
          const SizedBox(height: 12),
        ],
        if (widget.isLoading)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 16),
            child: Center(
              child: CircularProgressIndicator(color: AppColors.blue),
            ),
          )
        else if (filtered.isEmpty)
          PortalEmptyCard(
            icon: Icons.description_outlined,
            title: widget.emptyTitle ?? 'No documents available',
            subtitle: widget.emptySubtitle ??
                'There are currently no documents in this section.',
          )
        else
          ...filtered.map(
            (doc) => Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: DocumentCard(doc: doc),
            ),
          ),
      ],
    );
  }
}
