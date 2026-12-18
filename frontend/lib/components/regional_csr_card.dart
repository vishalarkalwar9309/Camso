import 'package:flutter/material.dart';

import '../theme/colors.dart';
import '../theme/typography.dart';

class CsrContactInfo {
  final String id;
  final String name;
  final String? designation;
  final String? region;
  final String? country;
  final String? phone;
  final String? email;
  final String? hours;

  const CsrContactInfo({
    required this.id,
    required this.name,
    this.designation,
    this.region,
    this.country,
    this.phone,
    this.email,
    this.hours,
  });

  bool get hasPhone => phone != null && phone!.trim().isNotEmpty;
  bool get hasEmail => email != null && email!.trim().isNotEmpty;

  String get regionLabel {
    final parts = [region, country]
        .where((s) => s != null && s.trim().isNotEmpty)
        .map((s) => s!.trim())
        .toList();
    return parts.join(', ');
  }

  factory CsrContactInfo.fromJson(Map<String, dynamic> json) {
    final city = json['city']?.toString().trim();
    final rawRegion =
        (json['region'] ?? json['territory'] ?? city)?.toString().trim();
    final rawDesignation =
        (json['designation'] ?? json['role'] ?? json['title'])?.toString().trim();

    return CsrContactInfo(
      id: (json['id'] ?? '').toString(),
      name: (json['csr_name'] ?? json['name'] ?? 'Regional Support Desk')
          .toString()
          .trim(),
      designation: (rawDesignation != null && rawDesignation.isNotEmpty)
          ? rawDesignation
          : (json['type']?.toString().trim().isNotEmpty == true
              ? json['type'].toString().trim()
              : null),
      region: (rawRegion != null && rawRegion.isNotEmpty) ? rawRegion : null,
      country: json['country']?.toString().trim(),
      phone: json['phone']?.toString().trim(),
      email: json['email']?.toString().trim(),
      hours: (json['hours'] ?? json['operating_hours'])?.toString().trim(),
    );
  }
}

class RegionalCsrCard extends StatelessWidget {
  final CsrContactInfo? csr;
  final String? countryCode;
  final bool isLoading;
  final String? errorMessage;
  final VoidCallback? onCall;
  final VoidCallback? onEmail;
  final VoidCallback? onRetry;
  final VoidCallback? onChangeCountry;
  final VoidCallback? onFallbackSupport;

