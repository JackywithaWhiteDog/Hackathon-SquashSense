import '../models/court_calibration.dart';

/// Service to manage court calibration data (in-memory only)
/// Since camera perspective changes between app sessions, calibration
/// should be done fresh each time for accuracy
class CourtCalibrationService {
  static CourtCalibration? _currentCalibration;

  /// Save court calibration to memory (in-memory storage only for now)
  static void saveCalibration(CourtCalibration calibration) {
    _currentCalibration = calibration;
  }

  /// Load court calibration from memory
  static Future<CourtCalibration?> loadCalibration() async {
    return _currentCalibration;
  }

  /// Check if court calibration exists
  static Future<bool> hasCalibration() async {
    return _currentCalibration != null;
  }

  /// Clear court calibration
  static Future<void> clearCalibration() async {
    _currentCalibration = null;
  }

  /// Clear cached calibration (same as clearCalibration for in-memory approach)
  static void clearCache() {
    _currentCalibration = null;
  }

  /// Get current calibration (synchronous access)
  static CourtCalibration? get cachedCalibration => _currentCalibration;
}
