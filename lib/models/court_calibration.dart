import 'position.dart';

/// Represents a calibrated squash court with real-world dimensions
/// Uses only essential points: front wall corners and T-line (short line) endpoints
class CourtCalibration {
  final Position frontWallLeft;
  final Position frontWallRight;
  final Position shortLineLeft; // T-line left endpoint
  final Position shortLineRight; // T-line right endpoint

  // Standard squash court dimensions (in meters) - verified from official sources
  static const double courtLength =
      9.75; // Front to back wall (9750mm per Wikipedia)
  static const double courtWidth = 6.4; // Side to side (6400mm per Wikipedia)
  static const double shortLineDistance =
      5.44; // Short line distance from front wall (4.31m from back wall)

  const CourtCalibration({
    required this.frontWallLeft,
    required this.frontWallRight,
    required this.shortLineLeft,
    required this.shortLineRight,
  });

  /// Convert normalized position (0.0-1.0) to real-world court coordinates (in meters)
  Position normalizedToRealWorld(Position normalizedPos) {
    // Debug: Log input and calibration points
    print('🔍 normalizedToRealWorld Debug:');
    print(
      '  Input normalized: (${normalizedPos.x.toStringAsFixed(3)}, ${normalizedPos.y.toStringAsFixed(3)})',
    );
    print(
      '  Front wall: L(${frontWallLeft.x.toStringAsFixed(3)}, ${frontWallLeft.y.toStringAsFixed(3)}) R(${frontWallRight.x.toStringAsFixed(3)}, ${frontWallRight.y.toStringAsFixed(3)})',
    );
    print(
      '  Short line: L(${shortLineLeft.x.toStringAsFixed(3)}, ${shortLineLeft.y.toStringAsFixed(3)}) R(${shortLineRight.x.toStringAsFixed(3)}, ${shortLineRight.y.toStringAsFixed(3)})',
    );

    // Use the 4 essential points to define the court quadrilateral
    // Front wall defines one edge, T-line defines depth reference

    // Calculate court center line (front to back)
    final frontCenter = Position(
      (frontWallLeft.x + frontWallRight.x) / 2,
      (frontWallLeft.y + frontWallRight.y) / 2,
    );
    final tLineCenter = Position(
      (shortLineLeft.x + shortLineRight.x) / 2,
      (shortLineLeft.y + shortLineRight.y) / 2,
    );

    // Extrapolate back wall position from front wall and T-line
    // T-line is at 5.44m from front, back wall is at 9.75m
    final frontToTLineRatio = shortLineDistance / courtLength; // ~0.558
    final tLineToBackRatio =
        (courtLength - shortLineDistance) / courtLength; // ~0.442

    final backCenter = Position(
      tLineCenter.x +
          (tLineCenter.x - frontCenter.x) *
              (tLineToBackRatio / frontToTLineRatio),
      tLineCenter.y +
          (tLineCenter.y - frontCenter.y) *
              (tLineToBackRatio / frontToTLineRatio),
    );

    // Extrapolate back wall corners
    final frontWidth = frontWallRight.x - frontWallLeft.x;
    final frontHeight = frontWallRight.y - frontWallLeft.y;
    final tLineWidth = shortLineRight.x - shortLineLeft.x;
    final tLineHeight = shortLineRight.y - shortLineLeft.y;

    // Estimate back wall corners using perspective scaling
    final backWidthScale =
        tLineWidth / frontWidth; // How width changes with depth
    final backHeightScale = tLineHeight / frontHeight;

    final backWallLeft = Position(
      backCenter.x - (frontWidth * backWidthScale) / 2,
      backCenter.y - (frontHeight * backHeightScale) / 2,
    );
    final backWallRight = Position(
      backCenter.x + (frontWidth * backWidthScale) / 2,
      backCenter.y + (frontHeight * backHeightScale) / 2,
    );

    // Now perform bilinear interpolation within the court quadrilateral
    // Project point onto front-to-back center line to find depth
    final frontToBackX = backCenter.x - frontCenter.x;
    final frontToBackY = backCenter.y - frontCenter.y;
    final frontToPointX = normalizedPos.x - frontCenter.x;
    final frontToPointY = normalizedPos.y - frontCenter.y;

    double depth = 0.0;
    final frontToBackLength =
        frontToBackX * frontToBackX + frontToBackY * frontToBackY;
    if (frontToBackLength > 0.001) {
      depth =
          (frontToPointX * frontToBackX + frontToPointY * frontToBackY) /
          frontToBackLength;
      depth = depth.clamp(0.0, 1.0);
    }

    // Find left and right boundaries at this depth
    final leftAtDepth = Position(
      frontWallLeft.x + (backWallLeft.x - frontWallLeft.x) * depth,
      frontWallLeft.y + (backWallLeft.y - frontWallLeft.y) * depth,
    );
    final rightAtDepth = Position(
      frontWallRight.x + (backWallRight.x - frontWallRight.x) * depth,
      frontWallRight.y + (backWallRight.y - frontWallRight.y) * depth,
    );

    // Find width position (0 = left wall, 1 = right wall)
    double width = 0.5;
    final leftToRightX = rightAtDepth.x - leftAtDepth.x;
    final leftToRightY = rightAtDepth.y - leftAtDepth.y;
    final leftToRightLength =
        leftToRightX * leftToRightX + leftToRightY * leftToRightY;

    if (leftToRightLength > 0.001) {
      final leftToPointX = normalizedPos.x - leftAtDepth.x;
      final leftToPointY = normalizedPos.y - leftAtDepth.y;
      width =
          (leftToPointX * leftToRightX + leftToPointY * leftToRightY) /
          leftToRightLength;
      width = width.clamp(0.0, 1.0);
    }

    // Convert to real-world coordinates
    final realWorldX = width * courtWidth;
    final realWorldY = depth * courtLength;

    print(
      '  📊 Conversion result: depth=${depth.toStringAsFixed(3)}, width=${width.toStringAsFixed(3)}',
    );
    print(
      '  🎯 Real world: (${realWorldX.toStringAsFixed(2)}, ${realWorldY.toStringAsFixed(2)})',
    );

    return Position(realWorldX, realWorldY);
  }

