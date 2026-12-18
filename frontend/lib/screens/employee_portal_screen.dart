import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../components/portal_summary_widgets.dart';
import '../models/document.dart';
import '../repositories/content_repository.dart';
import '../state/app_state.dart';
import '../theme/colors.dart';
import '../theme/typography.dart';
import 'calculators_screen.dart';
import 'contact_support_screen.dart';
import 'dealer_support_screen.dart';
import 'support_screen.dart';

/// Employee Portal & Internal Resources Screen.
///
/// Displays role-scoped internal employee documents, engineering contacts and
/// resources sourced from the application/CMS, and support material links.
class EmployeePortalScreen extends StatefulWidget {
  const EmployeePortalScreen({super.key});

  @override
  State<EmployeePortalScreen> createState() => _EmployeePortalScreenState();
}

class _EmployeePortalScreenState extends State<EmployeePortalScreen> {
  Map<String, dynamic>? _employeeContent;
  Map<String, dynamic>? _contactContent;
  bool _isLoading = false;
  String? _errorMessage;
  bool _hasLoaded = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final state = context.watch<AppState>();
    if (state.isRoleLoading) return;
    final isAuthorized = state.permissions.canViewInternalResources;
    if (isAuthorized && !_hasLoaded && !_isLoading) {
      _hasLoaded = true;
      _loadEmployeeResources();
    } else if (!isAuthorized && _hasLoaded) {
      _hasLoaded = false;
      _employeeContent = null;
      _contactContent = null;
      _errorMessage = null;
    }
  }

  Future<void> _loadEmployeeResources() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    final repo = context.read<AppState>().contentRepository;
    Map<String, dynamic>? empContent;
    Map<String, dynamic>? contactContent;
    String? fatalError;

    try {
      empContent = await repo.getPublicContent('employee-portal');
    } on ContentException catch (e) {
      // 404 means the optional CMS key isn't seeded yet; network/5xx errors surface clearly
      if (e.statusCode != 404) {
        fatalError = e.message;
      }
    } catch (e) {
      fatalError = e.toString();
    }

    try {
      contactContent = await repo.getPublicContent('contact');
    } on ContentException catch (e) {
      if (e.statusCode != 404 && fatalError == null && empContent == null) {
        fatalError = e.message;
      }
    } catch (_) {}

    if (!mounted) return;
    setState(() {
      _employeeContent = empContent;
      _contactContent = contactContent;
      _errorMessage = fatalError;
      _isLoading = false;
    });
  }

  Future<void> _refreshAll(AppState state) async {
    await Future.wait([
      _loadEmployeeResources(),
      state.refreshDocuments(),
    ]);
  }

  List<Map<String, String>> _extractEngineeringContacts() {
    final results = <Map<String, String>>[];

    void parseList(dynamic rawList) {
      if (rawList is! List) return;
      for (final item in rawList) {
        if (item is Map) {
          final name = (item['name'] ?? item['title'] ?? '').toString().trim();
          final role =
              (item['role'] ?? item['department'] ?? item['subtitle'] ?? '')
                  .toString()
                  .trim();
          final email = (item['email'] ?? '').toString().trim();
          final phone = (item['phone'] ?? '').toString().trim();
          if (name.isNotEmpty || email.isNotEmpty || phone.isNotEmpty) {
            results.add({
              'name': name.isNotEmpty ? name : 'Engineering Contact',
              'role': role,
              'email': email,
              'phone': phone,
            });
          }
        }
      }
    }

    final empNested = _employeeContent?['content'];
    if (empNested is Map) {
      parseList(empNested['engineering_contacts'] ?? empNested['contacts']);
    }
    parseList(_employeeContent?['engineering_contacts'] ??
        _employeeContent?['contacts']);

    if (results.isEmpty && _contactContent != null) {
      final contactBody = _contactContent?['content'] is Map
          ? Map<String, dynamic>.from(_contactContent!['content'] as Map)
          : _contactContent!;
      parseList(contactBody['engineering_contacts'] ?? contactBody['contacts']);
      if (results.isEmpty) {
        final supportEmail =
            (contactBody['support_email'] ?? contactBody['email'] ?? '')
                .toString()
                .trim();
        final supportPhone =
            (contactBody['support_phone'] ?? contactBody['phone'] ?? '')
                .toString()
                .trim();
        if (supportEmail.isNotEmpty || supportPhone.isNotEmpty) {
          results.add({
            'name': _contactContent?['title']?.toString().trim().isNotEmpty == true
                ? _contactContent!['title'].toString().trim()
                : 'CAMSO Technical & Engineering Support',
            'role': 'Corporate Contact Directory',
            'email': supportEmail,
            'phone': supportPhone,
          });
        }
      }
    }

    return results;
  }

  List<Map<String, String>> _extractDynamicResources() {
    final results = <Map<String, String>>[];
    void parseList(dynamic rawList) {
      if (rawList is! List) return;
      for (final item in rawList) {
        if (item is Map) {
          final title = (item['title'] ?? item['name'] ?? '').toString().trim();
          final desc =
              (item['description'] ?? item['subtitle'] ?? '').toString().trim();
          final category =
              (item['category'] ?? 'Internal').toString().trim();
          final url = (item['url'] ?? '').toString().trim();
          if (title.isNotEmpty) {
            results.add({
              'title': title,
              'description': desc,
              'category': category,
              'url': url,
            });
          }
        }
      }
    }

    final nested = _employeeContent?['content'];
    if (nested is Map) {
      parseList(nested['resources']);
    }
    parseList(_employeeContent?['resources']);
    return results;
  }

  Future<void> _launchContactUri(Uri uri, String fallbackText) async {
    try {
      if (await canLaunchUrl(uri)) {
        final ok = await launchUrl(uri);
        if (ok) return;
      }
    } catch (_) {}
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(fallbackText)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final isRoleLoading = state.isRoleLoading;
    final isAuthorized = state.permissions.canViewInternalResources;

    return Scaffold(
      backgroundColor: AppColors.bg,
      appBar: AppBar(
        backgroundColor: AppColors.blue,
        foregroundColor: Colors.white,
        title: Text(
          'EMPLOYEE PORTAL',
          style: AppTypography.heading(20, color: Colors.white),
        ),
        actions: [
          if (!isRoleLoading && isAuthorized)
            IconButton(
              tooltip: 'Refresh employee resources',
              onPressed: _isLoading ? null : () => _refreshAll(state),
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
                  : _buildAuthorizedContent(context, state),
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
              child: const Icon(
                Icons.lock_outline,
                size: 44,
                color: Color(0xFFEF4444),
              ),
            ),
            const SizedBox(height: 18),
            Text(
              'CEAT Employee Access Required',
              style: AppTypography.heading(18),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 8),
            Text(
              'This portal contains internal product bulletins, engineering standards, and staff resources. Please sign in with an authorized employee account.',
              style: AppTypography.body(12, color: AppColors.muted),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 20),
            ElevatedButton(
              onPressed: () => Navigator.pushNamed(context, '/login'),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.blue,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                padding:
                    const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
              ),
              child: const Text('Sign in as Employee'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildAuthorizedContent(BuildContext context, AppState state) {
    // Strict employee document isolation (never show dealer/distributor/oem/admin docs)
    final employeeDocs = state
        .getVisibleDocuments()
        .where((d) => d.accessLevel == DocumentAccessLevel.employee)
        .toList();

    final contacts = _extractEngineeringContacts();
    final dynamicResources = _extractDynamicResources();
    final techBulletinsCount = state.notificationItems
        .where((n) =>
            n.type.toLowerCase() == 'technical_bulletin' ||
            n.type.toLowerCase() == 'product_update')
        .length;

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        PortalHeaderCard(
          title: 'Welcome, ${state.userDisplayName}',
          subtitle: state.organizationName?.trim().isNotEmpty == true
              ? state.organizationName
              : null,
          userLabel: state.userDisplayName,
          userEmail: state.userEmail,
          roleBadgeText: 'CEAT INTERNAL',
          icon: Icons.badge_outlined,
          gradientColors: const [AppColors.navy, AppColors.blue],
        ),

        if (_errorMessage != null) ...[
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: const Color(0xFFFFFBEB),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: const Color(0xFFFCD34D)),
            ),
            child: Row(
              children: [
                const Icon(Icons.cloud_off_outlined,
                    size: 16, color: Color(0xFFD97706)),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Unable to sync remote employee CMS resources. Showing application documents.',
                    style: AppTypography.body(11,
                        color: const Color(0xFF92400E)),
                  ),
                ),
                TextButton(
                  onPressed: () => _refreshAll(state),
                  style: TextButton.styleFrom(
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    minimumSize: Size.zero,
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                  child: const Text('Retry', style: TextStyle(fontSize: 11)),
                ),
              ],
            ),
          ),
        ],

        const SizedBox(height: 16),

        const PortalSectionHeader(title: 'EMPLOYEE RESOURCE SUMMARY'),
        const SizedBox(height: 8),
        PortalMetricGrid(
          items: [
            PortalMetricItem(
              label: 'Internal Docs',
              value: '${employeeDocs.length}',
              icon: Icons.article_outlined,
              accentColor: AppColors.blue,
            ),
            PortalMetricItem(
              label: 'Contacts',
              value: '${contacts.length}',
              icon: Icons.engineering_outlined,
              accentColor: AppColors.orange,
            ),
            PortalMetricItem(
              label: 'CMS Resources',
              value: '${dynamicResources.length}',
              icon: Icons.folder_special_outlined,
              accentColor: const Color(0xFF10B981),
            ),
            PortalMetricItem(
              label: 'Tech Bulletins',
              value: '$techBulletinsCount',
              icon: Icons.notifications_active_outlined,
              accentColor: AppColors.navy,
            ),
          ],
        ),

        const SizedBox(height: 20),

        PortalDocumentsSection(
          title: 'INTERNAL EMPLOYEE DOCUMENTS',
          documents: employeeDocs,
          isLoading: state.documentsLoading,
          emptyTitle: 'No internal employee documents available',
          emptySubtitle:
              'Employee engineering standards and handbooks will appear here once published to the document library.',
        ),

        const SizedBox(height: 20),

        const PortalSectionHeader(title: 'ENGINEERING CONTACTS'),
        const SizedBox(height: 8),
        if (contacts.isEmpty)
          const PortalEmptyCard(
            icon: Icons.engineering_outlined,
            title: 'Engineering directory contacts unavailable',
            subtitle:
                'No internal engineering contacts are configured in the CMS content endpoint yet.',
          )
        else
          ...contacts.map((c) => _contactCard(c)),

        const SizedBox(height: 20),

        const PortalSectionHeader(title: 'EMPLOYEE SUPPORT & FIELD TOOLS'),
        const SizedBox(height: 8),

        if (dynamicResources.isNotEmpty)
          ...dynamicResources.map(
            (r) => _resourceCard(
              context: context,
              icon: Icons.menu_book_outlined,
              title: r['title'] ?? '',
              subtitle: r['description']?.isNotEmpty == true
                  ? r['description']!
                  : 'Internal employee resource',
              badgeText: r['category'] ?? 'Internal',
              badgeColor: AppColors.blue,
              onTap: () {
                final uri = Uri.tryParse(r['url'] ?? '');
                if (uri != null &&
                    (uri.scheme == 'http' || uri.scheme == 'https')) {
                  _launchContactUri(uri, 'Resource URL: ${r['url']}');
                }
              },
            ),
          ),

        _resourceCard(
          context: context,
          icon: Icons.library_books_outlined,
          title: 'Full Support & Document Library',
          subtitle:
              'Browse manuals, technical bulletins & offline saved field guides',
          badgeText: 'Library',
          badgeColor: AppColors.blue,
          onTap: () {
            Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const SupportScreen()),
            );
          },
        ),

        _resourceCard(
          context: context,
          icon: Icons.calculate_outlined,
          title: 'Engineering Calculators',
          subtitle:
              'TKPH load/speed calculations and agricultural tire pressure tool',
          badgeText: 'Field Tools',
          badgeColor: const Color(0xFF10B981),
          onTap: () {
            Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const CalculatorsScreen()),
            );
          },
        ),

        _resourceCard(
          context: context,
          icon: Icons.storefront_outlined,
          title: 'Dealer & Service Network',
          subtitle: 'Locate authorized CAMSO dealers & field service partners',
          badgeText: 'Network',
          badgeColor: AppColors.orange,
          onTap: () {
            Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const DealerSupportScreen()),
            );
          },
        ),

        _resourceCard(
          context: context,
          icon: Icons.support_agent_outlined,
          title: 'Support & Escalation Channels',
          subtitle: 'Access verified CAMSO technical, warranty & dealer desks',
          badgeText: 'Support',
          badgeColor: const Color(0xFF6B7280),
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

  Widget _contactCard(Map<String, String> contact) {
    final name = contact['name'] ?? '';
    final role = contact['role'] ?? '';
    final phone = contact['phone'] ?? '';
    final email = contact['email'] ?? '';

    return Container(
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
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: AppColors.lightBlue,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(Icons.person_outline,
                    color: AppColors.blue, size: 22),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      name,
                      style: AppTypography.body(13, weight: FontWeight.w700),
                    ),
                    if (role.isNotEmpty)
                      Text(
                        role,
                        style: AppTypography.body(11, color: AppColors.muted),
                      ),
                  ],
                ),
              ),
            ],
          ),
          if (phone.isNotEmpty || email.isNotEmpty) ...[
            const SizedBox(height: 10),
            if (phone.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: Row(
                  children: [
                    const Icon(Icons.phone_outlined,
                        size: 14, color: AppColors.muted),
                    const SizedBox(width: 6),
                    Text(phone,
                        style: AppTypography.body(11, color: AppColors.text)),
                  ],
                ),
              ),
            if (email.isNotEmpty)
              Row(
                children: [
                  const Icon(Icons.email_outlined,
                      size: 14, color: AppColors.muted),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(email,
                        style: AppTypography.body(11, color: AppColors.text)),
                  ),
                ],
              ),
            const SizedBox(height: 10),
            Row(
              children: [
                if (phone.isNotEmpty)
                  Expanded(
                    child: SizedBox(
                      height: 34,
                      child: ElevatedButton.icon(
                        onPressed: () => _launchContactUri(
                          Uri(scheme: 'tel', path: phone),
                          'Phone: $phone',
                        ),
                        icon: const Icon(Icons.phone_outlined, size: 14),
                        label: const Text('Call',
                            style: TextStyle(fontSize: 11)),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.blue,
                          foregroundColor: Colors.white,
                          elevation: 0,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(8),
                          ),
                        ),
                      ),
                    ),
                  ),
                if (phone.isNotEmpty && email.isNotEmpty)
                  const SizedBox(width: 8),
                if (email.isNotEmpty)
                  Expanded(
                    child: SizedBox(
                      height: 34,
                      child: ElevatedButton.icon(
                        onPressed: () => _launchContactUri(
                          Uri(scheme: 'mailto', path: email),
                          'Email: $email',
                        ),
                        icon: const Icon(Icons.email_outlined, size: 14),
                        label: const Text('Email',
                            style: TextStyle(fontSize: 11)),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.lightBlue,
                          foregroundColor: AppColors.blue,
                          elevation: 0,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(8),
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _resourceCard({
    required BuildContext context,
    required IconData icon,
    required String title,
    required String subtitle,
    required String badgeText,
    required Color badgeColor,
    required VoidCallback onTap,
  }) {
    return Card(
      elevation: 0,
      margin: const EdgeInsets.only(bottom: 10),
      color: Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: const BorderSide(color: AppColors.border),
      ),
      child: ListTile(
        onTap: onTap,
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        leading: Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(
            color: AppColors.lightBlue,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Icon(icon, color: AppColors.blue, size: 22),
        ),
        title: Text(
          title,
          style: AppTypography.body(13, weight: FontWeight.w700),
        ),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SizedBox(height: 4),
            Text(subtitle,
                style: AppTypography.body(11, color: AppColors.muted)),
            const SizedBox(height: 6),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
              decoration: BoxDecoration(
                color: badgeColor.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(4),
              ),
              child: Text(
                badgeText,
                style: TextStyle(
                  color: badgeColor,
                  fontSize: 10,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
        trailing: const Icon(Icons.chevron_right, color: AppColors.muted),
      ),
    );
  }
}
