import 'package:flutter/material.dart';
import '../models/court_calibration.dart';
import '../models/position.dart';

/// A visual overlay that displays court keypoints, boundaries, and zones
/// for debugging and validation purposes
class CourtVisualizationOverlay extends StatelessWidget {
  final CourtCalibration? courtCalibration;
  final Size screenSize;
  final bool showKeypoints;
  final bool showCourtLines;
  final bool showZones;
  final bool showGrid;

  const CourtVisualizationOverlay({
    super.key,
    required this.courtCalibration,
    required this.screenSize,
    this.showKeypoints = true,
    this.showCourtLines = true,
    this.showZones = false,
    this.showGrid = false,
  });

  @override
  Widget build(BuildContext context) {
    if (courtCalibration == null) {
      return const SizedBox.shrink();
    }

    return CustomPaint(
      size: screenSize,
      painter: CourtVisualizationPainter(
        courtCalibration: courtCalibration!,
        showKeypoints: showKeypoints,
        showCourtLines: showCourtLines,
        showZones: showZones,
        showGrid: showGrid,
      ),
    );
  }
}

/// Custom painter for drawing court visualization elements
class CourtVisualizationPainter extends CustomPainter {
  final CourtCalibration courtCalibration;
  final bool showKeypoints;
  final bool showCourtLines;
  final bool showZones;
  final bool showGrid;

  CourtVisualizationPainter({
    required this.courtCalibration,
    required this.showKeypoints,
    required this.showCourtLines,
    required this.showZones,
    required this.showGrid,
  });

  @override
  void paint(Canvas canvas, Size size) {
    // Draw grid first (behind everything)
    if (showGrid) {
      _drawGrid(canvas, size);
    }

    // Draw court zones (behind lines)
    if (showZones) {
      _drawCourtZones(canvas, size);
    }

    // Draw court lines
    if (showCourtLines) {
      _drawCourtLines(canvas, size);
    }

    // Draw keypoints (on top)
    if (showKeypoints) {
      _drawKeypoints(canvas, size);
    }
  }

  /// Convert normalized position to screen coordinates
  Offset _normalizedToScreen(Position normalizedPos, Size size) {
    return Offset(normalizedPos.x * size.width, normalizedPos.y * size.height);
  }

  /// Draw the main keypoints (4 essential points)
  void _drawKeypoints(Canvas canvas, Size size) {
    final keypointPaint = Paint()
      ..style = PaintingStyle.fill
      ..strokeWidth = 2.0;

    final outlinePaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3.0
      ..color = Colors.white;

    // Debug: Print the calibration data being used
    print('🎯 Drawing keypoints with calibration:');
    print(
      '  Front Left: (${courtCalibration.frontWallLeft.x.toStringAsFixed(3)}, ${courtCalibration.frontWallLeft.y.toStringAsFixed(3)})',
    );
    print(
      '  Front Right: (${courtCalibration.frontWallRight.x.toStringAsFixed(3)}, ${courtCalibration.frontWallRight.y.toStringAsFixed(3)})',
    );
    print(
      '  Short Left: (${courtCalibration.shortLineLeft.x.toStringAsFixed(3)}, ${courtCalibration.shortLineLeft.y.toStringAsFixed(3)})',
    );
    print(
      '  Short Right: (${courtCalibration.shortLineRight.x.toStringAsFixed(3)}, ${courtCalibration.shortLineRight.y.toStringAsFixed(3)})',
    );
    print('  Screen size: ${size.width} x ${size.height}');

    // Front wall keypoints (red)
    keypointPaint.color = Colors.red;
    _drawKeypoint(
      canvas,
      size,
      courtCalibration.frontWallLeft,
      'FL',
      keypointPaint,
      outlinePaint,
    );
    _drawKeypoint(
      canvas,
      size,
      courtCalibration.frontWallRight,
      'FR',
      keypointPaint,
      outlinePaint,
    );

    // Short line (T-line) keypoints (blue)
    keypointPaint.color = Colors.blue;
    _drawKeypoint(
      canvas,
      size,
      courtCalibration.shortLineLeft,
      'SL',
      keypointPaint,
      outlinePaint,
    );
    _drawKeypoint(
      canvas,
      size,
      courtCalibration.shortLineRight,
      'SR',
      keypointPaint,
      outlinePaint,
    );
  }