  const RegionalCsrCard({
    super.key,
    required this.csr,
    this.countryCode,
    this.isLoading = false,
    this.errorMessage,
    this.onCall,
    this.onEmail,
    this.onRetry,
    this.onChangeCountry,
    this.onFallbackSupport,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.border),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            color: AppColors.blue,
            child: Row(
              children: [
                const Text('🌍', style: TextStyle(fontSize: 20)),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    countryCode != null && countryCode!.isNotEmpty
                        ? 'Regional CSR (${countryCode!.toUpperCase()})'
                        : 'Regional CSR Support',
                    style: AppTypography.heading(16).copyWith(
                      color: Colors.white,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                if (onChangeCountry != null)
                  TextButton(
                    onPressed: onChangeCountry,
                    style: TextButton.styleFrom(
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                      minimumSize: Size.zero,
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
                    child: Text(
                      countryCode != null && countryCode!.isNotEmpty
                          ? 'Change'
                          : 'Select Country',
                      style: AppTypography.body(
                        11,
                        color: Colors.white,
                        weight: FontWeight.w600,
                      ),
                    ),
                  ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(16),
            child: _buildBody(),
          ),
        ],
      ),
    );
  }

  Widget _buildBody() {
    if (isLoading) {
      return const Row(
        children: [
          SizedBox(
            width: 16,
            height: 16,
            child: CircularProgressIndicator(
              strokeWidth: 2,
              color: AppColors.blue,
            ),
          ),
          SizedBox(width: 10),
          Expanded(
            child: Text(
              'Looking up your regional CSR contact...',
              style: TextStyle(fontSize: 12, color: AppColors.textSubtle),
            ),
          ),
        ],
      );
    }

    if (errorMessage != null) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            errorMessage!,
            style: AppTypography.body(11.5, color: const Color(0xFF991B1B)),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 10,
            children: [
              if (onRetry != null)
                TextButton.icon(
                  onPressed: onRetry,
                  icon: const Icon(Icons.refresh, size: 15),
                  label: const Text('Retry'),
                ),
              if (onFallbackSupport != null)
                TextButton(
                  onPressed: onFallbackSupport,
                  child: const Text('Use General Support'),
                ),
            ],
          ),
        ],
      );
    }

    if (csr == null) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            countryCode != null && countryCode!.isNotEmpty
                ? 'No dedicated regional CSR is configured for ${countryCode!.toUpperCase()}.'
                : 'Select your country to check regional CSR availability.',
            style: AppTypography.body(11.5, color: AppColors.textSubtle),
          ),
          if (onFallbackSupport != null) ...[
            const SizedBox(height: 8),
            TextButton.icon(
              onPressed: onFallbackSupport,
              style: TextButton.styleFrom(
                padding: EdgeInsets.zero,
                minimumSize: Size.zero,
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
              icon: const Icon(Icons.support_agent_outlined, size: 15),
              label: const Text(
                'Use Technical / Dealer Support above',
                style: TextStyle(fontSize: 11.5),
              ),
            ),
          ],
        ],
      );
    }

    final c = csr!;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          c.name,
          style: AppTypography.body(
            14,
            color: AppColors.text,
            weight: FontWeight.w700,
          ),
        ),
        if (c.designation != null && c.designation!.isNotEmpty) ...[
          const SizedBox(height: 2),
          Text(
            c.designation!,
            style: AppTypography.body(11, color: AppColors.blue, weight: FontWeight.w600),
          ),
        ],
        if (c.regionLabel.isNotEmpty) ...[
          const SizedBox(height: 4),
          _infoRow(Icons.location_on_outlined, c.regionLabel),
        ],
        if (c.hasPhone) ...[
          const SizedBox(height: 6),
          _infoRow(Icons.phone_outlined, c.phone!),
        ],
        if (c.hasEmail) ...[
          const SizedBox(height: 6),
          _infoRow(Icons.email_outlined, c.email!),
        ],
        if (c.hours != null && c.hours!.isNotEmpty) ...[
          const SizedBox(height: 6),
          _infoRow(Icons.access_time_outlined, c.hours!, muted: true),
        ],
        if (c.hasPhone || c.hasEmail) ...[
          const SizedBox(height: 14),
          Row(
            children: [
              if (c.hasPhone)
                Expanded(
                  child: SizedBox(
                    height: 36,
                    child: ElevatedButton(
                      onPressed: onCall,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.blue,
                        foregroundColor: Colors.white,
                        elevation: 0,
                        padding: EdgeInsets.zero,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8),
                        ),
                      ),
                      child: Text(
                        'Call CSR',
                        style: AppTypography.body(
                          11,
                          color: Colors.white,
                          weight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
                ),
              if (c.hasPhone && c.hasEmail) const SizedBox(width: 8),
              if (c.hasEmail)
                Expanded(
                  child: SizedBox(
                    height: 36,
                    child: ElevatedButton(
                      onPressed: onEmail,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.lightBlue,
                        foregroundColor: AppColors.blue,
                        elevation: 0,
                        padding: EdgeInsets.zero,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8),
                        ),
                      ),
                      child: Text(
                        'Email CSR',
                        style: AppTypography.body(
                          11,
                          color: AppColors.blue,
                          weight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ],
      ],
    );
  }

  Widget _infoRow(IconData icon, String text, {bool muted = false}) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 14, color: AppColors.muted),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            text,
            style: AppTypography.body(
              11,
              color: muted ? AppColors.muted : AppColors.text,
            ),
          ),
        ),
      ],
    );
  }
}
