import 'product.dart';

enum TechnicalToolType {
  pressureAdvisor,
  tkphSelector,
  locsCalculator,
  mheIntensityCalculator;

  String get apiCode {
    switch (this) {
      case TechnicalToolType.pressureAdvisor:
        return 'PRESSURE_ADVISOR';
      case TechnicalToolType.tkphSelector:
        return 'TKPH_SELECTOR';
      case TechnicalToolType.locsCalculator:
        return 'LOCS_CALCULATOR';
      case TechnicalToolType.mheIntensityCalculator:
        return 'MHE_INTENSITY_CALCULATOR';
    }
  }

  String get title {
    switch (this) {
      case TechnicalToolType.pressureAdvisor:
        return 'Pressure Advisor';
      case TechnicalToolType.tkphSelector:
        return 'TKPH Selector';
      case TechnicalToolType.locsCalculator:
        return 'LOCS Calculator';
      case TechnicalToolType.mheIntensityCalculator:
        return 'MHE Intensity Calculator';
    }
  }

  static TechnicalToolType fromCode(String? raw) {
    final normalized = (raw ?? '').trim().toUpperCase();
    if (normalized.contains('TKPH')) return TechnicalToolType.tkphSelector;
    if (normalized.contains('LOCS')) return TechnicalToolType.locsCalculator;
    if (normalized.contains('MHE')) {
      return TechnicalToolType.mheIntensityCalculator;
    }
    return TechnicalToolType.pressureAdvisor;
  }
}

enum PressureUnit {
  bar('bar'),
  psi('psi');

  final String symbol;
  const PressureUnit(this.symbol);

  static PressureUnit fromString(String? raw) {
    return (raw ?? '').trim().toLowerCase() == 'psi'
        ? PressureUnit.psi
        : PressureUnit.bar;
  }
}

class CalculatorNumericBound {
  final double? min;
  final double? max;

  const CalculatorNumericBound({this.min, this.max});

  factory CalculatorNumericBound.fromJson(Map<String, dynamic> json) {
    return CalculatorNumericBound(
      min: json['min'] is num ? (json['min'] as num).toDouble() : null,
      max: json['max'] is num ? (json['max'] as num).toDouble() : null,
    );
  }
}

class CalculatorSpecConfig {
  final bool isFormulaConfigured;
  final Map<String, List<String>> dropdownOptions;
  final Map<String, CalculatorNumericBound> bounds;
  final List<String> safetyInformation;
  final String? specificationNotes;

  const CalculatorSpecConfig({
    this.isFormulaConfigured = false,
    this.dropdownOptions = const {},
    this.bounds = const {},
    this.safetyInformation = const [],
    this.specificationNotes,
  });

  List<String> optionsFor(String fieldKey) =>
      dropdownOptions[fieldKey] ?? const [];

  CalculatorNumericBound? boundFor(String fieldKey) => bounds[fieldKey];

  factory CalculatorSpecConfig.fromJson(Map<String, dynamic> json) {
    final options = <String, List<String>>{};
    final rawOpts = json['dropdown_options'] ?? json['options'];
    if (rawOpts is Map) {
      for (final entry in rawOpts.entries) {
        if (entry.value is List) {
          options[entry.key.toString()] = (entry.value as List)
              .map((e) => e.toString().trim())
              .where((e) => e.isNotEmpty)
              .toList();
        }
      }
    }

    final bounds = <String, CalculatorNumericBound>{};
    final rawBounds = json['bounds'] ?? json['limits'];
    if (rawBounds is Map) {
      for (final entry in rawBounds.entries) {
        if (entry.value is Map) {
          bounds[entry.key.toString()] = CalculatorNumericBound.fromJson(
            Map<String, dynamic>.from(entry.value as Map),
          );
        }
      }
    }

    final rawSafety = json['safety_information'] ?? json['safety_notes'];
    final safety = rawSafety is List
        ? rawSafety
            .map((e) => e.toString().trim())
            .where((e) => e.isNotEmpty)
            .toList()
        : <String>[];

    return CalculatorSpecConfig(
      isFormulaConfigured: json['formula_configured'] == true,
      dropdownOptions: options,
      bounds: bounds,
      safetyInformation: safety,
      specificationNotes:
          (json['specification_notes'] ?? json['description'])?.toString(),
    );
  }
}

class CalculatorMetric {
  final String label;
  final String value;
  final String? unit;

  const CalculatorMetric({
    required this.label,
    required this.value,
    this.unit,
  });