  /// Draw a single keypoint with label
  void _drawKeypoint(
    Canvas canvas,
    Size size,
    Position position,
    String label,
    Paint fillPaint,
    Paint outlinePaint,
  ) {
    final screenPos = _normalizedToScreen(position, size);
    const radius = 8.0;

    // Debug: Print where each keypoint is being drawn
    print(
      '  Drawing $label: normalized(${position.x.toStringAsFixed(3)}, ${position.y.toStringAsFixed(3)}) -> screen(${screenPos.dx.toStringAsFixed(1)}, ${screenPos.dy.toStringAsFixed(1)})',
    );

    // Draw circle with white outline
    canvas.drawCircle(screenPos, radius, outlinePaint);
    canvas.drawCircle(screenPos, radius - 1.5, fillPaint);

    // Draw label
    final textPainter = TextPainter(
      text: TextSpan(
        text: label,
        style: const TextStyle(
          color: Colors.white,
          fontSize: 12,
          fontWeight: FontWeight.bold,
        ),
      ),
      textDirection: TextDirection.ltr,
    );
    textPainter.layout();

    final labelOffset = Offset(
      screenPos.dx - textPainter.width / 2,
      screenPos.dy - radius - textPainter.height - 4,
    );
    textPainter.paint(canvas, labelOffset);
  }

  /// Draw court boundary lines and zones
  void _drawCourtLines(Canvas canvas, Size size) {
    final linePaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.0
      ..color = Colors.yellow.withOpacity(0.8);

    final dashedLinePaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5
      ..color = Colors.yellow.withOpacity(0.6);

    // Calculate estimated court boundaries from keypoints
    final frontLeft = _normalizedToScreen(courtCalibration.frontWallLeft, size);
    final frontRight = _normalizedToScreen(
      courtCalibration.frontWallRight,
      size,
    );
    final shortLeft = _normalizedToScreen(courtCalibration.shortLineLeft, size);
    final shortRight = _normalizedToScreen(
      courtCalibration.shortLineRight,
      size,
    );

    // Extrapolate back wall from perspective
    final backLeft = _extrapolateBackWall(
      frontLeft,
      shortLeft,
      frontRight,
      shortRight,
      true,
    );
    final backRight = _extrapolateBackWall(
      frontLeft,
      shortLeft,
      frontRight,
      shortRight,
      false,
    );

    // Draw court outline
    final courtPath = Path()
      ..moveTo(frontLeft.dx, frontLeft.dy)
      ..lineTo(frontRight.dx, frontRight.dy)
      ..lineTo(backRight.dx, backRight.dy)
      ..lineTo(backLeft.dx, backLeft.dy)
      ..close();

    canvas.drawPath(courtPath, linePaint);

    // Draw front wall line (thicker)
    canvas.drawLine(
      frontLeft,
      frontRight,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3.0
        ..color = Colors.red.withOpacity(0.8),
    );

    // Draw short line (T-line)
    canvas.drawLine(
      shortLeft,
      shortRight,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.5
        ..color = Colors.blue.withOpacity(0.8),
    );

    // Draw center line (dashed)
    final frontCenter = Offset(
      (frontLeft.dx + frontRight.dx) / 2,
      (frontLeft.dy + frontRight.dy) / 2,
    );
    final backCenter = Offset(
      (backLeft.dx + backRight.dx) / 2,
      (backLeft.dy + backRight.dy) / 2,
    );
    _drawDashedLine(canvas, frontCenter, backCenter, dashedLinePaint);

    // Draw service boxes (dashed)
    _drawServiceBoxes(
      canvas,
      frontLeft,
      frontRight,
      shortLeft,
      shortRight,
      backLeft,
      backRight,
      dashedLinePaint,
    );

    // Add dimension labels for debugging
    _drawDimensionLabels(
      canvas,
      frontLeft,
      frontRight,
      shortLeft,
      shortRight,
      backLeft,
      backRight,
    );
  }

