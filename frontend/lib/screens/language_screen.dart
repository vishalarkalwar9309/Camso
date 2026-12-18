import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/localization/app_strings.dart';
import '../data/mock_data.dart';
import '../state/app_state.dart';
import '../theme/colors.dart';
import '../theme/typography.dart';

class LanguageScreen extends StatefulWidget {
  const LanguageScreen({super.key});

  @override
  State<LanguageScreen> createState() => _LanguageScreenState();
}

class _LanguageScreenState extends State<LanguageScreen> {
  List<Map<String, String>> _languageList =
      List<Map<String, String>>.from(languages);
  bool _loading = false;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _fetchLanguages());
  }

  Future<void> _fetchLanguages() async {
    if (!mounted) return;
    setState(() => _loading = true);
    try {
      final repo = context.read<AppState>().contentRepository;
      final results = await repo.getLanguages();
      if (mounted && results.isNotEmpty) {
        final mapped = results
            .map<Map<String, String>>((item) {
              final code = item['code']?.toString().trim() ?? '';
              final fallback = languages.firstWhere(
                (l) => l['code'] == code,
                orElse: () => const {},
              );
              final name = item['name']?.toString().trim();
              final native = (item['native_name'] ??
                      item['nativeName'] ??
                      item['native'] ??
                      fallback['native'] ??
                      name)
                  ?.toString()
                  .trim();
              return {
                'code': code,
                'name': (name != null && name.isNotEmpty)
                    ? name
                    : (fallback['name'] ?? code),
                'native': (native != null && native.isNotEmpty)
                    ? native
                    : (fallback['name'] ?? code),
                'flag': item['flag']?.toString().trim().isNotEmpty == true
                    ? item['flag'].toString()
                    : (fallback['flag'] ?? '🌐'),
              };
            })
            .where((l) => AppStrings.supportedLanguages.contains(l['code']))
            .toList();

        // Ensure all 4 supported languages remain selectable
        for (final lang in languages) {
          if (!mapped.any((m) => m['code'] == lang['code'])) {
            mapped.add(Map<String, String>.from(lang));
          }
        }

        if (mapped.isNotEmpty) {
          setState(() {
            _languageList = mapped;
            _loading = false;
          });
          return;
        }
      }
    } catch (_) {}
    if (mounted) {
      setState(() => _loading = false);
    }
  }

  Future<void> _selectLanguage(
    AppState state,
    Map<String, String> language,
  ) async {
    final code = language['code'] ?? 'en';
    final name = language['name'] ?? code;
    final ok = await state.syncLanguagePreference(code);
    if (!mounted) return;
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          ok
              ? state.trFormat('lang_changed_to', {'name': name})
              : state.tr('set_pref_save_failed'),
        ),
        backgroundColor: ok ? AppColors.blue : const Color(0xFFEF4444),
        duration: const Duration(seconds: 1),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();

    return Scaffold(
      backgroundColor: const Color(0xFFF2F4F8),
      appBar: AppBar(
        title: Text(
          state.tr('header_language'),
          style: AppTypography.heading(24),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          if (_loading)
            const Padding(
              padding: EdgeInsets.only(bottom: 12),
              child: LinearProgressIndicator(color: AppColors.orange),
            ),
          Container(
            decoration: BoxDecoration(
              color: Colors.white,
              border: Border.all(
                color: const Color(0xFFE4E7EF),
              ),
              borderRadius: BorderRadius.circular(12),
            ),
            clipBehavior: Clip.antiAlias,
            child: Column(
              children: List.generate(
                _languageList.length,
                (index) {
                  final language = _languageList[index];
                  final code = language['code'] ?? 'en';
                  final name = language['name'] ?? code;
                  final nativeLabel =
                      language['native'] ?? language['nativeName'] ?? name;
                  final flag = language['flag'] ?? '🌐';
                  final isSelected = state.language == code;

                  return Material(
                    color:
                        isSelected ? const Color(0xFFEEF1FA) : Colors.white,
                    child: InkWell(
                      onTap: _saving
                          ? null
                          : () => _selectLanguage(state, language),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 16,
                        ),
                        decoration: BoxDecoration(
                          border: index < _languageList.length - 1
                              ? const Border(
                                  bottom: BorderSide(
                                    color: Color(0xFFF2F4F8),
                                  ),
                                )
                              : null,
                        ),
                        child: Row(
                          children: [
                            Text(
                              flag,
                              style: const TextStyle(fontSize: 24),
                            ),
                            const SizedBox(width: 16),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    name,
                                    style: AppTypography.body(
                                      13,
                                      weight: FontWeight.w600,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    nativeLabel,
                                    style: AppTypography.body(
                                      10,
                                      color: AppColors.muted,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            if (isSelected)
                              Container(
                                width: 24,
                                height: 24,
                                decoration: const BoxDecoration(
                                  color: AppColors.blue,
                                  shape: BoxShape.circle,
                                ),
                                child: const Icon(
                                  Icons.check,
                                  color: Colors.white,
                                  size: 15,
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
          ),
          const SizedBox(height: 16),
          Text(
            state.tr('lang_more_soon'),
            textAlign: TextAlign.center,
            style: AppTypography.body(11, color: AppColors.muted),
          ),
          const SizedBox(height: 16),
          SizedBox(
            width: double.infinity,
            height: 48,
            child: ElevatedButton(
              onPressed: _saving
                  ? null
                  : () async {
                      setState(() => _saving = true);
                      await state.syncLanguagePreference(state.language);
                      if (!context.mounted) return;
                      setState(() => _saving = false);
                      Navigator.pop(context);
                    },
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.blue,
                foregroundColor: Colors.white,
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              child: Text(
                state.tr('btn_save'),
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