  factory CalculatorMetric.fromJson(Map<String, dynamic> json) {
    return CalculatorMetric(
      label: (json['label'] ?? json['name'] ?? '').toString(),
      value: (json['value'] ?? '').toString(),
      unit: json['unit']?.toString(),
    );
  }
}

class TechnicalCalculationResult {
  final TechnicalToolType toolType;
  final String? primaryLabel;
  final String? primaryValue;
  final String? primaryUnit;
  final String? summaryText;
  final List<CalculatorMetric> metrics;
  final List<String> safetyInformation;
  final List<String> explanatoryNotes;
  final List<String> recommendationTexts;
  final List<Product> recommendedProducts;
  final bool isNoResult;

  const TechnicalCalculationResult({
    required this.toolType,
    this.primaryLabel,
    this.primaryValue,
    this.primaryUnit,
    this.summaryText,
    this.metrics = const [],
    this.safetyInformation = const [],
    this.explanatoryNotes = const [],
    this.recommendationTexts = const [],
    this.recommendedProducts = const [],
    this.isNoResult = false,
  });

  factory TechnicalCalculationResult.fromJson(
    Map<String, dynamic> json, {
    required TechnicalToolType toolType,
  }) {
    final rawMetrics = json['metrics'] ?? json['secondary_results'];
    final metrics = rawMetrics is List
        ? rawMetrics
            .whereType<Map>()
            .map((m) => CalculatorMetric.fromJson(Map<String, dynamic>.from(m)))
            .where((m) => m.label.isNotEmpty)
            .toList()
        : <CalculatorMetric>[];

    List<String> stringList(dynamic raw) {
      if (raw is! List) return const [];
      return raw
          .map((e) => e.toString().trim())
          .where((e) => e.isNotEmpty)
          .toList();
    }

    final rawProducts = json['recommended_products'] ?? json['products'];
    final products = rawProducts is List
        ? rawProducts
            .whereType<Map>()
            .map((m) => Product.fromJson(Map<String, dynamic>.from(m)))
            .toList()
        : <Product>[];

    final primaryVal =
        (json['primary_value'] ?? json['result_value'] ?? json['value'])
            ?.toString();

    final isEmpty = json['no_result'] == true ||
        ((primaryVal == null || primaryVal.trim().isEmpty) &&
            metrics.isEmpty &&
            products.isEmpty &&
            stringList(json['recommendations']).isEmpty);

    return TechnicalCalculationResult(
      toolType: toolType,
      primaryLabel:
          (json['primary_label'] ?? json['result_label'])?.toString(),
      primaryValue: primaryVal,
      primaryUnit: (json['primary_unit'] ?? json['unit'])?.toString(),
      summaryText: (json['summary'] ?? json['message'])?.toString(),
      metrics: metrics,
      safetyInformation:
          stringList(json['safety_information'] ?? json['safety_notes']),
      explanatoryNotes:
          stringList(json['explanatory_notes'] ?? json['notes']),
      recommendationTexts: stringList(json['recommendations']),
      recommendedProducts: products,
      isNoResult: isEmpty,
    );
  }
}

class SavedCalculationEntry {
  final String id;
  final TechnicalToolType toolType;
  final String toolName;
  final String createdAt;
  final String inputSummary;
  final String resultSummary;
  final Map<String, dynamic> inputs;
  final TechnicalCalculationResult? result;

  const SavedCalculationEntry({
    required this.id,
    required this.toolType,
    required this.toolName,
    required this.createdAt,
    required this.inputSummary,
    required this.resultSummary,
    required this.inputs,
    this.result,
  });

  factory SavedCalculationEntry.fromJson(Map<String, dynamic> json) {
    final toolType = TechnicalToolType.fromCode(
      (json['tool_code'] ?? json['tool_type'])?.toString(),
    );
    final rawInputs = json['inputs'];
    final inputs = rawInputs is Map
        ? Map<String, dynamic>.from(rawInputs)
        : <String, dynamic>{};

    final rawResult = json['result'];
    final parsedResult = rawResult is Map
        ? TechnicalCalculationResult.fromJson(
            Map<String, dynamic>.from(rawResult),
            toolType: toolType,
          )
        : null;

    return SavedCalculationEntry(
      id: (json['id'] ?? '').toString(),
      toolType: toolType,
      toolName: (json['tool_name'] ?? toolType.title).toString(),
      createdAt: (json['created_at'] ?? json['date'] ?? '').toString(),
      inputSummary: (json['input_summary'] ?? '').toString(),
      resultSummary: (json['result_summary'] ?? '').toString(),
      inputs: inputs,
      result: parsedResult,
    );
  }
}
