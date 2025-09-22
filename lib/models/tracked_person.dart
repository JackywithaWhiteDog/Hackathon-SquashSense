import 'dart:ui';
import 'package:ultralytics_yolo/yolo_result.dart';
import 'position.dart';

/// Represents a person being tracked across multiple frames
class TrackedPerson {
  final int id;
  final List<TrackingPoint> history;
  final Color trailColor;
  DateTime lastSeen;
  double confidence;
  Rect boundingBox;

  // Movement metrics
  double totalDistance;
  MovementVector? currentMovement;

  // Configuration optimized for squash players
  static const int maxHistoryLength = 50; // Keep last 50 positions
  static const Duration maxInactiveTime = Duration(
    seconds: 5,
  ); // Increased from 2 - allow longer occlusions/missed detections

  TrackedPerson({
    required this.id,
    required this.lastSeen,
    required this.confidence,
    required this.boundingBox,
    required this.trailColor,
    this.totalDistance = 0.0,
  }) : history = [];

  /// Create a TrackedPerson from a YOLOResult
  factory TrackedPerson.fromYoloResult(
    int id,
    YOLOResult result,
    Color trailColor,
  ) {
    return TrackedPerson(
      id: id,
      lastSeen: DateTime.now(),
      confidence: result.confidence,
      boundingBox: result.normalizedBox, // Use normalized coordinates (0.0-1.0)
      trailColor: trailColor,
    );
  }

  /// Get the feet position (bottom-center of the bounding box)
  /// This represents where the person is standing on the court
  Position get centerPosition {
    // Use the latest position from history if available, otherwise calculate from bounding box
    if (history.isNotEmpty) {
      return history.last.position;
    }
    // Fallback to calculating from normalized bounding box
    return Position(
      boundingBox.left + boundingBox.width / 2, // Center horizontally
      boundingBox.bottom, // Bottom edge (feet)
    );
  }

  /// Update the person's position and metrics
  void update(YOLOResult result) {
    final now = DateTime.now();
    // Track feet position (bottom-center of bounding box) using normalized coordinates
    final newPosition = Position(
      result.normalizedBox.left +
          result.normalizedBox.width / 2, // Center horizontally
      result.normalizedBox.bottom, // Bottom edge (feet)
    );

    // Add new tracking point
    final trackingPoint = TrackingPoint(
      position: newPosition,
      timestamp: now,
      confidence: result.confidence,
    );

    history.add(trackingPoint);

    // Calculate movement if we have previous position
    if (history.length >= 2) {
      final previousPoint = history[history.length - 2];
      final timeDiff = now.difference(previousPoint.timestamp);

      currentMovement = MovementVector.fromPositions(
        previousPoint.position,
        newPosition,
        timeDiff,
      );

      // Add to total distance
      totalDistance += previousPoint.position.distanceTo(newPosition);
    }

    // Update current state
    lastSeen = now;
    confidence = result.confidence;
    boundingBox = result.normalizedBox; // Use normalized coordinates

    // Trim history if too long
    if (history.length > maxHistoryLength) {
      history.removeAt(0);
    }
  }

  /// Check if this person should be considered inactive/lost
  bool get isInactive {
    return DateTime.now().difference(lastSeen) > maxInactiveTime;
  }

  /// Get the trail positions for drawing
  List<Position> get trailPositions {
    return history.map((point) => point.position).toList();
  }

  /// Get recent trail positions (for fading effect)
  List<TrackingPoint> getRecentTrail({int maxPoints = 20}) {
    if (history.length <= maxPoints) return history;
    return history.sublist(history.length - maxPoints);
  }

  /// Get current speed in pixels per second
  double get currentSpeed => currentMovement?.speed ?? 0.0;

  /// Get current direction in radians
  double get currentDirection => currentMovement?.direction ?? 0.0;

  /// Get average speed over the entire tracking period
  double get averageSpeed {
    if (history.length < 2) return 0.0;

    final totalTime = lastSeen.difference(history.first.timestamp);
    final timeInSeconds = totalTime.inMilliseconds / 1000.0;

    return timeInSeconds > 0 ? totalDistance / timeInSeconds : 0.0;
  }

  /// Check if the person is currently moving
  bool get isMoving => currentMovement?.isSignificant() ?? false;

  /// Get real-world speed in m/s using court calibration
  double getRealWorldSpeed(dynamic courtCalibration) {
    if (currentMovement == null || courtCalibration == null) return 0.0;

    // Calculate real-world distance for the last movement
    if (history.length >= 2) {
      final previousPoint = history[history.length - 2];
      final currentPoint = history.last;

      final realWorldDistance = courtCalibration.calculateRealWorldDistance(
        previousPoint.position,
        currentPoint.position,
      );

      final timeDiff = currentPoint.timestamp.difference(
        previousPoint.timestamp,
      );
      final timeInSeconds = timeDiff.inMilliseconds / 1000.0;

      return timeInSeconds > 0 ? realWorldDistance / timeInSeconds : 0.0;
    }

    return 0.0;
  }

  /// Get total real-world distance traveled in meters
  double getTotalRealWorldDistance(dynamic courtCalibration) {
    if (history.length < 2 || courtCalibration == null) return 0.0;

    double totalDistance = 0.0;
    for (int i = 1; i < history.length; i++) {
      totalDistance += courtCalibration.calculateRealWorldDistance(
        history[i - 1].position,
        history[i].position,
      );
    }

    return totalDistance;
  }

  /// Get court zone where the person is currently located
  String getCourtZone(dynamic courtCalibration) {
    if (courtCalibration == null) return 'Unknown';
    return courtCalibration.getCourtZone(centerPosition);
  }

  /// Get average real-world speed over the entire tracking period
  double getAverageRealWorldSpeed(dynamic courtCalibration) {
    if (history.length < 2 || courtCalibration == null) return 0.0;

    final totalDistance = getTotalRealWorldDistance(courtCalibration);
    final totalTime = lastSeen.difference(history.first.timestamp);
    final timeInSeconds = totalTime.inMilliseconds / 1000.0;

    return timeInSeconds > 0 ? totalDistance / timeInSeconds : 0.0;
  }

  @override
  String toString() =>
      'TrackedPerson(id: $id, positions: ${history.length}, distance: ${totalDistance.toStringAsFixed(1)})';
}

/// Represents a single tracking point in time
class TrackingPoint {
  final Position position;
  final DateTime timestamp;
  final double confidence;

  const TrackingPoint({
    required this.position,
    required this.timestamp,
    required this.confidence,
  });

  /// Get the age of this tracking point
  Duration get age => DateTime.now().difference(timestamp);

  /// Get opacity based on age (newer points are more opaque)
  double get opacity {
    final ageInSeconds = age.inMilliseconds / 1000.0;
    final maxAge = TrackedPerson.maxInactiveTime.inSeconds.toDouble();
    return (1.0 - (ageInSeconds / maxAge)).clamp(0.1, 1.0);
  }

  @override
  String toString() =>
      'TrackingPoint(pos: $position, age: ${age.inMilliseconds}ms)';
}
