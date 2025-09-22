import 'dart:math';
import 'package:flutter/material.dart';
import 'package:ultralytics_yolo/yolo_result.dart';
import '../models/tracked_person.dart';
import '../models/position.dart';
import '../models/heatmap_data.dart';
import '../models/court_calibration.dart';

/// Service responsible for tracking persons across multiple frames
class PersonTracker {
  final List<TrackedPerson> _trackedPersons = [];
  int _nextId = 1;

  // Heatmap for tracking player activity patterns
  final HeatmapData _heatmapData = HeatmapData();
  CourtCalibration? _courtCalibration;

  // Configuration parameters optimized for fast-moving squash players
  static const double maxMatchingDistance =
      0.35; // Back to normalized coordinates (0.0-1.0) - was 100.0 for pixel coords
  static const double confidenceThreshold =
      0.3; // Lowered from 0.5 - fast movement reduces confidence
  static final List<Color> trailColors = [
    Colors.red,
    Colors.blue,
    Colors.green,
    Colors.orange,
    Colors.purple,
    Colors.cyan,
    Colors.yellow,
    Colors.pink,
  ];

  /// Get all currently tracked persons
  List<TrackedPerson> get trackedPersons {
    return List.from(_trackedPersons);
  }

  /// Get the count of actively tracked persons
  int get activePersonCount => _trackedPersons.length;

  /// Update tracking with new YOLO detection results
  void updateTracking(List<YOLOResult> personDetections) {
    // Filter detections by confidence
    final validDetections = personDetections
        .where((detection) => detection.confidence >= confidenceThreshold)
        .toList();

    // Remove inactive persons
    _removeInactivePersons();

    if (validDetections.isEmpty) {
      return;
    }

    // Match existing persons with new detections
    final matches = _matchDetectionsToPersons(validDetections);

    // Update matched persons and collect heatmap data
    for (final match in matches.entries) {
      final person = match.key;
      final detection = match.value;
      person.update(detection);
      _addToHeatmap(person);
    }

    // Create new persons for unmatched detections
    final unmatchedDetections = validDetections
        .where((detection) => !matches.values.contains(detection))
        .toList();

    for (final detection in unmatchedDetections) {
      _createNewPerson(detection);
    }
  }

  /// Match new detections to existing tracked persons using distance-based algorithm
  Map<TrackedPerson, YOLOResult> _matchDetectionsToPersons(
    List<YOLOResult> detections,
  ) {
    final Map<TrackedPerson, YOLOResult> matches = {};
    final List<YOLOResult> availableDetections = List.from(detections);
    final List<TrackedPerson> availablePersons = List.from(_trackedPersons);

    // Calculate all possible matches with distances
    final List<_MatchCandidate> candidates = [];

    for (final person in availablePersons) {
      for (final detection in availableDetections) {
        final distance = _calculateMatchingDistance(person, detection);
        if (distance <= maxMatchingDistance) {
          candidates.add(_MatchCandidate(person, detection, distance));
        }
      }
    }

    // Sort candidates by distance (best matches first)
    candidates.sort((a, b) => a.distance.compareTo(b.distance));

    // Assign matches greedily (closest first, ensuring one-to-one mapping)
    for (final candidate in candidates) {
      if (availablePersons.contains(candidate.person) &&
          availableDetections.contains(candidate.detection)) {
        matches[candidate.person] = candidate.detection;
        availablePersons.remove(candidate.person);
        availableDetections.remove(candidate.detection);
      }
    }

    return matches;
  }

