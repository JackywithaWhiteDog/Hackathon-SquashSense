import 'package:flutter/material.dart';
import '../models/tracked_person.dart';
import '../models/position.dart';

/// Custom painter for drawing movement trails of tracked persons
class MovementTrailPainter extends CustomPainter {
  final List<TrackedPerson> trackedPersons;
  final Size screenSize;

  MovementTrailPainter({
    required this.trackedPersons,
    required this.screenSize,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (trackedPersons.isEmpty) return;

    for (final person in trackedPersons) {
      _drawPersonTrail(
        canvas,
        size,
        person,
      ); // Use actual canvas size instead of screenSize
    }
  }

  void _drawPersonTrail(Canvas canvas, Size canvasSize, TrackedPerson person) {
    final trail = person.getRecentTrail(maxPoints: 30); // Get recent 30 points
    if (trail.length < 2) return; // Need at least 2 points to draw a trail

    // Convert normalized coordinates (0.0-1.0) to canvas coordinates
    final canvasPositions = trail.map((point) {
      return _convertNormalizedToScreen(point.position, canvasSize, person);
    }).toList();

    _drawTrailPath(canvas, canvasPositions, person, trail);
    _drawTrailPoints(canvas, canvasPositions, person, trail, canvasSize);
    _drawPersonLabel(canvas, canvasPositions.last, person);
  }

  /// Convert normalized coordinates to screen coordinates
  /// YOLO normalized coordinates (0.0-1.0) are scaled to Flutter widget coordinates
  Offset _convertNormalizedToScreen(
    Position normalizedPos,
    Size canvasSize,
    TrackedPerson person,
  ) {
    // Simple proportional scaling
    double screenX = normalizedPos.x * canvasSize.width;
    double screenY = normalizedPos.y * canvasSize.height;

    // Calculate proportional offset based on bounding box height
    // Larger bounding boxes (closer people) need larger offsets
    final double bboxHeightInPixels =
        person.boundingBox.height * canvasSize.height;
    final double proportionalOffset =
        bboxHeightInPixels * 0.5; // 10% of bbox height

    // Apply the proportional offset to move trail points toward feet
    screenY += proportionalOffset;

    return Offset(screenX, screenY);
  }

  void _drawTrailPath(
    Canvas canvas,
    List<Offset> positions,
    TrackedPerson person,
    List<TrackingPoint> trail,
  ) {
    if (positions.length < 2) return;

    // Create path for the trail
    final path = Path();
    path.moveTo(positions.first.dx, positions.first.dy);

    for (int i = 1; i < positions.length; i++) {
      path.lineTo(positions[i].dx, positions[i].dy);
    }

    // Create gradient paint for fading trail effect
    final paint = Paint()
      ..color = person.trailColor.withOpacity(0.8)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 4.0
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    canvas.drawPath(path, paint);

    // Draw segments with varying opacity (newer = more opaque)
    for (int i = 0; i < positions.length - 1; i++) {
      final segmentOpacity = (i + 1) / positions.length; // 0.0 to 1.0
      final segmentPaint = Paint()
        ..color = person.trailColor.withOpacity(segmentOpacity * 0.9)
        ..style = PaintingStyle.stroke
        ..strokeWidth =
            3.0 +
            (segmentOpacity * 3.0) // Thicker for newer segments
        ..strokeCap = StrokeCap.round;

      canvas.drawLine(positions[i], positions[i + 1], segmentPaint);
    }
  }

  void _drawTrailPoints(
    Canvas canvas,
    List<Offset> positions,
    TrackedPerson person,
    List<TrackingPoint> trail,
    Size canvasSize, // Add canvas size parameter
  ) {
    // Draw dots at key positions
    for (int i = 0; i < positions.length; i += 3) {
      // Every 3rd point
      final pointOpacity = (i + 1) / positions.length;
      final pointPaint = Paint()
        ..color = person.trailColor.withOpacity(pointOpacity)
        ..style = PaintingStyle.fill;

      final radius = 2.0 + (pointOpacity * 2.0);
      canvas.drawCircle(positions[i], radius, pointPaint);
    }

    // Draw larger dot for current feet position
    final currentPaint = Paint()
      ..color = person.trailColor
      ..style = PaintingStyle.fill;

    canvas.drawCircle(positions.last, 6.0, currentPaint);

    // Draw white border for current position
    final borderPaint = Paint()
      ..color = Colors.white
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.0;

    canvas.drawCircle(positions.last, 6.0, borderPaint);

    // Add small foot indicator to show we're tracking feet
    _drawFootIndicator(canvas, positions.last, person);
  }

  void _drawFootIndicator(
    Canvas canvas,
    Offset position,
    TrackedPerson person,
  ) {
    // Draw a small rectangular indicator to represent feet
    final footPaint = Paint()
      ..color = person.trailColor.withOpacity(0.8)
      ..style = PaintingStyle.fill;

    final footRect = Rect.fromCenter(center: position, width: 8.0, height: 4.0);

    canvas.drawRRect(
      RRect.fromRectAndRadius(footRect, Radius.circular(2.0)),
      footPaint,
    );
  }

  void _drawPersonLabel(Canvas canvas, Offset position, TrackedPerson person) {
    // Draw person ID and speed near current feet position
    final speedText = person.currentSpeed > 5
        ? '${person.currentSpeed.toStringAsFixed(0)} px/s'
        : 'stationary';

    final textSpan = TextSpan(
      text: 'ID${person.id} 👣\n$speedText',
      style: TextStyle(
        color: Colors.white,
        fontSize: 12,
        fontWeight: FontWeight.bold,
        backgroundColor: person.trailColor.withOpacity(0.8),
        shadows: [
          Shadow(color: Colors.black87, offset: Offset(1, 1), blurRadius: 2),
        ],
      ),
    );

    final textPainter = TextPainter(
      text: textSpan,
      textDirection: TextDirection.ltr,
      textAlign: TextAlign.center,
    );

    textPainter.layout();

    // Position label above and to the right of current position
    final labelOffset = Offset(
      position.dx + 10,
      position.dy - textPainter.height - 10,
    );

    // Draw background for text
    final backgroundRect = Rect.fromLTWH(
      labelOffset.dx - 4,
      labelOffset.dy - 2,
      textPainter.width + 8,
      textPainter.height + 4,
    );

    final backgroundPaint = Paint()
      ..color = Colors.black87
      ..style = PaintingStyle.fill;

    canvas.drawRRect(
      RRect.fromRectAndRadius(backgroundRect, Radius.circular(4)),
      backgroundPaint,
    );

    textPainter.paint(canvas, labelOffset);
  }

  @override
  bool shouldRepaint(MovementTrailPainter oldDelegate) {
    // Repaint if tracked persons changed or any person has new history
    if (trackedPersons.length != oldDelegate.trackedPersons.length) {
      return true;
    }

    for (int i = 0; i < trackedPersons.length; i++) {
      final person = trackedPersons[i];
      final oldPerson = oldDelegate.trackedPersons[i];

      if (person.id != oldPerson.id ||
          person.history.length != oldPerson.history.length) {
        return true;
      }
    }

    return false;
  }
}

/// Widget that overlays movement trails on top of the camera view
class MovementTrailOverlay extends StatelessWidget {
  final List<TrackedPerson> trackedPersons;

  const MovementTrailOverlay({super.key, required this.trackedPersons});

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      painter: MovementTrailPainter(
        trackedPersons: trackedPersons,
        screenSize: MediaQuery.of(context).size,
      ),
      child: Container(), // Transparent container to fill the space
    );
  }
}
