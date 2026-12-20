import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../components/portal_summary_widgets.dart';
import '../core/utils/ui_feedback.dart';
import '../state/app_state.dart';
import '../theme/colors.dart';
import '../theme/typography.dart';
import 'contact_page_screen.dart';

typedef DistributorRecord = ({
  String id,
  String type,
  String name,
  String address,
  String region,
  String phone,
  String email,
  String hours,
});

class DistributorSupportScreen extends StatefulWidget {
  const DistributorSupportScreen({super.key});

  @override
  State<DistributorSupportScreen> createState() =>
      _DistributorSupportScreenState();
}

class _DistributorSupportScreenState extends State<DistributorSupportScreen> {
  final TextEditingController _searchController = TextEditingController();
  List<DistributorRecord> _distributors = [];
  bool _isLoading = false;
  String? _errorMessage;
  String _query = '';

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _fetchDistributors());
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _fetchDistributors() async {
    if (!mounted) return;
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final repo = context.read<AppState>().contentRepository;
      List<Map<String, dynamic>> results = [];
      try {
        results = await repo.getDistributorNetwork();
      } catch (_) {}
      if (results.isEmpty) {
        results = await repo.getDealersLocator(type: 'DISTRIBUTOR');
      }
      final mapped = results.map<DistributorRecord>((item) {
        final city = item['city']?.toString().trim() ?? '';
        final stateStr = item['state']?.toString().trim() ?? '';
        final country = item['country']?.toString().trim() ?? '';
        final rawRegion =
            (item['territory'] ?? item['region'])?.toString().trim() ?? '';
        final regionStr = rawRegion.isNotEmpty
            ? rawRegion
            : [city, country].where((s) => s.isNotEmpty).join(', ');
        final rawAddr = item['address']?.toString().trim() ?? '';
        final fullAddr = [rawAddr, city, stateStr, country]
            .where((s) => s.isNotEmpty)
            .join(', ');

        return (
          id: item['id']?.toString() ?? '',
          type: item['type']?.toString().trim().isNotEmpty == true
              ? item['type'].toString().trim()
              : 'DISTRIBUTOR',
          name: item['name']?.toString().trim() ?? '',
          address: fullAddr,
          region: regionStr,
          phone: item['phone']?.toString().trim() ?? '',
          email: item['email']?.toString().trim() ?? '',
          hours: (item['hours'] ?? item['operating_hours'])?.toString().trim() ??
              '',
        );
      }).where((d) => d.name.isNotEmpty).toList();

      if (!mounted) return;
      setState(() {
        _distributors = mapped;
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _errorMessage = CamsoFeedback.sanitizeError(e);
        _isLoading = false;
      });
    }
  }

  Future<void> _launchContact(Uri uri, String fallbackMessage) async {
    try {
      if (await canLaunchUrl(uri)) {
        final ok = await launchUrl(uri);
        if (ok) return;
      }
    } catch (_) {}
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(fallbackMessage)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final q = _query.trim().toLowerCase();
    final filtered = q.isEmpty
        ? _distributors
        : _distributors.where((d) {
            return d.name.toLowerCase().contains(q) ||
                d.region.toLowerCase().contains(q) ||
                d.address.toLowerCase().contains(q);
          }).toList();

    return Scaffold(
      backgroundColor: AppColors.bg,
      appBar: AppBar(
        backgroundColor: AppColors.blue,
        foregroundColor: Colors.white,
        title: Text(
          'DISTRIBUTOR NETWORK',
          style: AppTypography.heading(22, color: Colors.white),
        ),
        actions: [
          IconButton(
            tooltip: 'Refresh network',
            onPressed: _isLoading ? null : _fetchDistributors,
            icon: const Icon(Icons.refresh, color: Colors.white),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          if (_isLoading)
            const Padding(
              padding: EdgeInsets.only(bottom: 12),
              child: LinearProgressIndicator(color: AppColors.orange),
            ),

          // Intro banner
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: AppColors.lightBlue,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: const Color(0xFFC8CEDF),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'AUTHORIZED DISTRIBUTOR NETWORK',
                  style: AppTypography.heading(
                    16,
                    color: AppColors.blue,
                  ),
                ),
                const SizedBox(height: 5),
                Text(
                  'CAMSO by CEAT distributors manage regional supply chains and technical support across territories.',
                  style: AppTypography.body(
                    11,
                    color: const Color(0xFF555555),
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 12),

          // Search / Territory filter
          if (_distributors.isNotEmpty) ...[
            Container(
              height: 46,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: AppColors.border),
              ),
              child: Row(
                children: [
                  const Icon(Icons.search, size: 18, color: AppColors.muted),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TextField(
                      controller: _searchController,
                      onChanged: (v) => setState(() => _query = v),
                      style: AppTypography.body(13, color: AppColors.text),
                      decoration: InputDecoration(
                        border: InputBorder.none,
                        hintText: 'Filter by distributor name or region',
                        hintStyle:
                            AppTypography.body(12, color: AppColors.muted),
                      ),
                    ),
                  ),
                  if (_query.isNotEmpty)
                    GestureDetector(
                      onTap: () {
                        _searchController.clear();
                        setState(() => _query = '');
                      },
                      child: const Icon(Icons.close,
                          size: 16, color: AppColors.muted),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 14),
          ],

          // Error State
          if (_errorMessage != null && !_isLoading)
            Container(
              margin: const EdgeInsets.only(bottom: 14),
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: const Color(0xFFFEF2F2),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: const Color(0xFFFCA5A5)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Unable to load distributor network',
                    style: AppTypography.body(
                      13,
                      color: const Color(0xFF991B1B),
                      weight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    _errorMessage!,
                    style: AppTypography.body(
                      11.5,
                      color: const Color(0xFF991B1B),
                    ),
                  ),
                  const SizedBox(height: 10),
                  ElevatedButton.icon(
                    onPressed: _fetchDistributors,
                    icon: const Icon(Icons.refresh, size: 15),
                    label: const Text('Retry'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.blue,
                      foregroundColor: Colors.white,
                      elevation: 0,
                    ),
                  ),
                ],
              ),
            )
          else if (!_isLoading && filtered.isEmpty)
            Padding(
              padding: const EdgeInsets.only(bottom: 14),
              child: PortalEmptyCard(
                icon: Icons.hub_outlined,
                title: _distributors.isEmpty
                    ? 'No distributor network records available'
                    : 'No matching distributors found',
                subtitle: _distributors.isEmpty
                    ? 'Distributor records have not been returned by the network locator service.'
                    : 'Try adjusting your distributor name or region filter.',
              ),
            )
          else
            ...filtered.map(
              (dist) => Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: _distributorCard(context, dist),
              ),
            ),

          // Become a Distributor CTA
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: AppColors.blue,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Become a Distributor',
                  style: AppTypography.body(
                    14,
                    color: Colors.white,
                    weight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 5),
                Text(
                  'Interested in distributing CAMSO products in your region? Contact our sales team.',
                  style: AppTypography.body(
                    11,
                    color: Colors.white.withValues(alpha: 0.7),
                  ),
                ),
                const SizedBox(height: 12),
                SizedBox(
                  height: 38,
                  child: ElevatedButton(
                    onPressed: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => const ContactPageScreen(),
                        ),
                      );
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.orange,
                      foregroundColor: Colors.white,
                      elevation: 0,
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                    ),
                    child: const Text(
                      'Enquire Now',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 8),
        ],
      ),
    );
  }

  Widget _distributorCard(BuildContext context, DistributorRecord dist) {
    final hasPhone = dist.phone.isNotEmpty;
    final hasEmail = dist.email.isNotEmpty;

    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(12),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () {
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) => DistributorDetailScreen(distributor: dist),
            ),
          );
        },
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: AppColors.border),
          ),
          child: Column(
            children: [
              Container(height: 8, color: AppColors.blue),
              Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(0xFF2D52C4),
                            borderRadius: BorderRadius.circular(4),
                          ),
                          child: Text(
                            dist.type,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 9,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        const Spacer(),
                        const Icon(Icons.chevron_right,
                            size: 18, color: AppColors.muted),
                      ],
                    ),
                    const SizedBox(height: 5),
                    Text(
                      dist.name,
                      style: AppTypography.body(13, weight: FontWeight.w600),
                    ),
                    if (dist.region.isNotEmpty) ...[
                      const SizedBox(height: 3),
                      Text(
                        'Coverage: ${dist.region}',
                        style: AppTypography.body(10, color: AppColors.blue),
                      ),
                    ],
                    const SizedBox(height: 12),
                    if (dist.address.isNotEmpty) ...[
                      _infoRow(Icons.location_on_outlined, dist.address),
                      const SizedBox(height: 7),
                    ],
                    if (hasPhone) ...[
                      _infoRow(Icons.phone_outlined, dist.phone),
                      const SizedBox(height: 7),
                    ],
                    if (hasEmail) _infoRow(Icons.email_outlined, dist.email),
                    if (hasPhone || hasEmail) ...[
                      const SizedBox(height: 13),
                      Row(
                        children: [
                          if (hasPhone)
                            Expanded(
                              child: SizedBox(
                                height: 36,
                                child: ElevatedButton(
                                  onPressed: () => _launchContact(
                                    Uri(scheme: 'tel', path: dist.phone),
                                    'Phone: ${dist.phone}',
                                  ),
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: AppColors.blue,
                                    foregroundColor: Colors.white,
                                    elevation: 0,
                                    padding: EdgeInsets.zero,
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                  ),
                                  child: const Text(
                                    'Call',
                                    style: TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          if (hasPhone && hasEmail) const SizedBox(width: 8),
                          if (hasEmail)
                            Expanded(
                              child: SizedBox(
                                height: 36,
                                child: ElevatedButton(
                                  onPressed: () => _launchContact(
                                    Uri(scheme: 'mailto', path: dist.email),
                                    'Email: ${dist.email}',
                                  ),
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: AppColors.lightBlue,
                                    foregroundColor: AppColors.blue,
                                    elevation: 0,
                                    padding: EdgeInsets.zero,
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                  ),
                                  child: const Text(
                                    'Email',
                                    style: TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w600,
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
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _infoRow(IconData icon, String text) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 15, color: AppColors.muted),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            text,
            style: AppTypography.body(10.5, color: const Color(0xFF555555)),
          ),
        ),
      ],
    );
  }
}

/// Detail screen for inspecting an individual regional distributor record.
class DistributorDetailScreen extends StatelessWidget {
  final DistributorRecord distributor;

  const DistributorDetailScreen({
    super.key,
    required this.distributor,
  });

  Future<void> _openUri(BuildContext context, Uri uri, String label) async {
    try {
      if (await canLaunchUrl(uri)) {
        final ok = await launchUrl(uri);
        if (ok) return;
      }
    } catch (_) {}
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(label)),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.bg,
      appBar: AppBar(
        backgroundColor: AppColors.blue,
        foregroundColor: Colors.white,
        title: Text(
          'DISTRIBUTOR DETAILS',
          style: AppTypography.heading(20, color: Colors.white),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          PortalHeaderCard(
            title: distributor.name,
            subtitle: distributor.region.isNotEmpty
                ? 'Coverage: ${distributor.region}'
                : null,
            roleBadgeText: distributor.type,
            icon: Icons.hub_outlined,
            gradientColors: const [Color(0xFF0F172A), Color(0xFF1E3A8A)],
          ),
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: AppColors.border),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'CONTACT & TERRITORY DETAILS',
                  style: AppTypography.heading(14, color: AppColors.navy),
                ),
                const SizedBox(height: 12),
                _detailRow(
                  Icons.location_on_outlined,
                  'Address',
                  distributor.address.isNotEmpty
                      ? distributor.address
                      : 'Not provided',
                ),
                _detailRow(
                  Icons.public_outlined,
                  'Territory / Coverage',
                  distributor.region.isNotEmpty
                      ? distributor.region
                      : 'Not provided',
                ),
                _detailRow(
                  Icons.phone_outlined,
                  'Phone',
                  distributor.phone.isNotEmpty
                      ? distributor.phone
                      : 'Not provided',
                ),
                _detailRow(
                  Icons.email_outlined,
                  'Email',
                  distributor.email.isNotEmpty
                      ? distributor.email
                      : 'Not provided',
                ),
                if (distributor.hours.isNotEmpty)
                  _detailRow(
                    Icons.access_time_outlined,
                    'Operating Hours',
                    distributor.hours,
                  ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          if (distributor.phone.isNotEmpty || distributor.email.isNotEmpty)
            Row(
              children: [
                if (distributor.phone.isNotEmpty)
                  Expanded(
                    child: ElevatedButton.icon(
                      onPressed: () => _openUri(
                        context,
                        Uri(scheme: 'tel', path: distributor.phone),
                        'Phone: ${distributor.phone}',
                      ),
                      icon: const Icon(Icons.phone_outlined, size: 17),
                      label: const Text('Call Distributor'),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.blue,
                        foregroundColor: Colors.white,
                        elevation: 0,
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                    ),
                  ),
                if (distributor.phone.isNotEmpty &&
                    distributor.email.isNotEmpty)
                  const SizedBox(width: 10),
                if (distributor.email.isNotEmpty)
                  Expanded(
                    child: ElevatedButton.icon(
                      onPressed: () => _openUri(
                        context,
                        Uri(scheme: 'mailto', path: distributor.email),
                        'Email: ${distributor.email}',
                      ),
                      icon: const Icon(Icons.email_outlined, size: 17),
                      label: const Text('Email Distributor'),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.lightBlue,
                        foregroundColor: AppColors.blue,
                        elevation: 0,
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
        ],
      ),
    );
  }

  Widget _detailRow(IconData icon, String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 17, color: AppColors.blue),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: AppTypography.body(10,
                      color: AppColors.muted, weight: FontWeight.w600),
                ),
                const SizedBox(height: 2),
                Text(
                  value,
                  style: AppTypography.body(12.5,
                      color: AppColors.text, weight: FontWeight.w600),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