  /// Extrapolate back wall position from front wall and T-line with camera-at-back-wall perspective
  Offset _extrapolateBackWall(
    Offset frontLeft,
    Offset shortLeft,
    Offset frontRight,
    Offset shortRight,
    bool isLeft,
  ) {
    final frontPoint = isLeft ? frontLeft : frontRight;
    final shortPoint = isLeft ? shortLeft : shortRight;

    // Camera positioning: Camera is at BACK WALL looking toward FRONT WALL
    // This means: Front wall (farthest) appears smallest, T-line (closer) appears larger
    const frontToTLineDistance = CourtCalibration.shortLineDistance; // 5.44m
    const tLineToBackDistance =
        CourtCalibration.courtLength -
        CourtCalibration.shortLineDistance; // 4.31m

    // Calculate perspective correction using width expansion (not compression)
    final frontWallWidth = (frontRight - frontLeft).distance;
    final tLineWidth = (shortRight - shortLeft).distance;

    // With camera at back wall: T-line should appear WIDER than front wall due to being closer
    // The ratio tells us how much the court expands as we get closer to camera
    final widthExpansionRatio = tLineWidth / frontWallWidth; // Should be > 1.0

    // Calculate the vector from front wall to T-line
    final frontToTLineX = shortPoint.dx - frontPoint.dx;
    final frontToTLineY = shortPoint.dy - frontPoint.dy;

    // Basic geometric ratio for remaining distance
    final basicRatio =
        tLineToBackDistance / frontToTLineDistance; // 4.31m / 5.44m ≈ 0.792

    // Apply perspective correction based on measured width expansion
    // Since things get larger as they approach the camera (back wall),
    // we expect continued expansion toward the back wall
    final perspectiveCorrection = widthExpansionRatio; // Use expansion rate
    final correctedRatio = basicRatio * perspectiveCorrection;

    // Debug output to show calculated values
    print('🔍 Back-Wall Camera Perspective:');
    print(
      '  Front wall width: ${frontWallWidth.toStringAsFixed(1)} pixels (farthest from camera)',
    );
    print(
      '  T-line width: ${tLineWidth.toStringAsFixed(1)} pixels (closer to camera)',
    );
    print(
      '  Width expansion ratio: ${widthExpansionRatio.toStringAsFixed(3)} (should be > 1.0)',
    );
    print('  Basic geometric ratio: ${basicRatio.toStringAsFixed(3)}');
    print(
      '  Perspective correction factor: ${perspectiveCorrection.toStringAsFixed(3)}',
    );
    print('  Final corrected ratio: ${correctedRatio.toStringAsFixed(3)}');

    // Note: In reality, if camera is truly at back wall, we might not need to extrapolate
    // beyond the camera position, but this helps visualize the full court boundaries

    return Offset(
      shortPoint.dx + frontToTLineX * correctedRatio,
      shortPoint.dy + frontToTLineY * correctedRatio,
    );
  }

  /// Draw service boxes with dashed lines
  void _drawServiceBoxes(
    Canvas canvas,
    Offset frontLeft,
    Offset frontRight,
    Offset shortLeft,
    Offset shortRight,
    Offset backLeft,
    Offset backRight,
    Paint paint,
  ) {
    // Calculate quarter lines for service boxes
    final leftQuarter = Offset(
      frontLeft.dx + (shortLeft.dx - frontLeft.dx) * 0.5,
      frontLeft.dy + (shortLeft.dy - frontLeft.dy) * 0.5,
    );
    final rightQuarter = Offset(
      frontRight.dx + (shortRight.dx - frontRight.dx) * 0.5,
      frontRight.dy + (shortRight.dy - frontRight.dy) * 0.5,
    );

    // Draw quarter line (service line)
    _drawDashedLine(canvas, leftQuarter, rightQuarter, paint);

    // Draw service box center line
    final frontCenter = Offset(
      (frontLeft.dx + frontRight.dx) / 2,
      (frontLeft.dy + frontRight.dy) / 2,
    );
    final shortCenter = Offset(
      (shortLeft.dx + shortRight.dx) / 2,
      (shortLeft.dy + shortRight.dy) / 2,
    );
    _drawDashedLine(canvas, frontCenter, shortCenter, paint);
  }

