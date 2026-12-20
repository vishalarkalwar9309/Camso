import 'dart:async';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';

import '../components/product_card.dart';
import '../components/search_discovery_widgets.dart';
import '../core/analytics/analytics_service.dart';
import '../core/utils/ui_feedback.dart';
import '../models/product.dart';
import '../models/search_discovery_options.dart';
import '../repositories/search_repository.dart';
import '../services/search_media_service.dart';
import '../state/app_state.dart';
import '../theme/colors.dart';
import '../theme/typography.dart';
import 'contact_support_screen.dart';

class SearchScreen extends StatefulWidget {
  final SearchRepository? searchRepository;
  final VoiceSearchService? voiceSearchService;
  final ImagePickerService? imagePickerService;

  const SearchScreen({
    super.key,
    this.searchRepository,
    this.voiceSearchService,
    this.imagePickerService,
  });

  @override
  State<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends State<SearchScreen> {
  late final SearchRepository _searchRepository;
  late final VoiceSearchService _voiceService;
  late final ImagePickerService _imagePickerService;

  final TextEditingController _controller = TextEditingController();
  Timer? _debounceTimer;

  String query = '';
  bool _isLoading = false;
  String? _errorMessage;
  List<Product> _results = [];
  String? _lastExecutedSignature;

  // Popular & Recent (loaded from backend / local persistence; never fabricated)
  List<String> recentSearches = [];
  List<String> popularSearches = [];
  String? _popularRegionLabel;
  bool _metadataLoading = true;

  // Guided Search & Search Filters options (strictly from backend/catalogue)
  SearchDiscoveryOptions _discoveryOptions = const SearchDiscoveryOptions();
  SearchFilterCriteria _activeFilters = const SearchFilterCriteria();

  // Guided Search dropdown values (retained across navigation)
  String? _guidedCategoryName;
  String? _guidedIndustry;
  String? _guidedApplication;
  String? _guidedVehicle;
  String? _guidedEquipment;
  String? _guidedValidationError;

  // Voice Search state
  bool _isListening = false;
  String _voiceDraftText = '';
  String _preVoiceQuery = '';
  String? _voiceStatusMessage;
  bool _voicePermissionDenied = false;

  // Image Search state
  PickedSearchImage? _selectedImage;
  bool _imageSearching = false;
  String? _imageErrorMessage;
  bool _imagePermissionDenied = false;
  String? _imageIntegrationPendingMsg;
  bool _showingImageResults = false;

  @override
  void initState() {
    super.initState();
    _searchRepository = widget.searchRepository ?? SearchRepository();
    _voiceService =
        widget.voiceSearchService ?? SpeechToTextVoiceSearchService();
    _imagePickerService =
        widget.imagePickerService ?? DeviceImagePickerService();
    _loadMetadata();
  }

  String? _resolvedCountryCode(AppState appState) {
    final label = _popularRegionLabel?.trim();
    if (label != null && label.isNotEmpty) return label;
    final lang = appState.language.trim().toLowerCase();
    switch (lang) {
      case 'fr':
        return 'FR';
      case 'de':
        return 'DE';
      case 'it':
        return 'IT';
      default:
        return null;
    }
  }

  Future<void> _loadMetadata() async {
    final appState = context.read<AppState>();
    try {
      if (!appState.isInitialized && appState.initFuture != null) {
        await appState.initFuture;
      }
      if (!mounted) return;
      final region = _resolvedCountryCode(appState);
      final results = await Future.wait([
        _searchRepository.getPopularSearchesWithMeta(region: region),
        _searchRepository.getRecentSearches(),
        _searchRepository.getDiscoveryOptions(
          knownProducts: appState.productItems,
          knownCategories: appState.categoryItems,
          skipCatalogueFetch:
              appState.liveCategoriesLoaded && appState.liveProductsLoaded,
        ),
      ]);

      if (!mounted) return;
      final popularData = results[0] as PopularSearchesData;
      final recent = results[1] as List<String>;
      final options = results[2] as SearchDiscoveryOptions;

      setState(() {
        popularSearches = popularData.terms;
        _popularRegionLabel = popularData.regionLabel;
        recentSearches = recent;
        _discoveryOptions = options;
        _metadataLoading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _metadataLoading = false);
    }
  }

  @override
  void dispose() {
    _debounceTimer?.cancel();
    _voiceService.cancelListening();
    _controller.dispose();
    super.dispose();
  }

  // ================================================================
  // RECENT SEARCHES
  // ================================================================

  void addToRecentSearches(String search) {
    final trimmed = search.trim();
    if (trimmed.isEmpty) return;

    _searchRepository.addRecentSearch(trimmed);
    setState(() {
      recentSearches = [
        trimmed,
        ...recentSearches.where(
          (item) => item.toLowerCase() != trimmed.toLowerCase(),
        ),
      ].take(8).toList();
    });
  }

  Future<void> _confirmAndClearRecent() async {
    if (recentSearches.isEmpty) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Clear search history?'),
        content: const Text(
          'This will remove all of your recent product searches.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.blue,
              foregroundColor: Colors.white,
            ),
            child: const Text('Clear'),
          ),
        ],
      ),
    );

    if (confirmed == true && mounted) {
      await _searchRepository.clearRecentSearches();
      if (!mounted) return;
      setState(() {
        recentSearches = [];
      });
    }
  }

  // ================================================================
  // TEXT & FILTERED SEARCH
  // ================================================================

  String _computeSearchSignature(String q, SearchFilterCriteria filters) {
    final cats = filters.categories.toList()..sort();
    final apps = filters.applicationTypes.toList()..sort();
    final eqs = filters.equipmentModels.toList()..sort();
    final vehs = filters.vehicleModels.toList()..sort();
    final inds = filters.industrySegments.toList()..sort();
    return '$q|${cats.join(",")}|${apps.join(",")}|${eqs.join(",")}|${vehs.join(",")}|${inds.join(",")}';
  }

  void handleSearch(String search) {
    final trimmed = search.trim();
    _debounceTimer?.cancel();

    setState(() {
      query = trimmed;
      _showingImageResults = false;
    });

    if (trimmed.isNotEmpty) {
      addToRecentSearches(trimmed);
    }

    _performSearch();
  }

  void _onQueryChanged(String value) {
    setState(() {
      query = value;
      _showingImageResults = false;
    });

    _debounceTimer?.cancel();
    _debounceTimer = Timer(const Duration(milliseconds: 300), () {
      _performSearch();
    });
  }

  Future<void> _performSearch({bool force = false}) async {
    final q = query.trim();
    final hasFilters = !_activeFilters.isEmpty;

    if (q.length < 2 && !hasFilters) {
      _lastExecutedSignature = null;
      if (!mounted) return;
      setState(() {
        _results = [];
        _isLoading = false;
        _errorMessage = null;
      });
      return;
    }

    final signature = _computeSearchSignature(q, _activeFilters);
    if (!force && signature == _lastExecutedSignature && _errorMessage == null) {
      return;
    }
    _lastExecutedSignature = signature;

    setState(() {
      _isLoading = true;
      _errorMessage = null;
      _showingImageResults = false;
    });

    try {
      final appState = context.read<AppState>();
      final country = _resolvedCountryCode(appState);
      final items = await _searchRepository.searchWithFilters(
        query: q,
        filters: _activeFilters,
        country: country,
      );
      if (q.isNotEmpty) {
        unawaited(AnalyticsService().logSearch(query: q, region: country));
      }
      if (!mounted) return;
      setState(() {
        _results = items;
        _isLoading = false;
      });
    } catch (e) {
      _lastExecutedSignature = null;
      if (!mounted) return;
      setState(() {
        _errorMessage = CamsoFeedback.sanitizeError(e);
        _isLoading = false;
      });
    }
  }

  void clearSearch() {
    _debounceTimer?.cancel();
    _controller.clear();
    _lastExecutedSignature = null;

    setState(() {
      query = '';
      _errorMessage = null;
      _showingImageResults = false;
    });

    _performSearch(force: true);
  }

  void selectSearch(String search) {
    _controller.text = search;
    _controller.selection = TextSelection.fromPosition(
      TextPosition(offset: search.length),
    );
    handleSearch(search);
  }

  void _applyFilters(SearchFilterCriteria next) {
    setState(() {
      _activeFilters = next;
      _showingImageResults = false;
    });
    _performSearch(force: true);
  }

  void _clearAllFilters() {
    setState(() {
      _activeFilters = const SearchFilterCriteria();
      _guidedCategoryName = null;
      _guidedIndustry = null;
      _guidedApplication = null;
      _guidedVehicle = null;
      _guidedEquipment = null;
      _guidedValidationError = null;
    });
    _performSearch(force: true);
  }

  void _openFilterSheet() {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (_) => SearchFilterSheet(
        options: _discoveryOptions,
        initialCriteria: _activeFilters,
        onApply: _applyFilters,
      ),
    );
  }

  // ================================================================
  // GUIDED SEARCH HANDLERS
  // ================================================================

  void _onGuidedCategoryChanged(String? value) {
    setState(() {
      _guidedCategoryName = value;
      _guidedValidationError = null;

      final validInds = _discoveryOptions.availableIndustrySegments(
        categoryName: value,
        applicationType: _guidedApplication,
      );
      if (_guidedIndustry != null && !validInds.contains(_guidedIndustry)) {
        _guidedIndustry = null;
      }

      final validApps = _discoveryOptions.availableApplicationTypes(
        categoryName: value,
        industrySegment: _guidedIndustry,
        vehicleModel: _guidedVehicle,
      );
      if (_guidedApplication != null && !validApps.contains(_guidedApplication)) {
        _guidedApplication = null;
      }

      final validVehs = _discoveryOptions.availableVehicleModels(
        categoryName: value,
        applicationType: _guidedApplication,
        industrySegment: _guidedIndustry,
      );
      if (_guidedVehicle != null && !validVehs.contains(_guidedVehicle)) {
        _guidedVehicle = null;
      }

      final validEq = _discoveryOptions.availableEquipmentModels(
        categoryName: value,
        applicationType: _guidedApplication,
        vehicleModel: _guidedVehicle,
        industrySegment: _guidedIndustry,
      );
      if (_guidedEquipment != null && !validEq.contains(_guidedEquipment)) {
        _guidedEquipment = null;
      }
    });
  }

  void _onGuidedIndustryChanged(String? value) {
    setState(() {
      _guidedIndustry = value;
      _guidedValidationError = null;

      final validApps = _discoveryOptions.availableApplicationTypes(
        categoryName: _guidedCategoryName,
        industrySegment: value,
        vehicleModel: _guidedVehicle,
      );
      if (_guidedApplication != null && !validApps.contains(_guidedApplication)) {
        _guidedApplication = null;
      }

      final validEq = _discoveryOptions.availableEquipmentModels(
        categoryName: _guidedCategoryName,
        applicationType: _guidedApplication,
        vehicleModel: _guidedVehicle,
        industrySegment: value,
      );
      if (_guidedEquipment != null && !validEq.contains(_guidedEquipment)) {
        _guidedEquipment = null;
      }
    });
  }

  void _onGuidedApplicationChanged(String? value) {
    setState(() {
      _guidedApplication = value;
      _guidedValidationError = null;

      final validEq = _discoveryOptions.availableEquipmentModels(
        categoryName: _guidedCategoryName,
        applicationType: value,
        vehicleModel: _guidedVehicle,
        industrySegment: _guidedIndustry,
      );
      if (_guidedEquipment != null && !validEq.contains(_guidedEquipment)) {
        _guidedEquipment = null;
      }
    });
  }

  void _submitGuidedSearch() {
    final hasAny = _guidedCategoryName != null ||
        _guidedIndustry != null ||
        _guidedApplication != null ||
        _guidedVehicle != null ||
        _guidedEquipment != null;

    if (!hasAny) {
      setState(() {
        _guidedValidationError =
            'Please select at least one guided search option to continue.';
      });
      return;
    }

    final catId = _discoveryOptions.categoryIdForName(_guidedCategoryName);

    setState(() {
      _guidedValidationError = null;
      _activeFilters = SearchFilterCriteria(
        categories: {if (catId != null && catId.isNotEmpty) catId},
        applicationTypes: {
          if (_guidedApplication != null) _guidedApplication!,
        },
        equipmentModels: {
          if (_guidedEquipment != null) _guidedEquipment!,
        },
        vehicleModels: {
          if (_guidedVehicle != null) _guidedVehicle!,
        },
        industrySegments: {
          if (_guidedIndustry != null) _guidedIndustry!,
        },
      );
      _showingImageResults = false;
    });

    _performSearch(force: true);
  }

  void _resetGuidedSearch() {
    setState(() {
      _guidedCategoryName = null;
      _guidedIndustry = null;
      _guidedApplication = null;
      _guidedVehicle = null;
      _guidedEquipment = null;
      _guidedValidationError = null;
    });
  }

  // ================================================================
  // VOICE SEARCH HANDLERS
  // ================================================================

  Future<void> _startVoiceSearch() async {
    if (_isListening) {
      await _stopVoiceListening();
      return;
    }

    setState(() {
      _preVoiceQuery = _controller.text;
      _voiceDraftText = '';
      _voiceStatusMessage = null;
      _voicePermissionDenied = false;
    });

    final status = await _voiceService.initialize(
      onStatus: (s) {
        if (!mounted) return;
        if (s == 'done' || s == 'notListening') {
          if (_isListening) {
            _finishVoiceListening();
          }
        }
      },
      onError: (err) {
        if (!mounted) return;
        setState(() {
          _isListening = false;
          _voiceStatusMessage =
              'Speech recognition error ($err). You can type or try again.';
        });
      },
    );

    if (!mounted) return;

    if (status == VoiceInitStatus.permissionDenied) {
      setState(() {
        _isListening = false;
        _voicePermissionDenied = true;
        _voiceStatusMessage =
            'Microphone permission was denied. Allow microphone access in settings to use voice search.';
      });
      return;
    }

    if (status == VoiceInitStatus.unavailable) {
      setState(() {
        _isListening = false;
        _voicePermissionDenied = false;
        _voiceStatusMessage =
            'Voice search is not supported or unavailable on this device.';
      });
      return;
    }

    setState(() {
      _isListening = true;
    });

    await _voiceService.startListening(
      onResult: (words, isFinal) {
        if (!mounted) return;
        setState(() {
          _voiceDraftText = words;
          if (words.trim().isNotEmpty) {
            _controller.text = words;
            _controller.selection = TextSelection.fromPosition(
              TextPosition(offset: words.length),
            );
            query = words;
          }
        });
        if (isFinal) {
          _finishVoiceListening();
        }
      },
    );
  }

  Future<void> _stopVoiceListening() async {
    await _voiceService.stopListening();
    _finishVoiceListening();
  }

  void _finishVoiceListening() {
    if (!mounted) return;
    final recognized = _voiceDraftText.trim();
    setState(() {
      _isListening = false;
      if (recognized.isEmpty) {
        _voiceStatusMessage =
            'No speech was recognized. Tap the microphone to try again.';
      } else {
        _controller.text = recognized;
        _controller.selection = TextSelection.fromPosition(
          TextPosition(offset: recognized.length),
        );
        query = recognized;
        _voiceStatusMessage =
            'Voice text captured. Review or edit the query, then tap Search.';
      }
    });
  }

  Future<void> _cancelVoiceListening() async {
    await _voiceService.cancelListening();
    if (!mounted) return;
    setState(() {
      _isListening = false;
      _voiceDraftText = '';
      _voiceStatusMessage = null;
      _controller.text = _preVoiceQuery;
      query = _preVoiceQuery;
    });
  }

  void _searchRecognizedVoice() async {
    await _voiceService.stopListening();
    if (!mounted) return;
    final recognized = (_voiceDraftText.trim().isNotEmpty
            ? _voiceDraftText
            : _controller.text)
        .trim();
    setState(() {
      _isListening = false;
      _voiceStatusMessage = null;
    });
    if (recognized.isNotEmpty) {
      _controller.text = recognized;
      handleSearch(recognized);
    }
  }

  // ================================================================
  // IMAGE SEARCH HANDLERS
  // ================================================================

  void _openImageSourceSheet() {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (sheetContext) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Image Search',
                  style: AppTypography.heading(20, color: AppColors.blue),
                ),
                const SizedBox(height: 6),
                Text(
                  'Select a tire, track, or product photo to search.',
                  style: AppTypography.body(12, color: AppColors.body),
                ),
                const SizedBox(height: 14),
                ListTile(
                  leading: Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: AppColors.lightBlue,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Icon(
                      Icons.photo_library_outlined,
                      color: AppColors.blue,
                    ),
                  ),
                  title: Text(
                    'Choose from Gallery',
                    style: AppTypography.body(14, weight: FontWeight.w600),
                  ),
                  onTap: () {
                    Navigator.pop(sheetContext);
                    _pickImage(ImageSource.gallery);
                  },
                ),
                ListTile(
                  leading: Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: AppColors.orange.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Icon(
                      Icons.camera_alt_outlined,
                      color: AppColors.orange,
                    ),
                  ),
                  title: Text(
                    'Take Photo with Camera',
                    style: AppTypography.body(14, weight: FontWeight.w600),
                  ),
                  onTap: () {
                    Navigator.pop(sheetContext);
                    _pickImage(ImageSource.camera);
                  },
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Future<void> _pickImage(ImageSource source) async {
    try {
      final picked = await _imagePickerService.pickImage(source);
      if (!mounted || picked == null) return;
      setState(() {
        _selectedImage = picked;
        _imageErrorMessage = null;
        _imagePermissionDenied = false;
        _imageIntegrationPendingMsg = null;
        _showingImageResults = false;
      });
    } on ImagePickException catch (e) {
      if (!mounted) return;
      setState(() {
        _imageErrorMessage = e.message;
        _imagePermissionDenied =
            e.reason == ImagePickFailureReason.permissionDenied;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _imageErrorMessage = 'Unable to pick image: $e';
        _imagePermissionDenied = false;
      });
    }
  }

  void _removeSelectedImage() {
    setState(() {
      _selectedImage = null;
      _imageErrorMessage = null;
      _imagePermissionDenied = false;
      _imageIntegrationPendingMsg = null;
      if (_showingImageResults) {
        _showingImageResults = false;
        _results = [];
      }
    });
  }

  Future<void> _submitImageSearch() async {
    final img = _selectedImage;
    if (img == null) return;

    setState(() {
      _imageSearching = true;
      _imageErrorMessage = null;
      _imageIntegrationPendingMsg = null;
      _errorMessage = null;
    });

    try {
      final res = await _searchRepository.searchByImage(
        bytes: img.bytes,
        filename: img.filename,
      );
      if (!mounted) return;
      setState(() {
        _imageSearching = false;
        if (res.isIntegrationPending) {
          _imageIntegrationPendingMsg = res.message;
          _showingImageResults = false;
        } else if (res.items.isEmpty && res.manualSearchSuggested) {
          _results = const [];
          _showingImageResults = false;
          _imageIntegrationPendingMsg = res.message;
          if (res.extractedTerms.isNotEmpty) {
            final termText = res.extractedTerms.join(' ');
            _controller.text = termText;
            query = termText;
          }
        } else {
          _results = res.items;
          _showingImageResults = true;
          if (res.extractedTerms.isNotEmpty) {
            unawaited(
              AnalyticsService().logSearch(
                query: res.extractedTerms.join(' '),
                region: _resolvedCountryCode(context.read<AppState>()),
              ),
            );
          }
        }
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _imageSearching = false;
        _imageErrorMessage = CamsoFeedback.sanitizeError(e);
      });
    }
  }

  // ================================================================
  // BUILD
  // ================================================================

  @override
  Widget build(BuildContext context) {
    final appState = context.watch<AppState>();
    final showResults =
        _showingImageResults || query.trim().length >= 2 || !_activeFilters.isEmpty;

    return Scaffold(
      backgroundColor: AppColors.bg,
      body: SafeArea(
        child: Column(
          children: [
            // ======================================================
            // HEADER
            // ======================================================
            Container(
              width: double.infinity,
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
              color: AppColors.blue,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    appState.tr('header_search'),
                    style: AppTypography.heading(
                      28,
                      color: Colors.white,
                      weight: FontWeight.w800,
                    ).copyWith(letterSpacing: 1.5),
                  ),
                  const SizedBox(height: 14),

                  // ------------------------------------------------
                  // SEARCH FIELD + VOICE + IMAGE CONTROLS
                  // ------------------------------------------------
                  Container(
                    height: 52,
                    padding: const EdgeInsets.only(left: 12, right: 6),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Row(
                      children: [
                        InkWell(
                          onTap: () => handleSearch(_controller.text),
                          borderRadius: BorderRadius.circular(12),
                          child: const Padding(
                            padding: EdgeInsets.all(6),
                            child: Icon(
                              Icons.search,
                              size: 19,
                              color: AppColors.muted,
                            ),
                          ),
                        ),
                        const SizedBox(width: 4),
                        Expanded(
                          child: TextField(
                            controller: _controller,
                            autofocus: true,
                            textInputAction: TextInputAction.search,
                            onChanged: _onQueryChanged,
                            onSubmitted: handleSearch,
                            style: AppTypography.body(
                              13,
                              color: const Color(0xFF333333),
                            ),
                            decoration: InputDecoration(
                              border: InputBorder.none,
                              hintText: 'Search products, PID or size',
                              hintStyle: AppTypography.body(
                                12,
                                color: AppColors.muted,
                              ),
                              contentPadding: EdgeInsets.zero,
                            ),
                          ),
                        ),
                        if (query.isNotEmpty)
                          IconButton(
                            onPressed: clearSearch,
                            tooltip: 'Clear search text',
                            padding: EdgeInsets.zero,
                            constraints: const BoxConstraints(
                              minWidth: 32,
                              minHeight: 32,
                            ),
                            icon: const Icon(
                              Icons.close,
                              size: 17,
                              color: AppColors.muted,
                            ),
                          ),
                        IconButton(
                          onPressed: _startVoiceSearch,
                          tooltip: 'Voice search',
                          padding: EdgeInsets.zero,
                          constraints: const BoxConstraints(
                            minWidth: 34,
                            minHeight: 34,
                          ),
                          icon: Icon(
                            _isListening ? Icons.mic : Icons.mic_none,
                            size: 20,
                            color: _isListening
                                ? AppColors.orange
                                : AppColors.blue,
                          ),
                        ),
                        IconButton(
                          onPressed: _openImageSourceSheet,
                          tooltip: 'Image search',
                          padding: EdgeInsets.zero,
                          constraints: const BoxConstraints(
                            minWidth: 34,
                            minHeight: 34,
                          ),
                          icon: Icon(
                            Icons.camera_alt_outlined,
                            size: 20,
                            color: _selectedImage != null
                                ? AppColors.orange
                                : AppColors.blue,
                          ),
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 10),

                  // ------------------------------------------------
                  // FILTERS BUTTON + ACTIVE FILTER CHIPS BAR
                  // ------------------------------------------------
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        InkWell(
                          onTap: _openFilterSheet,
                          borderRadius: BorderRadius.circular(20),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 7,
                            ),
                            decoration: BoxDecoration(
                              color: _activeFilters.isEmpty
                                  ? Colors.white.withValues(alpha: 0.16)
                                  : AppColors.orange,
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(
                                  Icons.tune,
                                  size: 15,
                                  color: Colors.white,
                                ),
                                const SizedBox(width: 6),
                                Text(
                                  _activeFilters.isEmpty
                                      ? 'Filters'
                                      : 'Filters (${_activeFilters.totalCount})',
                                  style: AppTypography.body(
                                    12,
                                    color: Colors.white,
                                    weight: FontWeight.w600,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        ..._buildActiveFilterChips(),
                        if (!_activeFilters.isEmpty) ...[
                          const SizedBox(width: 8),
                          TextButton(
                            onPressed: _clearAllFilters,
                            style: TextButton.styleFrom(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 6,
                              ),
                              minimumSize: Size.zero,
                              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                            ),
                            child: Text(
                              'Reset Filters',
                              style: AppTypography.body(
                                12,
                                color: Colors.white,
                                weight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
            ),

            Container(height: 2, color: AppColors.orange),

            // ======================================================
            // CONTENT
            // ======================================================
            Expanded(
              child: ListView(
                padding: const EdgeInsets.all(20),
                children: [
                  VoiceListeningCard(
                    isListening: _isListening,
                    recognizedText: _voiceDraftText,
                    statusMessage: _voiceStatusMessage,
                    isPermissionDenied: _voicePermissionDenied,
                    onStop: _stopVoiceListening,
                    onCancel: _cancelVoiceListening,
                    onSearchRecognized: _searchRecognizedVoice,
                    onDismissStatus: () {
                      setState(() {
                        _voiceStatusMessage = null;
                        _voicePermissionDenied = false;
                      });
                    },
                  ),
                  ImageSearchPreviewCard(
                    image: _selectedImage,
                    errorMessage: _imageErrorMessage,
                    isPermissionDenied: _imagePermissionDenied,
                    isSubmitting: _imageSearching,
                    integrationPendingMessage: _imageIntegrationPendingMsg,
                    onReplace: _openImageSourceSheet,
                    onRemove: _removeSelectedImage,
                    onSubmit: _submitImageSearch,
                    onDismissError: () {
                      setState(() {
                        _imageErrorMessage = null;
                        _imagePermissionDenied = false;
                      });
                    },
                  ),
                  if (_isLoading || _imageSearching)
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 48),
                      child: Center(
                        child: Column(
                          children: [
                            CircularProgressIndicator(strokeWidth: 3),
                            SizedBox(height: 14),
                            Text(
                              'Searching CAMSO catalogue...',
                              style: TextStyle(color: AppColors.muted),
                            ),
                          ],
                        ),
                      ),
                    )
                  else if (_errorMessage != null)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 24),
                      child: Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: const Color(0xFFFEF2F2),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: const Color(0xFFFCA5A5)),
                        ),
                        child: Column(
                          children: [
                            const Icon(
                              Icons.error_outline,
                              color: Color(0xFFDC2626),
                              size: 32,
                            ),
                            const SizedBox(height: 8),
                            Text(
                              _errorMessage!,
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                color: Color(0xFF991B1B),
                                fontSize: 13,
                              ),
                            ),
                            const SizedBox(height: 12),
                            ElevatedButton(
                              onPressed: () => _performSearch(force: true),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: AppColors.blue,
                                foregroundColor: Colors.white,
                              ),
                              child: const Text('Retry Search'),
                            ),
                          ],
                        ),
                      ),
                    )
                  else if (showResults && _results.isNotEmpty)
                    _buildResults(_results)
                  else if (showResults && _results.isEmpty)
                    _buildNoResults(context, query)
                  else
                    _buildDefaultContent(context),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  List<Widget> _buildActiveFilterChips() {
    final chips = <Widget>[];

    void addChip(String label, VoidCallback onRemove) {
      chips.add(
        Padding(
          padding: const EdgeInsets.only(left: 8),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(20),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 160),
                  child: Text(
                    label,
                    overflow: TextOverflow.ellipsis,
                    style: AppTypography.body(
                      11,
                      color: AppColors.blue,
                      weight: FontWeight.w600,
                    ),
                  ),
                ),
                const SizedBox(width: 4),
                InkWell(
                  onTap: onRemove,
                  child: const Icon(
                    Icons.close,
                    size: 14,
                    color: AppColors.muted,
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    for (final catId in _activeFilters.categories) {
      final label = _discoveryOptions.categoryNameForId(catId) ?? catId;
      addChip(label, () {
        final next = Set<String>.from(_activeFilters.categories)..remove(catId);
        _applyFilters(_activeFilters.copyWith(categories: next));
      });
    }
    for (final app in _activeFilters.applicationTypes) {
      addChip(app, () {
        final next = Set<String>.from(_activeFilters.applicationTypes)
          ..remove(app);
        _applyFilters(_activeFilters.copyWith(applicationTypes: next));
      });
    }
    for (final eq in _activeFilters.equipmentModels) {
      addChip(eq, () {
        final next = Set<String>.from(_activeFilters.equipmentModels)
          ..remove(eq);
        _applyFilters(_activeFilters.copyWith(equipmentModels: next));
      });
    }
    for (final veh in _activeFilters.vehicleModels) {
      addChip(veh, () {
        final next = Set<String>.from(_activeFilters.vehicleModels)
          ..remove(veh);
        _applyFilters(_activeFilters.copyWith(vehicleModels: next));
      });
    }
    for (final ind in _activeFilters.industrySegments) {
      addChip(ind, () {
        final next = Set<String>.from(_activeFilters.industrySegments)
          ..remove(ind);
        _applyFilters(_activeFilters.copyWith(industrySegments: next));
      });
    }

    return chips;
  }

  // ================================================================
  // DEFAULT CONTENT
  // ================================================================

  Widget _buildDefaultContent(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // RECENT SEARCHES (with confirmation clear & empty state)
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            _sectionTitle('RECENT SEARCHES'),
            if (recentSearches.isNotEmpty)
              TextButton(
                onPressed: _confirmAndClearRecent,
                style: TextButton.styleFrom(
                  padding: EdgeInsets.zero,
                  minimumSize: Size.zero,
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                child: Text(
                  'Clear all',
                  style: AppTypography.body(11, color: AppColors.orange),
                ),
              ),
          ],
        ),
        const SizedBox(height: 10),
        if (recentSearches.isEmpty)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: AppColors.border),
            ),
            child: Text(
              'No recent searches yet. Searches you run will appear here.',
              style: AppTypography.body(12, color: AppColors.muted),
            ),
          )
        else
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: recentSearches.map((search) {
              return GestureDetector(
                onTap: () => selectSearch(search),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 9,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: AppColors.border),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Icons.history,
                        size: 13,
                        color: AppColors.muted,
                      ),
                      const SizedBox(width: 7),
                      Text(
                        search,
                        style: AppTypography.body(
                          12,
                          color: const Color(0xFF333333),
                        ),
                      ),
                    ],
                  ),
                ),
              );
            }).toList(),
          ),

        const SizedBox(height: 24),

        // GUIDED SEARCH (5 dropdown selectors)
        GuidedSearchSection(
          options: _discoveryOptions,
          selectedCategoryName: _guidedCategoryName,
          selectedIndustrySegment: _guidedIndustry,
          selectedApplicationType: _guidedApplication,
          selectedVehicleModel: _guidedVehicle,
          selectedEquipmentModel: _guidedEquipment,
          validationError: _guidedValidationError,
          onCategoryChanged: _onGuidedCategoryChanged,
          onIndustryChanged: _onGuidedIndustryChanged,
          onApplicationChanged: _onGuidedApplicationChanged,
          onVehicleChanged: (val) => setState(() {
            _guidedVehicle = val;
            _guidedValidationError = null;
          }),
          onEquipmentChanged: (val) => setState(() {
            _guidedEquipment = val;
            _guidedValidationError = null;
          }),
          onSubmit: _submitGuidedSearch,
          onReset: _resetGuidedSearch,
        ),

        const SizedBox(height: 24),

        // POPULAR SEARCHES
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            _sectionTitle(
              _popularRegionLabel != null && _popularRegionLabel!.isNotEmpty
                  ? 'POPULAR IN ${_popularRegionLabel!.toUpperCase()}'
                  : 'POPULAR',
            ),
          ],
        ),
        const SizedBox(height: 10),
        if (_metadataLoading)
          const SizedBox(
            height: 28,
            child: Center(
              child: SizedBox(
                width: 18,
                height: 18,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
            ),
          )
        else if (popularSearches.isEmpty)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: AppColors.border),
            ),
            child: Text(
              'No popular searches available right now.',
              style: AppTypography.body(12, color: AppColors.muted),
            ),
          )
        else
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: popularSearches.map((search) {
              return GestureDetector(
                onTap: () => selectSearch(search),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 15,
                    vertical: 9,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.lightBlue,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    search,
                    style: AppTypography.body(
                      11,
                      color: AppColors.blue,
                      weight: FontWeight.w600,
                    ),
                  ),
                ),
              );
            }).toList(),
          ),
      ],
    );
  }

  // ================================================================
  // SEARCH RESULTS
  // ================================================================

  Widget _buildResults(List<Product> results) {
    final headerText = _showingImageResults
        ? '${results.length} image search result${results.length != 1 ? 's' : ''}'
        : query.trim().length >= 2
            ? '${results.length} result${results.length != 1 ? 's' : ''} for "${query.trim()}"'
            : '${results.length} matching product${results.length != 1 ? 's' : ''}';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          headerText,
          style: AppTypography.body(12, color: AppColors.body),
        ),
        const SizedBox(height: 16),
        Column(
          children: results.map((product) {
            return Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: ProductCard(product: product, compact: true),
            );
          }).toList(),
        ),
      ],
    );
  }

  // ================================================================
  // NO RESULTS
  // ================================================================

  Widget _buildNoResults(BuildContext context, String search) {
    final message = search.trim().isNotEmpty
        ? 'No results found for "${search.trim()}"'
        : 'No products match the selected filters';

    return Padding(
      padding: const EdgeInsets.only(top: 48),
      child: Column(
        children: [
          Container(
            width: 64,
            height: 64,
            decoration: const BoxDecoration(
              color: AppColors.lightBlue,
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.search_off,
              size: 30,
              color: AppColors.blue,
            ),
          ),
          const SizedBox(height: 16),
          Text(
            message,
            textAlign: TextAlign.center,
            style: AppTypography.body(14, weight: FontWeight.w600),
          ),
          const SizedBox(height: 7),
          Text(
            !_activeFilters.isEmpty
                ? 'Try adjusting or resetting your active search filters.'
                : 'Try another product name, PID or size.',
            textAlign: TextAlign.center,
            style: AppTypography.body(11, color: AppColors.muted),
          ),
          const SizedBox(height: 20),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            alignment: WrapAlignment.center,
            children: [
              if (!_activeFilters.isEmpty)
                OutlinedButton(
                  onPressed: _clearAllFilters,
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppColors.blue,
                    side: const BorderSide(color: AppColors.blue),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  child: const Text('Reset Filters'),
                ),
              SizedBox(
                height: 42,
                child: ElevatedButton(
                  onPressed: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => const ContactSupportScreen(),
                      ),
                    );
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.blue,
                    foregroundColor: Colors.white,
                    elevation: 0,
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  child: Text(
                    'CONTACT SUPPORT',
                    style: AppTypography.body(
                      11,
                      color: Colors.white,
                      weight: FontWeight.w600,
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

  Widget _sectionTitle(String title) {
    return Text(
      title,
      style: AppTypography.body(
        11,
        color: AppColors.muted,
        weight: FontWeight.w700,
      ).copyWith(letterSpacing: 1.2),
    );
  }
}
