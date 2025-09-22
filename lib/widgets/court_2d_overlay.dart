import 'dart:math';
import 'package:flutter/material.dart';
import '../models/court_calibration.dart';
import '../models/tracked_person.dart';
import '../models/position.dart';
import '../models/heatmap_data.dart';

/// Represents a heat spot for rendering
class HeatSpot {
  final Offset center;
  final double intensity;
  final Color color;

  const HeatSpot({
    required this.center,
    required this.intensity,
    required this.color,
  });
}

/// Overlay widget that displays a 2D top-down view of the squash court
/// with transformed player positions
class Court2DOverlay extends StatelessWidget {
  final CourtCalibration? courtCalibration;
  final List<TrackedPerson> trackedPersons;
  final bool showTrails;
  final bool showHeatmap;
  final HeatmapData? heatmapData;
  final double opacity;

  const Court2DOverlay({
    super.key,
    required this.courtCalibration,
    required this.trackedPersons,
    this.showTrails = true,
    this.showHeatmap = false,
    this.heatmapData,
    this.opacity = 0.3, // Reduced opacity to avoid obscuring camera view
  });

  @override
  Widget build(BuildContext context) {
    if (courtCalibration == null) {
      return const SizedBox.shrink();
    }

    return Positioned(
      top: 60,
      left: 20,
      child: Container(
        width: 200,
        height: 320, // Squash court ratio is approximately 1:1.6
        decoration: BoxDecoration(
          color: Colors.black.withOpacity(opacity),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: Colors.white, width: 2),
        ),
        child: CustomPaint(
          painter: Court2DPainter(
            courtCalibration: courtCalibration!,
            trackedPersons: trackedPersons,
            showTrails: showTrails,
            showHeatmap: showHeatmap,
            heatmapData: heatmapData,
          ),
          child: Container(),
        ),
      ),
    );
  }
}

/// Custom painter for the 2D court view
class Court2DPainter extends CustomPainter {
  final CourtCalibration courtCalibration;
  final List<TrackedPerson> trackedPersons;
  final bool showTrails;
  final bool showHeatmap;
  final HeatmapData? heatmapData;

  // Squash court dimensions (in meters) - from official specifications
  static const double courtLength = 9.75; // Front wall to back wall (9750mm)
  static const double courtWidth = 6.4; // Side wall to side wall (6400mm)
  static const double shortLineDistance =
      5.49; // Distance from front wall to short line (T-line) (9750-4260=5490mm)
  static const double serviceLineDistance =
      1.78; // Distance from front wall to service line (1780mm)
  static const double serviceBoxWidth =
      1.6; // Width of each service box (1600mm)

  Court2DPainter({
    required this.courtCalibration,
    required this.trackedPersons,
    required this.showTrails,
    this.showHeatmap = false,
    this.heatmapData,
  });

  @override
  void paint(Canvas canvas, Size size) {
    // Draw heatmap first (behind everything else)
    if (showHeatmap && heatmapData != null && heatmapData!.hasData) {
      _drawHeatmap(canvas, size);
    }

    _drawCourtLines(canvas, size);
    _drawPlayerPositions(canvas, size);
    if (showTrails) {
      _drawMovementTrails(canvas, size);
    }
  }