  /// Draw court zones with colored overlays
  void _drawCourtZones(Canvas canvas, Size size) {
    final frontZonePaint = Paint()
      ..color = Colors.red.withOpacity(0.1)
      ..style = PaintingStyle.fill;

    final midZonePaint = Paint()
      ..color = Colors.yellow.withOpacity(0.1)
      ..style = PaintingStyle.fill;

    final backZonePaint = Paint()
      ..color = Colors.green.withOpacity(0.1)
      ..style = PaintingStyle.fill;

    // Calculate zone boundaries based on real court proportions
    final frontLeft = _normalizedToScreen(courtCalibration.frontWallLeft, size);
    final frontRight = _normalizedToScreen(
      courtCalibration.frontWallRight,
      size,
    );
    final shortLeft = _normalizedToScreen(courtCalibration.shortLineLeft, size);
    final shortRight = _normalizedToScreen(
      courtCalibration.shortLineRight,
      size,
    );

    // Extrapolate back wall positions
    final backLeft = _extrapolateBackWall(
      frontLeft,
      shortLeft,
      frontRight,
      shortRight,
      true,
    );
    final backRight = _extrapolateBackWall(
      frontLeft,
      shortLeft,
      frontRight,
      shortRight,
      false,
    );

    // Calculate mid-zone boundary (75% of court length = 7.3125m from front)
    // This is beyond the T-line (5.44m), so we interpolate between T-line and back wall
    const midZoneDistanceFromFront =
        0.75 * CourtCalibration.courtLength; // 7.3125m
    const tLineToMidZone =
        midZoneDistanceFromFront -
        CourtCalibration.shortLineDistance; // 7.3125 - 5.44 = 1.8725m
    const tLineToBackWall =
        CourtCalibration.courtLength -
        CourtCalibration.shortLineDistance; // 9.75 - 5.44 = 4.31m
    const midZoneRatio =
        tLineToMidZone / tLineToBackWall; // 1.8725 / 4.31 ≈ 0.435

    final midLeft = Offset(
      shortLeft.dx + (backLeft.dx - shortLeft.dx) * midZoneRatio,
      shortLeft.dy + (backLeft.dy - shortLeft.dy) * midZoneRatio,
    );
    final midRight = Offset(
      shortRight.dx + (backRight.dx - shortRight.dx) * midZoneRatio,
      shortRight.dy + (backRight.dy - shortRight.dy) * midZoneRatio,
    );

    // Front zone (front wall to T-line)
    final frontZonePath = Path()
      ..moveTo(frontLeft.dx, frontLeft.dy)
      ..lineTo(frontRight.dx, frontRight.dy)
      ..lineTo(shortRight.dx, shortRight.dy)
      ..lineTo(shortLeft.dx, shortLeft.dy)
      ..close();
    canvas.drawPath(frontZonePath, frontZonePaint);

    // Mid zone (T-line to 75% of court)
    final midZonePath = Path()
      ..moveTo(shortLeft.dx, shortLeft.dy)
      ..lineTo(shortRight.dx, shortRight.dy)
      ..lineTo(midRight.dx, midRight.dy)
      ..lineTo(midLeft.dx, midLeft.dy)
      ..close();
    canvas.drawPath(midZonePath, midZonePaint);

    // Back zone (75% to back wall)
    final backZonePath = Path()
      ..moveTo(midLeft.dx, midLeft.dy)
      ..lineTo(midRight.dx, midRight.dy)
      ..lineTo(backRight.dx, backRight.dy)
      ..lineTo(backLeft.dx, backLeft.dy)
      ..close();
    canvas.drawPath(backZonePath, backZonePaint);

    // Draw zone labels
    final textPainter = TextPainter(textDirection: TextDirection.ltr);

    // Front zone label
    textPainter.text = const TextSpan(
      text: 'FRONT',
      style: TextStyle(
        color: Colors.red,
        fontSize: 14,
        fontWeight: FontWeight.bold,
      ),
    );
    textPainter.layout();
    final frontCenter = Offset(
      (frontLeft.dx + frontRight.dx + shortLeft.dx + shortRight.dx) / 4,
      (frontLeft.dy + frontRight.dy + shortLeft.dy + shortRight.dy) / 4,
    );
    textPainter.paint(
      canvas,
      Offset(frontCenter.dx - textPainter.width / 2, frontCenter.dy),
    );

    // Mid zone label
    textPainter.text = const TextSpan(
      text: 'MID',
      style: TextStyle(
        color: Colors.orange,
        fontSize: 14,
        fontWeight: FontWeight.bold,
      ),
    );
    textPainter.layout();
    final midCenter = Offset(
      (shortLeft.dx + shortRight.dx + midLeft.dx + midRight.dx) / 4,
      (shortLeft.dy + shortRight.dy + midLeft.dy + midRight.dy) / 4,
    );
    textPainter.paint(
      canvas,
      Offset(midCenter.dx - textPainter.width / 2, midCenter.dy),
    );

    // Back zone label
    textPainter.text = const TextSpan(
      text: 'BACK',
      style: TextStyle(
        color: Colors.green,
        fontSize: 14,
        fontWeight: FontWeight.bold,
      ),
    );
    textPainter.layout();
    final backCenter = Offset(
      (midLeft.dx + midRight.dx + backLeft.dx + backRight.dx) / 4,
      (midLeft.dy + midRight.dy + backLeft.dy + backRight.dy) / 4,
    );
    textPainter.paint(
      canvas,
      Offset(backCenter.dx - textPainter.width / 2, backCenter.dy),
    );
  }