  /// Calculate matching distance between a tracked person and a detection
  double _calculateMatchingDistance(
    TrackedPerson person,
    YOLOResult detection,
  ) {
    // Use feet position (bottom-center) for more accurate tracking with normalized coordinates
    final detectionFeetPosition = Position(
      detection.normalizedBox.left +
          detection.normalizedBox.width / 2, // Center horizontally
      detection.normalizedBox.bottom, // Bottom edge (feet)
    );

    // For fast-moving players, predict where the person should be based on their movement
    Position predictedPosition = person.centerPosition;

    if (person.currentMovement != null && person.history.length >= 2) {
      // Estimate time since last update (assuming ~15 FPS)
      final estimatedTimeDelta = Duration(milliseconds: 67); // 1/15 second
      final timeInSeconds = estimatedTimeDelta.inMilliseconds / 1000.0;

      // Predict next position based on current velocity
      predictedPosition = Position(
        person.centerPosition.x +
            (person.currentMovement!.velocity.x * timeInSeconds),
        person.centerPosition.y +
            (person.currentMovement!.velocity.y * timeInSeconds),
      );
    }

    // Calculate distance to both current and predicted positions (using feet positions)
    final currentDistance = person.centerPosition.distanceTo(
      detectionFeetPosition,
    );
    final predictedDistance = predictedPosition.distanceTo(
      detectionFeetPosition,
    );

    // Use the shorter distance (better match)
    final positionDistance = currentDistance < predictedDistance
        ? currentDistance
        : predictedDistance;

    // Secondary factor: bounding box size similarity
    final sizeRatio = _calculateSizeSimilarity(
      person.boundingBox,
      detection.normalizedBox, // Use normalized coordinates for consistency
    );

    // Combine factors (position distance weighted more heavily for fast movement)
    final finalDistance = positionDistance * 0.8 + (1.0 - sizeRatio) * 0.2;

    return finalDistance;
  }

  /// Calculate similarity between two bounding box sizes (returns 0-1, where 1 is identical)
  double _calculateSizeSimilarity(Rect box1, Rect box2) {
    final area1 = box1.width * box1.height;
    final area2 = box2.width * box2.height;

    if (area1 == 0 || area2 == 0) return 0.0;

    final ratio = min(area1, area2) / max(area1, area2);
    return ratio;
  }

  /// Create a new tracked person from a detection
  void _createNewPerson(YOLOResult detection) {
    final color = trailColors[(_nextId - 1) % trailColors.length];
    final person = TrackedPerson.fromYoloResult(_nextId++, detection, color);

    // Add initial tracking point
    person.update(detection);
    _addToHeatmap(person);

    _trackedPersons.add(person);
  }

  /// Remove persons that haven't been seen recently
  void _removeInactivePersons() {
    _trackedPersons.removeWhere((person) => person.isInactive);
  }

  /// Clear all tracked persons
  void clearTracking() {
    _trackedPersons.clear();
    _nextId = 1;
  }

  /// Get tracking statistics
  TrackingStats getTrackingStats() {
    return TrackingStats(
      totalTracked: _trackedPersons.length,
      activeMoving: _trackedPersons.where((p) => p.isMoving).length,
      averageSpeed: _trackedPersons.isEmpty
          ? 0.0
          : _trackedPersons.map((p) => p.currentSpeed).reduce((a, b) => a + b) /
                _trackedPersons.length,
      totalDistance: _trackedPersons.fold(
        0.0,
        (sum, p) => sum + p.totalDistance,
      ),
    );
  }

  // HEATMAP FUNCTIONALITY

  /// Set the court calibration for coordinate transformation
  void setCourtCalibration(CourtCalibration? calibration) {
    _courtCalibration = calibration;
  }

  /// Add person position to heatmap data
  void _addToHeatmap(TrackedPerson person) {
    if (_courtCalibration == null || person.history.isEmpty) return;

    try {
      // Get the most recent position
      final cameraPosition = person.history.last.position;

      // Transform to real-world court coordinates
      final courtPosition = _courtCalibration!.normalizedToRealWorld(
        cameraPosition,
      );

      // Add to heatmap with player ID
      _heatmapData.addSample(courtPosition, person.id);
    } catch (e) {
      // Silently handle coordinate transformation errors
      // This can happen when calibration is incomplete or positions are outside court bounds
    }
  }

  /// Get the current heatmap data
  HeatmapData get heatmapData => _heatmapData;

  /// Clear heatmap data
  void clearHeatmap() {
    _heatmapData.clear();
  }

  /// Clear both tracking and heatmap data
  void clearAll() {
    clearTracking();
    clearHeatmap();
  }
}

/// Helper class for matching algorithm
class _MatchCandidate {
  final TrackedPerson person;
  final YOLOResult detection;
  final double distance;

  _MatchCandidate(this.person, this.detection, this.distance);
}

/// Statistics about the current tracking state
class TrackingStats {
  final int totalTracked;
  final int activeMoving;
  final double averageSpeed;
  final double totalDistance;

  const TrackingStats({
    required this.totalTracked,
    required this.activeMoving,
    required this.averageSpeed,
    required this.totalDistance,
  });

  @override
  String toString() =>
      'TrackingStats(tracked: $totalTracked, moving: $activeMoving, avgSpeed: ${averageSpeed.toStringAsFixed(1)})';
}