  void _drawCourtLines(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = Colors.white
      ..strokeWidth = 2.0
      ..style = PaintingStyle.stroke;

    final servicePaint = Paint()
      ..color = Colors.white
      ..strokeWidth = 2.0
      ..style = PaintingStyle.stroke;

    // Court outline (outer boundary)
    final courtRect = Rect.fromLTWH(10, 10, size.width - 20, size.height - 20);
    canvas.drawRect(courtRect, paint);

    // Calculate positions based on court proportions
    final courtInnerWidth = courtRect.width;
    final courtInnerHeight = courtRect.height;

    // Short line (T-line) - horizontal line across the court at 5.49m from front
    final shortLineY =
        courtRect.top + (shortLineDistance / courtLength) * courtInnerHeight;
    canvas.drawLine(
      Offset(courtRect.left, shortLineY),
      Offset(courtRect.right, shortLineY),
      paint,
    );

    // Half court line - vertical line dividing court in half (back section only)
    final halfCourtX = courtRect.left + courtInnerWidth / 2;
    canvas.drawLine(
      Offset(halfCourtX, shortLineY),
      Offset(halfCourtX, courtRect.bottom),
      paint,
    );

    // Service boxes - positioned behind the short line (T-line)
    // Service boxes are 1.6m from side walls, 2.61m deep from back wall
    final serviceBoxDepth = 2.61; // Service box depth from back wall
    final serviceBoxInset = 1.6; // Distance from side wall to service box edge

    // Calculate service box positions (behind short line)
    final serviceBoxTop =
        courtRect.bottom - (serviceBoxDepth / courtLength) * courtInnerHeight;
    final serviceBoxLeftX =
        courtRect.left + (serviceBoxInset / courtWidth) * courtInnerWidth;
    final serviceBoxRightX =
        courtRect.right - (serviceBoxInset / courtWidth) * courtInnerWidth;

    // Left service box vertical line (from short line to 2.61m from back)
    canvas.drawLine(
      Offset(serviceBoxLeftX, shortLineY),
      Offset(serviceBoxLeftX, serviceBoxTop),
      servicePaint,
    );

    // Right service box vertical line (from short line to 2.61m from back)
    canvas.drawLine(
      Offset(serviceBoxRightX, shortLineY),
      Offset(serviceBoxRightX, serviceBoxTop),
      servicePaint,
    );

    // Left service box horizontal line (from side wall to vertical line)
    canvas.drawLine(
      Offset(courtRect.left, serviceBoxTop),
      Offset(serviceBoxLeftX, serviceBoxTop),
      servicePaint,
    );

    // Right service box horizontal line (from side wall to vertical line)
    canvas.drawLine(
      Offset(serviceBoxRightX, serviceBoxTop),
      Offset(courtRect.right, serviceBoxTop),
      servicePaint,
    );

    // Add court labels
    final textPainter = TextPainter(textDirection: TextDirection.ltr);

    // Front wall label
    textPainter.text = const TextSpan(
      text: 'FRONT',
      style: TextStyle(
        color: Colors.white,
        fontSize: 9,
        fontWeight: FontWeight.bold,
      ),
    );
    textPainter.layout();
    textPainter.paint(canvas, Offset(courtRect.left + 5, courtRect.top + 2));

    // Back wall label
    textPainter.text = const TextSpan(
      text: 'BACK',
      style: TextStyle(
        color: Colors.white,
        fontSize: 9,
        fontWeight: FontWeight.bold,
      ),
    );
    textPainter.layout();
    textPainter.paint(
      canvas,
      Offset(courtRect.left + 5, courtRect.bottom - 15),
    );

    // T-line label
    textPainter.text = const TextSpan(
      text: 'T',
      style: TextStyle(
        color: Colors.white,
        fontSize: 8,
        fontWeight: FontWeight.bold,
      ),
    );
    textPainter.layout();
    textPainter.paint(canvas, Offset(halfCourtX - 4, shortLineY - 10));

    // Service boxes labels (positioned in front court area)
    textPainter.text = const TextSpan(
      text: 'L',
      style: TextStyle(color: Colors.yellowAccent, fontSize: 7),
    );
    textPainter.layout();
    textPainter.paint(
      canvas,
      Offset(courtRect.left + courtInnerWidth * 0.25, shortLineY - 20),
    );

    textPainter.text = const TextSpan(
      text: 'R',
      style: TextStyle(color: Colors.yellowAccent, fontSize: 7),
    );
    textPainter.layout();
    textPainter.paint(
      canvas,
      Offset(courtRect.left + courtInnerWidth * 0.75, shortLineY - 20),
    );
  }

  void _drawPlayerPositions(Canvas canvas, Size size) {
    final courtRect = Rect.fromLTWH(10, 10, size.width - 20, size.height - 20);

    for (int i = 0; i < trackedPersons.length; i++) {
      final person = trackedPersons[i];
      final courtPosition = _transformToCourtCoordinates(
        person.centerPosition,
        courtRect,
      );

      if (courtPosition != null) {
        final playerColor = _getPlayerColor(person.id);

        // Draw player shadow/outline
        final shadowPaint = Paint()
          ..color = Colors.black.withOpacity(0.3)
          ..style = PaintingStyle.fill;
        canvas.drawCircle(
          Offset(courtPosition.dx + 1, courtPosition.dy + 1),
          8,
          shadowPaint,
        );

        // Draw player circle with border
        final borderPaint = Paint()
          ..color = Colors.white
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2;
        canvas.drawCircle(courtPosition, 7, borderPaint);

        // Player fill
        final playerPaint = Paint()
          ..color = playerColor
          ..style = PaintingStyle.fill;
        canvas.drawCircle(courtPosition, 6, playerPaint);

        // Player ID label with background
        final textPainter = TextPainter(
          text: TextSpan(
            text: '${person.id}',
            style: const TextStyle(
              color: Colors.white,
              fontSize: 8,
              fontWeight: FontWeight.bold,
            ),
          ),
          textDirection: TextDirection.ltr,
        );
        textPainter.layout();

        // Draw text background
        final textBgPaint = Paint()
          ..color = Colors.black.withOpacity(0.7)
          ..style = PaintingStyle.fill;
        final textBgRect = RRect.fromRectAndRadius(
          Rect.fromCenter(
            center: Offset(courtPosition.dx, courtPosition.dy - 12),
            width: textPainter.width + 4,
            height: textPainter.height + 2,
          ),
          const Radius.circular(2),
        );
        canvas.drawRRect(textBgRect, textBgPaint);

        // Draw text
        textPainter.paint(
          canvas,
          Offset(
            courtPosition.dx - textPainter.width / 2,
            courtPosition.dy - 12 - textPainter.height / 2,
          ),
        );
      }
    }
  }