  /// Draw a reference grid for calibration
  void _drawGrid(Canvas canvas, Size size) {
    final gridPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.5
      ..color = Colors.white.withOpacity(0.3);

    const gridSize = 10;
    final stepX = size.width / gridSize;
    final stepY = size.height / gridSize;

    // Vertical lines
    for (int i = 0; i <= gridSize; i++) {
      final x = i * stepX;
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), gridPaint);
    }

    // Horizontal lines
    for (int i = 0; i <= gridSize; i++) {
      final y = i * stepY;
      canvas.drawLine(Offset(0, y), Offset(size.width, y), gridPaint);
    }
  }

  /// Draw a dashed line between two points
  void _drawDashedLine(Canvas canvas, Offset start, Offset end, Paint paint) {
    const dashLength = 8.0;
    const gapLength = 4.0;

    final distance = (end - start).distance;
    final dashCount = (distance / (dashLength + gapLength)).floor();

    if (dashCount <= 0) return;

    final direction = (end - start) / distance;

    for (int i = 0; i < dashCount; i++) {
      final dashStart = start + direction * (i * (dashLength + gapLength));
      final dashEnd = dashStart + direction * dashLength;
      canvas.drawLine(dashStart, dashEnd, paint);
    }
  }

  /// Draw dimension labels for debugging court proportions
  void _drawDimensionLabels(
    Canvas canvas,
    Offset frontLeft,
    Offset frontRight,
    Offset shortLeft,
    Offset shortRight,
    Offset backLeft,
    Offset backRight,
  ) {
    final textPainter = TextPainter(textDirection: TextDirection.ltr);

    // Front wall label
    final frontCenter = Offset(
      (frontLeft.dx + frontRight.dx) / 2,
      (frontLeft.dy + frontRight.dy) / 2,
    );
    textPainter.text = const TextSpan(
      text: 'FRONT WALL',
      style: TextStyle(
        color: Colors.red,
        fontSize: 10,
        fontWeight: FontWeight.bold,
      ),
    );
    textPainter.layout();
    textPainter.paint(
      canvas,
      Offset(frontCenter.dx - textPainter.width / 2, frontCenter.dy - 20),
    );

    // T-line label
    final shortCenter = Offset(
      (shortLeft.dx + shortRight.dx) / 2,
      (shortLeft.dy + shortRight.dy) / 2,
    );
    textPainter.text = const TextSpan(
      text: 'T-LINE (5.44m)',
      style: TextStyle(
        color: Colors.blue,
        fontSize: 10,
        fontWeight: FontWeight.bold,
      ),
    );
    textPainter.layout();
    textPainter.paint(
      canvas,
      Offset(shortCenter.dx - textPainter.width / 2, shortCenter.dy - 15),
    );

    // Back wall label
    final backCenter = Offset(
      (backLeft.dx + backRight.dx) / 2,
      (backLeft.dy + backRight.dy) / 2,
    );
    textPainter.text = const TextSpan(
      text: 'BACK WALL (9.75m)',
      style: TextStyle(
        color: Colors.yellow,
        fontSize: 10,
        fontWeight: FontWeight.bold,
      ),
    );
    textPainter.layout();
    textPainter.paint(
      canvas,
      Offset(backCenter.dx - textPainter.width / 2, backCenter.dy + 5),
    );
  }

  @override
  bool shouldRepaint(CourtVisualizationPainter oldDelegate) {
    // Force repaint if any calibration or display option changes
    return courtCalibration != oldDelegate.courtCalibration ||
        showKeypoints != oldDelegate.showKeypoints ||
        showCourtLines != oldDelegate.showCourtLines ||
        showZones != oldDelegate.showZones ||
        showGrid != oldDelegate.showGrid;
  }
}