  /// Calculate distance between two normalized positions in real-world meters
  double calculateRealWorldDistance(
    Position normalizedPos1,
    Position normalizedPos2,
  ) {
    final realPos1 = normalizedToRealWorld(normalizedPos1);
    final realPos2 = normalizedToRealWorld(normalizedPos2);
    final distance = realPos1.distanceTo(realPos2);

    // Debug logging
    print('🏁 Distance calculation:');
    print(
      '  Normalized1: (${normalizedPos1.x.toStringAsFixed(3)}, ${normalizedPos1.y.toStringAsFixed(3)}) -> Real: (${realPos1.x.toStringAsFixed(2)}, ${realPos1.y.toStringAsFixed(2)})',
    );
    print(
      '  Normalized2: (${normalizedPos2.x.toStringAsFixed(3)}, ${normalizedPos2.y.toStringAsFixed(3)}) -> Real: (${realPos2.x.toStringAsFixed(2)}, ${realPos2.y.toStringAsFixed(2)})',
    );
    print('  Distance: ${distance.toStringAsFixed(3)}m');

    return distance;
  }

  /// Calculate speed in m/s from normalized coordinate movement
  double calculateRealWorldSpeed(
    Position normalizedPos1,
    Position normalizedPos2,
    Duration timeDiff,
  ) {
    final distance = calculateRealWorldDistance(normalizedPos1, normalizedPos2);
    final timeInSeconds = timeDiff.inMilliseconds / 1000.0;
    final speed = timeInSeconds > 0 ? distance / timeInSeconds : 0.0;

    print('⚡ Speed calculation:');
    print(
      '  Time diff: ${timeDiff.inMilliseconds}ms (${timeInSeconds.toStringAsFixed(3)}s)',
    );
    print('  Distance: ${distance.toStringAsFixed(3)}m');
    print('  Speed: ${speed.toStringAsFixed(2)} m/s');

    return speed;
  }

  /// Check if a position is within the court boundaries
  bool isWithinCourt(Position normalizedPos) {
    final realPos = normalizedToRealWorld(normalizedPos);
    return realPos.x >= 0 &&
        realPos.x <= courtWidth &&
        realPos.y >= 0 &&
        realPos.y <= courtLength;
  }

  /// Get court zone (front, mid, back) based on real squash court layout
  String getCourtZone(Position normalizedPos) {
    final realPos = normalizedToRealWorld(normalizedPos);

    String zone;
    if (realPos.y < shortLineDistance) {
      zone = 'Front'; // 0 to 5.44m (front wall to T-line)
    } else if (realPos.y < (courtLength * 0.75)) {
      zone = 'Mid'; // 5.44m to ~7.31m (T-line to back service area)
    } else {
      zone = 'Back'; // 7.31m to 9.75m (back service area to back wall)
    }

    // Debug logging with T-line validation
    final tLineLeftReal = normalizedToRealWorld(shortLineLeft);
    final tLineRightReal = normalizedToRealWorld(shortLineRight);
    print('🏁 T-line validation:');
    print(
      '  T-line Left Real: (${tLineLeftReal.x.toStringAsFixed(2)}, ${tLineLeftReal.y.toStringAsFixed(2)})',
    );
    print(
      '  T-line Right Real: (${tLineRightReal.x.toStringAsFixed(2)}, ${tLineRightReal.y.toStringAsFixed(2)})',
    );
    print('  Expected T-line Y: ${shortLineDistance}m');

    print('🎯 Zone calculation:');
    print(
      '  Normalized: (${normalizedPos.x.toStringAsFixed(3)}, ${normalizedPos.y.toStringAsFixed(3)}) -> Real: (${realPos.x.toStringAsFixed(2)}, ${realPos.y.toStringAsFixed(2)})',
    );
    print(
      '  Zone: $zone (T-line: ${shortLineDistance}m, Back service: ${(courtLength * 0.75).toStringAsFixed(2)}m)',
    );

    return zone;
  }

  /// Serialize to JSON for storage
  Map<String, dynamic> toJson() {
    return {
      'frontWallLeft': {'x': frontWallLeft.x, 'y': frontWallLeft.y},
      'frontWallRight': {'x': frontWallRight.x, 'y': frontWallRight.y},
      'shortLineLeft': {'x': shortLineLeft.x, 'y': shortLineLeft.y},
      'shortLineRight': {'x': shortLineRight.x, 'y': shortLineRight.y},
    };
  }

  /// Create from JSON
  factory CourtCalibration.fromJson(Map<String, dynamic> json) {
    return CourtCalibration(
      frontWallLeft: Position(
        json['frontWallLeft']['x'],
        json['frontWallLeft']['y'],
      ),
      frontWallRight: Position(
        json['frontWallRight']['x'],
        json['frontWallRight']['y'],
      ),
      shortLineLeft: Position(
        json['shortLineLeft']['x'],
        json['shortLineLeft']['y'],
      ),
      shortLineRight: Position(
        json['shortLineRight']['x'],
        json['shortLineRight']['y'],
      ),
    );
  }

  @override
  String toString() => 'CourtCalibration(${courtWidth}m x ${courtLength}m)';
}