  void _drawMovementTrails(Canvas canvas, Size size) {
    final courtRect = Rect.fromLTWH(10, 10, size.width - 20, size.height - 20);

    for (final person in trackedPersons) {
      if (person.history.length < 2)
        continue; // Need at least 2 points for a trail

      // Use the same trail color as the person's assigned color
      final trailColor = person.trailColor;

      // Transform all positions to court coordinates
      final courtPositions = <Offset>[];
      final opacities = <double>[];

      for (int i = 0; i < person.history.length; i++) {
        final trackingPoint = person.history[i];
        final courtPos = _transformToCourtCoordinates(
          trackingPoint.position,
          courtRect,
        );

        if (courtPos != null) {
          courtPositions.add(courtPos);
          // Calculate opacity based on position in history (newer = more opaque)
          final opacity =
              (i / person.history.length) * 0.7 + 0.3; // Range from 0.3 to 1.0
          opacities.add(opacity);
        }
      }

      // Draw trail segments with fading effect
      if (courtPositions.length >= 2) {
        for (int i = 1; i < courtPositions.length; i++) {
          final segmentPaint = Paint()
            ..color = trailColor.withOpacity(opacities[i])
            ..strokeWidth =
                2.0 +
                (opacities[i] * 1.0) // Thicker for newer segments
            ..style = PaintingStyle.stroke
            ..strokeCap = StrokeCap.round;

          canvas.drawLine(
            courtPositions[i - 1],
            courtPositions[i],
            segmentPaint,
          );
        }

        // Draw small circles at trail points for better visibility
        for (int i = 0; i < courtPositions.length; i++) {
          if (i % 2 == 0) {
            // Draw every 2nd point
            final pointPaint = Paint()
              ..color = trailColor.withOpacity(opacities[i] * 0.8)
              ..style = PaintingStyle.fill;

            canvas.drawCircle(
              courtPositions[i],
              1.5 + (opacities[i] * 0.5),
              pointPaint,
            );
          }
        }

        // Draw current position with larger circle and white border (like camera overlay)
        if (courtPositions.isNotEmpty) {
          final currentPos = courtPositions.last;

          // Fill circle
          final currentPaint = Paint()
            ..color = trailColor
            ..style = PaintingStyle.fill;
          canvas.drawCircle(currentPos, 4.0, currentPaint);

          // White border
          final borderPaint = Paint()
            ..color = Colors.white
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.5;
          canvas.drawCircle(currentPos, 4.0, borderPaint);
        }
      }
    }
  }

