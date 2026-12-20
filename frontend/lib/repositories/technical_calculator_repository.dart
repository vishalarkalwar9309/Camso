import '../core/analytics/analytics_service.dart';
import '../core/api/api_client.dart';
import '../models/technical_calculator.dart';

class CalculatorException implements Exception {
  final String message;
  final int statusCode;
  final bool isFormulaPending;
  final bool isInvalidInput;
  final bool isNetworkError;

  const CalculatorException(
    this.message, {
    this.statusCode = 500,
    this.isFormulaPending = false,
    this.isInvalidInput = false,
    this.isNetworkError = false,
  });

  @override
  String toString() => message;
}

class CalculationHistoryResult {
  final List<SavedCalculationEntry> entries;
  final bool isIntegrationPending;
  final String? message;

  const CalculationHistoryResult({
    required this.entries,
    this.isIntegrationPending = false,
    this.message,
  });
}

typedef TechnicalFormulaEvaluator = Future<TechnicalCalculationResult> Function(
  TechnicalToolType toolType,
  Map<String, dynamic> inputs,
);

/// Isolated calculation & history repository for technical tools 4–7.
///
/// Consumes CEAT-approved backend formulas via `/api/v1/calculators/*`
/// and keeps formula execution decoupled from UI widgets.
class TechnicalCalculatorRepository {
  final ApiClient _apiClient;
  final TechnicalFormulaEvaluator? _evaluatorOverride;

  TechnicalCalculatorRepository({
    ApiClient? apiClient,
    TechnicalFormulaEvaluator? evaluatorOverride,
  })  : _apiClient = apiClient ?? ApiClient(),
        _evaluatorOverride = evaluatorOverride;

  Future<CalculatorSpecConfig?> getSpecConfig(TechnicalToolType toolType) async {
    final res = await _apiClient.get('/calculators/${toolType.apiCode}/config');
    if (res.isSuccess && res.data is Map) {
      return CalculatorSpecConfig.fromJson(
        Map<String, dynamic>.from(res.data as Map),
      );
    }
    return null;
  }

  Future<TechnicalCalculationResult> calculate({
    required TechnicalToolType toolType,
    required Map<String, dynamic> inputs,
  }) async {
    if (_evaluatorOverride != null) {
      return _evaluatorOverride(toolType, inputs);
    }

    final res = await _apiClient.post(
      '/calculators/${toolType.apiCode}/calculate',
      body: inputs,
    );

    if (res.isSuccess && res.data is Map) {
      AnalyticsService().logCalculation(toolType.apiCode);
      return TechnicalCalculationResult.fromJson(
        Map<String, dynamic>.from(res.data as Map),
        toolType: toolType,
      );
    }

    if (res.statusCode == 404 || res.statusCode == 501) {
      throw CalculatorException(
        '${toolType.title} calculation requires the CEAT-approved formula service (/api/v1/calculators/${toolType.apiCode}/calculate), which is awaiting integration.',
        statusCode: res.statusCode,
        isFormulaPending: true,
      );
    }

    if (res.statusCode == 400 || res.statusCode == 422) {
      throw CalculatorException(
        res.errorMessage ??
            'One or more inputs are outside the approved operating range.',
        statusCode: res.statusCode,
        isInvalidInput: true,
      );
    }

    if (res.statusCode == 0 || res.statusCode == 408) {
      throw CalculatorException(
        res.errorMessage ?? 'Network connection failed during calculation.',
        statusCode: res.statusCode,
        isNetworkError: true,
      );
    }

    throw CalculatorException(
      res.errorMessage ?? 'Calculation failed (${res.statusCode}).',
      statusCode: res.statusCode,
    );
  }

  Future<CalculationHistoryResult> getHistory() async {
    final res = await _apiClient.get('/calculators/history');
    if (res.isSuccess) {
      final List<dynamic> rawList;
      if (res.data is List) {
        rawList = res.data as List;
      } else if (res.data is Map) {
        final candidate = (res.data as Map)['entries'] ??
            (res.data as Map)['history'] ??
            (res.data as Map)['data'];
        rawList = candidate is List ? candidate : const [];
      } else {
        rawList = const [];
      }

      final entries = rawList
          .whereType<Map>()
          .map(
            (m) => SavedCalculationEntry.fromJson(
              Map<String, dynamic>.from(m),
            ),
          )
          .toList();
      return CalculationHistoryResult(entries: entries);
    }

    if (res.statusCode == 404 || res.statusCode == 501) {
      return const CalculationHistoryResult(
        entries: [],
        isIntegrationPending: true,
        message:
            'Calculation history endpoint (/api/v1/calculators/history) is awaiting backend integration.',
      );
    }

    if (res.statusCode == 0 || res.statusCode == 408) {
      throw CalculatorException(
        res.errorMessage ?? 'Network error while loading calculation history.',
        statusCode: res.statusCode,
        isNetworkError: true,
      );
    }

    throw CalculatorException(
      res.errorMessage ?? 'Failed to load calculation history (${res.statusCode}).',
      statusCode: res.statusCode,
    );
  }

  Future<SavedCalculationEntry> saveCalculation({
    required TechnicalToolType toolType,
    required Map<String, dynamic> inputs,
    required TechnicalCalculationResult result,
    required String inputSummary,
    required String resultSummary,
  }) async {
    final res = await _apiClient.post(
      '/calculators/history',
      body: {
        'tool_code': toolType.apiCode,
        'tool_name': toolType.title,
        'inputs': inputs,
        'input_summary': inputSummary,
        'result_summary': resultSummary,
        'result': {
          'primary_label': result.primaryLabel,
          'primary_value': result.primaryValue,
          'primary_unit': result.primaryUnit,
          'summary': result.summaryText,
        },
      },
    );

    if (res.isSuccess) {
      final map = res.data is Map
          ? Map<String, dynamic>.from(res.data as Map)
          : <String, dynamic>{};
      return SavedCalculationEntry.fromJson({
        'tool_code': toolType.apiCode,
        'tool_name': toolType.title,
        'inputs': inputs,
        'input_summary': inputSummary,
        'result_summary': resultSummary,
        ...map,
      });
    }

    if (res.statusCode == 404 || res.statusCode == 501) {
      throw const CalculatorException(
        'Saving calculations (/api/v1/calculators/history) is awaiting backend integration.',
        statusCode: 501,
        isFormulaPending: true,
      );
    }

    throw CalculatorException(
      res.errorMessage ?? 'Unable to save calculation (${res.statusCode}).',
      statusCode: res.statusCode,
      isNetworkError: res.statusCode == 0 || res.statusCode == 408,
    );
  }
}
