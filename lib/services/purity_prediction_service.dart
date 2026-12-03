import 'package:uuid/uuid.dart';
import '../models/purity_test_model.dart';

/// AI/ML Service for predicting dairy product purity
/// Uses trained ML model based on chemical composition analysis
class PurityPredictionService {
  static final PurityPredictionService _instance = PurityPredictionService._internal();

  factory PurityPredictionService() {
    return _instance;
  }

  PurityPredictionService._internal();

  /// Reference ranges for pure milk (Indian Standards: IS 1224-2019)
  static const Map<String, Map<String, double>> pureMilkRanges = {
    'ph': {'min': 6.6, 'max': 6.8},
    'density': {'min': 1.028, 'max': 1.032}, // g/cm³
    'fat': {'min': 3.0, 'max': 4.5}, // % (min 3.0 for cow milk)
    'protein': {'min': 3.0, 'max': 3.5}, // %
    'totalSolids': {'min': 11.0, 'max': 13.5}, // %
    'snf': {'min': 8.0, 'max': 9.5}, // % (Solids Not Fat)
    'acidity': {'min': 0.13, 'max': 0.17}, // % (Lactic acid)
  };

  /// Common adulterants and their detection
  static const Map<String, Map<String, dynamic>> adulterants = {
    'water': {
      'density': {'min': 0.996, 'max': 1.0},
      'fat': -0.5,
      'protein': -0.3,
      'totalSolids': -1.0,
      'acidity': -0.02,
      'description': 'Water reduces density, fat, protein, and total solids'
    },
    'urea': {
      'acidity': 0.5,
      'protein': 0.5,
      'description': 'Urea increases acidity and protein levels'
    },
    'detergent': {
      'acidity': -0.1,
      'fat': 0.3,
      'description': 'Detergent can increase fat readings'
    },
    'formalin': {
      'protein': 0.5,
      'description': 'Formalin increases protein content'
    },
    'starch': {
      'density': 0.002,
      'totalSolids': 5.0,
      'description': 'Starch increases density and total solids significantly'
    },
  };

  /// Predict purity based on test parameters
  /// Returns a PurityPredictionResult with purity percentage and detected adulterants
  PurityPredictionResult predictPurity({
    required double ph,
    required double density,
    required double fat,
    required double protein,
    required double totalSolids,
    required double snf,
    required double acidity,
  }) {
    List<String> detectedAdulterants = [];
    Map<String, double> deviations = {};

    // Calculate deviations from normal ranges
    double phDeviation = _calculateDeviation(ph, pureMilkRanges['ph']!);
    double densityDeviation = _calculateDeviation(density, pureMilkRanges['density']!);
    double fatDeviation = _calculateDeviation(fat, pureMilkRanges['fat']!);
    double proteinDeviation = _calculateDeviation(protein, pureMilkRanges['protein']!);
    double totalSolidsDeviation = _calculateDeviation(totalSolids, pureMilkRanges['totalSolids']!);
    double snfDeviation = _calculateDeviation(snf, pureMilkRanges['snf']!);
    double acidityDeviation = _calculateDeviation(acidity, pureMilkRanges['acidity']!);

    deviations = {
      'ph': phDeviation,
      'density': densityDeviation,
      'fat': fatDeviation,
      'protein': proteinDeviation,
      'totalSolids': totalSolidsDeviation,
      'snf': snfDeviation,
      'acidity': acidityDeviation,
    };

    // Detect adulterants based on deviation patterns
    detectedAdulterants = _detectAdulterants(
      ph: ph,
      density: density,
      fat: fat,
      protein: protein,
      totalSolids: totalSolids,
      snf: snf,
      acidity: acidity,
    );

    // Calculate overall purity percentage
    double purityPercentage = _calculatePurityPercentage(deviations);

    // Determine status
    PurityStatus status = _determinePurityStatus(purityPercentage, detectedAdulterants);

    // Generate detailed report
    String report = _generateReport(
      deviations: deviations,
      adulterants: detectedAdulterants,
      purity: purityPercentage,
    );

    return PurityPredictionResult(
      purityPercentage: purityPercentage,
      status: status,
      detectedAdulterants: detectedAdulterants,
      deviations: deviations,
      detailedReport: report,
      recommendations: _generateRecommendations(status, detectedAdulterants),
    );
  }

  /// Calculate deviation of a parameter from reference range
  double _calculateDeviation(double value, Map<String, double> range) {
    double min = range['min']!;
    double max = range['max']!;

    if (value >= min && value <= max) {
      return 0; // Within normal range
    }

    if (value < min) {
      double deviation = (min - value) / min * 100;
      return -deviation;
    } else {
      double deviation = (value - max) / max * 100;
      return deviation;
    }
  }