  /// Transform camera coordinates to 2D court coordinates
  Offset? _transformToCourtCoordinates(
    Position cameraPosition,
    Rect courtRect,
  ) {
    try {
      // Get the court boundaries from calibration
      final frontLeft = courtCalibration.frontWallLeft;
      final frontRight = courtCalibration.frontWallRight;
      final tLineLeft =
          courtCalibration.shortLineLeft; // This is T-line, NOT back wall!
      final tLineRight =
          courtCalibration.shortLineRight; // This is T-line, NOT back wall!

      // CRITICAL FIX: The calibration points only go to the T-line (5.44m from front)
      // We need to extrapolate to find the full back wall (9.75m from front)
      // T-line is at 5.44m, back wall is at 9.75m
      // So back wall is at (9.75 - 5.44) / 5.44 = 0.792 additional distance beyond T-line

      final tLineRatio =
          CourtCalibration.shortLineDistance /
          CourtCalibration.courtLength; // 5.44/9.75 = 0.558
      final extrapolationFactor = 1.0 / tLineRatio; // 1.792

      // Calculate direction vectors from front to T-line
      final leftDirection = Position(
        tLineLeft.x - frontLeft.x,
        tLineLeft.y - frontLeft.y,
      );
      final rightDirection = Position(
        tLineRight.x - frontRight.x,
        tLineRight.y - frontRight.y,
      );

      // Extrapolate to find actual back wall positions
      final backLeft = Position(
        frontLeft.x + leftDirection.x * extrapolationFactor,
        frontLeft.y + leftDirection.y * extrapolationFactor,
      );
      final backRight = Position(
        frontRight.x + rightDirection.x * extrapolationFactor,
        frontRight.y + rightDirection.y * extrapolationFactor,
      );

      // Now we have the full court: front wall to back wall
      // Determine court orientation
      bool needYFlip = frontLeft.y > backLeft.y;

      Position actualFrontLeft,
          actualFrontRight,
          actualBackLeft,
          actualBackRight;

      if (needYFlip) {
        actualFrontLeft = backLeft;
        actualFrontRight = backRight;
        actualBackLeft = frontLeft;
        actualBackRight = frontRight;
      } else {
        actualFrontLeft = frontLeft;
        actualFrontRight = frontRight;
        actualBackLeft = backLeft;
        actualBackRight = backRight;
      }

      // Calculate position within the FULL court trapezoid (front wall to back wall)
      final yRatio =
          (cameraPosition.y - actualFrontLeft.y) /
          (actualBackLeft.y - actualFrontLeft.y);

      // Check bounds
      if (yRatio < -0.1 || yRatio > 1.1) {
        return null;
      }

      // Linear interpolation for trapezoidal court shape
      final leftBoundary =
          actualFrontLeft.x + yRatio * (actualBackLeft.x - actualFrontLeft.x);
      final rightBoundary =
          actualFrontRight.x +
          yRatio * (actualBackRight.x - actualFrontRight.x);

      // Check horizontal bounds
      if (cameraPosition.x < leftBoundary || cameraPosition.x > rightBoundary) {
        return null;
      }

      // Calculate position ratios
      final horizontalRatio =
          (cameraPosition.x - leftBoundary) / (rightBoundary - leftBoundary);

      // Map to 2D court rectangle
      final courtX = courtRect.left + horizontalRatio * courtRect.width;
      final courtY = courtRect.top + yRatio * courtRect.height;

      // Debug every 50th transformation
      if (DateTime.now().millisecondsSinceEpoch % 500 < 10) {
        print(
          '  ✅ FIXED Transform: cam(${cameraPosition.x.toStringAsFixed(2)},${cameraPosition.y.toStringAsFixed(2)}) → court(${courtX.toStringAsFixed(0)},${courtY.toStringAsFixed(0)}) yRatio=${yRatio.toStringAsFixed(2)}',
        );
        print(
          '    Front: (${actualFrontLeft.x.toStringAsFixed(2)},${actualFrontLeft.y.toStringAsFixed(2)}) to (${actualFrontRight.x.toStringAsFixed(2)},${actualFrontRight.y.toStringAsFixed(2)})',
        );
        print(
          '    Back:  (${actualBackLeft.x.toStringAsFixed(2)},${actualBackLeft.y.toStringAsFixed(2)}) to (${actualBackRight.x.toStringAsFixed(2)},${actualBackRight.y.toStringAsFixed(2)})',
        );
      }

      return Offset(courtX, courtY);
    } catch (e) {
      print('❌ Error transforming coordinates: $e');
      return null;
    }
  }

  /// Get a distinct color for each player - MUST match PersonTracker.trailColors
  Color _getPlayerColor(int playerId) {
    // Match the exact color order from PersonTracker
    final colors = [
      Colors.red,
      Colors.blue,
      Colors.green,
      Colors.orange,
      Colors.purple,
      Colors.cyan,
      Colors.yellow,
      Colors.pink,
    ];
    return colors[(playerId - 1) %
        colors.length]; // playerId starts from 1, array starts from 0
  }