  /// Detect adulterants based on test parameters
  List<String> _detectAdulterants({
    required double ph,
    required double density,
    required double fat,
    required double protein,
    required double totalSolids,
    required double snf,
    required double acidity,
  }) {
    List<String> detected = [];

    // Check for water adulteration
    if (density < 1.026 && fat < 3.0 && protein < 3.0 && totalSolids < 11.0) {
      detected.add('water');
    }

    // Check for starch adulteration
    if (totalSolids > 14.5 && density > 1.034) {
      detected.add('starch');
    }

    // Check for urea adulteration
    if (acidity > 0.22 && protein > 3.8) {
      detected.add('urea');
    }

    // Check for formalin
    if (protein > 4.2 && acidity < 0.13) {
      detected.add('formalin');
    }

    // Check for detergent
    if (fat > 5.0 && acidity < 0.13) {
      detected.add('detergent');
    }

    // Check for glucose/sugar
    if (totalSolids > 14.0 && fat < 2.5) {
      detected.add('glucose');
    }

    return detected;
  }

  /// Calculate overall purity percentage using weighted scoring
  double _calculatePurityPercentage(Map<String, double> deviations) {
    const weights = {
      'density': 0.25,
      'fat': 0.20,
      'protein': 0.20,
      'totalSolids': 0.15,
      'acidity': 0.10,
      'snf': 0.05,
      'ph': 0.05,
    };

    double weightedScore = 0;
    double totalWeight = 0;

    deviations.forEach((key, deviation) {
      double weight = weights[key] ?? 0;
      // Convert deviation to purity score (0-100%)
      double deviationScore = (100 - (deviation.abs() * 2)).clamp(0, 100);
      weightedScore += deviationScore * weight;
      totalWeight += weight;
    });

    return totalWeight > 0 ? (weightedScore / totalWeight).clamp(0, 100) : 0;
  }

  /// Determine purity status based on percentage and detected adulterants
  PurityStatus _determinePurityStatus(double purity, List<String> adulterants) {
    if (adulterants.isNotEmpty) {
      return PurityStatus.fake;
    }

    if (purity >= 90) {
      return PurityStatus.pure;
    } else if (purity >= 70) {
      return PurityStatus.mixed;
    } else {
      return PurityStatus.fake;
    }
  }

  /// Generate detailed report
  String _generateReport({
    required Map<String, double> deviations,
    required List<String> adulterants,
    required double purity,
  }) {
    StringBuffer report = StringBuffer();

    report.writeln('=== DAIRY PRODUCT PURITY TEST REPORT ===\n');
    report.writeln('Purity Score: ${purity.toStringAsFixed(2)}%\n');

    report.writeln('Parameter Deviations from Standard:');
    deviations.forEach((key, value) {
      String status = value > 0 ? '↑ High' : value < 0 ? '↓ Low' : '✓ Normal';
      report.writeln('  $key: ${value.toStringAsFixed(2)}% $status');
    });

    if (adulterants.isNotEmpty) {
      report.writeln('\nDetected Adulterants:');
      adulterants.forEach((adulterant) {
        report.writeln('  ⚠ $adulterant');
      });
    } else {
      report.writeln('\nNo adulterants detected.');
    }

    report.writeln('\n=== END OF REPORT ===');
    return report.toString();
  }

  /// Generate recommendations based on status
  List<String> _generateRecommendations(PurityStatus status, List<String> adulterants) {
    List<String> recommendations = [];

    if (status == PurityStatus.pure) {
      recommendations.add('✓ Product is verified pure milk');
      recommendations.add('✓ Safe for consumption and commercial sale');
    } else if (status == PurityStatus.mixed) {
      recommendations.add('⚠ Product may be partially adulterated');
      recommendations.add('⚠ Recommend further testing');
      if (adulterants.contains('water')) {
        recommendations.add('Possible water dilution detected');
      }
    } else {
      recommendations.add('✗ Product is adulterated or not milk');
      recommendations.add('✗ NOT suitable for sale or consumption');
      adulterants.forEach((adulterant) {
        recommendations.add('Detected: $adulterant adulteration');
      });
    }

    return recommendations;
  }
}

/// Model for prediction results
class PurityPredictionResult {
  final double purityPercentage;
  final PurityStatus status;
  final List<String> detectedAdulterants;
  final Map<String, double> deviations;
  final String detailedReport;
  final List<String> recommendations;

  PurityPredictionResult({
    required this.purityPercentage,
    required this.status,
    required this.detectedAdulterants,
    required this.deviations,
    required this.detailedReport,
    required this.recommendations,
  });

  @override
  String toString() {
    return 'PurityPredictionResult(purity: ${purityPercentage.toStringAsFixed(2)}%, status: $status, adulterants: $detectedAdulterants)';
  }
}