  /// Draw heatmap visualization showing player activity patterns
  void _drawHeatmap(Canvas canvas, Size size) {
    if (heatmapData == null || !heatmapData!.hasData) return;

    // Calculate court boundaries (same as in _drawCourtLines)
    final courtRect = Rect.fromLTWH(10, 10, size.width - 20, size.height - 20);

    // Calculate grid cell dimensions
    final cellWidth = courtRect.width / HeatmapData.gridWidth;
    final cellHeight = courtRect.height / HeatmapData.gridHeight;

    // Create a list of heat spots to render, sorted by intensity (lowest first)
    final heatSpots = <HeatSpot>[];

    for (int y = 0; y < HeatmapData.gridHeight; y++) {
      for (int x = 0; x < HeatmapData.gridWidth; x++) {
        final intensity = heatmapData!.getIntensity(x, y);

        if (intensity > 0.0) {
          // Calculate center position of the cell
          final centerX = courtRect.left + (x + 0.5) * cellWidth;
          final centerY = courtRect.top + (y + 0.5) * cellHeight;

          heatSpots.add(
            HeatSpot(
              center: Offset(centerX, centerY),
              intensity: intensity,
              color: heatmapData!.getHeatColor(intensity, opacity: 0.8),
            ),
          );
        }
      }
    }

    // Sort heat spots by intensity (lowest first) to ensure proper blending
    heatSpots.sort((a, b) => a.intensity.compareTo(b.intensity));

    // Draw heat spots as circular gradients
    for (final spot in heatSpots) {
      _drawHeatSpot(canvas, spot, cellWidth, cellHeight);
    }

    // Draw T-position indicator (center of court at T-line)
    _drawTPositionIndicator(canvas, courtRect);
  }

  /// Draw a single heat spot with radial gradient
  void _drawHeatSpot(
    Canvas canvas,
    HeatSpot spot,
    double cellWidth,
    double cellHeight,
  ) {
    // Calculate radius based on intensity and cell size - make larger and more visible
    final baseRadius =
        min(cellWidth, cellHeight) * 0.8; // Increased from 0.5 to 0.8
    final intensityRadius =
        baseRadius * (0.6 + spot.intensity * 0.8); // 60% to 140% of cell

    // Create radial gradient paint with better visibility
    final gradient = RadialGradient(
      center: Alignment.center,
      radius: 1.0,
      colors: [
        spot.color, // Full color at center
        spot.color.withValues(alpha: spot.color.a * 0.8), // 80% at mid-radius
        spot.color.withValues(alpha: spot.color.a * 0.5), // 50% at 70% radius
        spot.color.withValues(alpha: spot.color.a * 0.2), // 20% at edge
      ],
      stops: const [0.0, 0.3, 0.6, 1.0],
    );

    final paint = Paint()
      ..shader = gradient.createShader(
        Rect.fromCircle(center: spot.center, radius: intensityRadius),
      )
      ..style = PaintingStyle.fill;

    // Draw the circular heat spot
    canvas.drawCircle(spot.center, intensityRadius, paint);

    // For very high intensity areas (>80%), add a bright center
    if (spot.intensity > 0.8) {
      final centerPaint = Paint()
        ..color = spot.color.withValues(alpha: 1.0)
        ..style = PaintingStyle.fill;

      canvas.drawCircle(spot.center, intensityRadius * 0.4, centerPaint);
    }
    // For medium intensity areas (>50%), add a semi-bright center
    else if (spot.intensity > 0.5) {
      final centerPaint = Paint()
        ..color = spot.color.withValues(alpha: 0.9)
        ..style = PaintingStyle.fill;

      canvas.drawCircle(spot.center, intensityRadius * 0.3, centerPaint);
    }
  }

  /// Draw a special indicator for the T-position
  void _drawTPositionIndicator(Canvas canvas, Rect courtRect) {
    // T-position is at center width, at the short line (T-line)
    final tLineY =
        courtRect.top + (shortLineDistance / courtLength) * courtRect.height;
    final centerX = courtRect.left + courtRect.width / 2;

    // Draw T-position marker
    final tPositionPaint = Paint()
      ..color = Colors.yellow.withValues(alpha: 0.8)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3.0;

    // Draw a "T" shape
    const double size = 12.0;

    // Horizontal line of T
    canvas.drawLine(
      Offset(centerX - size, tLineY),
      Offset(centerX + size, tLineY),
      tPositionPaint,
    );

    // Vertical line of T
    canvas.drawLine(
      Offset(centerX, tLineY),
      Offset(centerX, tLineY + size),
      tPositionPaint,
    );
  }

  @override
  bool shouldRepaint(Court2DPainter oldDelegate) {
    return oldDelegate.trackedPersons != trackedPersons ||
        oldDelegate.courtCalibration != courtCalibration ||
        oldDelegate.showTrails != showTrails ||
        oldDelegate.showHeatmap != showHeatmap ||
        oldDelegate.heatmapData != heatmapData;
  }
}
