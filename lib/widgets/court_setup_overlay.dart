import 'package:flutter/material.dart';
import '../models/court_calibration.dart';
import '../models/position.dart';
import '../services/court_calibration_service.dart';

/// Information about a calibration point
class PointInfo {
  final String name;
  final String description;
  final bool isEssential;
  final Color color;

  const PointInfo(this.name, this.description, this.isEssential, this.color);
}

class CourtSetupOverlay extends StatefulWidget {
  final VoidCallback onSetupComplete;
  final VoidCallback onSetupCancelled;

  const CourtSetupOverlay({
    super.key,
    required this.onSetupComplete,
    required this.onSetupCancelled,
  });

  @override
  State<CourtSetupOverlay> createState() => _CourtSetupOverlayState();
}

class _CourtSetupOverlayState extends State<CourtSetupOverlay> {
  final Map<String, Position?> _points = {};
  String? _currentPointType;

  // Essential points only - just what we need for court calibration
  static const Map<String, PointInfo> _availablePoints = {
    'short_left': PointInfo(
      'Short Line Left',
      'Where short line (T-line) meets left wall',
      true,
      Colors.blue,
    ),
    'short_right': PointInfo(
      'Short Line Right',
      'Where short line (T-line) meets right wall',
      true,
      Colors.blue,
    ),
    'front_left': PointInfo(
      'Front Wall Left',
      'Left corner of front wall',
      true,
      Colors.red,
    ),
    'front_right': PointInfo(
      'Front Wall Right',
      'Right corner of front wall',
      true,
      Colors.red,
    ),
  };

  @override
  void initState() {
    super.initState();
    // Start with the first essential point
    _currentPointType = _availablePoints.keys
        .where((key) => _availablePoints[key]!.isEssential)
        .first;
  }

  /// Generate compact but distinguishable labels for each point
  String _getCompactLabel(String key, String fullName) {
    switch (key) {
      case 'short_left':
        return 'Short L';
      case 'short_right':
        return 'Short R';
      case 'front_left':
        return 'Front L';
      case 'front_right':
        return 'Front R';
      default:
        // Fallback for any future additions
        return fullName.split(' ').first;
    }
  }

  /// Get icon for each point type to make them more visual
  IconData _getPointIcon(String key) {
    switch (key) {
      case 'short_left':
      case 'short_right':
        return Icons.horizontal_rule; // T-line endpoints
      case 'front_left':
      case 'front_right':
        return Icons.place; // Front wall corners
      default:
        return Icons.circle;
    }
  }

  @override
  Widget build(BuildContext context) {
    // Count marked points
    final totalPoints = _availablePoints.length;
    final markedPoints = _points.values.where((point) => point != null).length;
    final canSave = markedPoints == totalPoints; // All 4 points required

    final isLandscape =
        MediaQuery.of(context).orientation == Orientation.landscape;

    return Stack(
      children: [
        // Transparent overlay for point marking - covers entire screen but transparent
        Positioned.fill(
          child: GestureDetector(
            onTapDown: _onTapDown,
            child: CustomPaint(
              painter: CourtPointsPainter(
                _points,
                _currentPointType,
                _availablePoints,
              ),
              size: Size.infinite,
            ),
          ),
        ),

        // Instructions card at top (minimal and more transparent)
        Positioned(
          top: 0,
          left: 0,
          right: 0,
          child: SafeArea(
            child: Container(
              margin: EdgeInsets.all(isLandscape ? 4 : 8),
              padding: EdgeInsets.symmetric(
                horizontal: isLandscape ? 8 : 12,
                vertical: isLandscape ? 4 : 6,
              ),
              decoration: BoxDecoration(
                color: Colors.black.withValues(alpha: 0.3), // More transparent
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: Colors.white.withValues(alpha: 0.3)),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          'Court Setup ($markedPoints/$totalPoints)',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: isLandscape ? 12 : 14,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        if (_currentPointType != null)
                          Text(
                            _availablePoints[_currentPointType]!.name,
                            style: TextStyle(
                              color: _availablePoints[_currentPointType]!.color,
                              fontSize: isLandscape ? 10 : 12,
                            ),
                          ),
                      ],
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close, color: Colors.white),
                    onPressed: widget.onSetupCancelled,
                    tooltip: 'Cancel setup',
                    padding: EdgeInsets.zero,
                    constraints: BoxConstraints(
                      minWidth: isLandscape ? 24 : 32,
                      minHeight: isLandscape ? 24 : 32,
                    ),
                    iconSize: isLandscape ? 16 : 20,
                  ),
                ],
              ),
            ),
          ),
        ),

        // Minimal bottom controls (more transparent)
        Positioned(
          bottom: 0,
          left: 0,
          right: 0,
          child: SafeArea(
            child: Container(
              color: Colors.black.withValues(alpha: 0.4), // More transparent
              padding: EdgeInsets.symmetric(
                vertical: isLandscape ? 2 : 4,
                horizontal: 8,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  // Simple point selection - all 4 essential points
                  Container(
                    height: isLandscape ? 40 : 50,
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                      children: _availablePoints.keys.map((key) {
                        final info = _availablePoints[key]!;
                        final isMarked = _points[key] != null;
                        final isCurrent = key == _currentPointType;

                        return Expanded(
                          child: Container(
                            margin: const EdgeInsets.symmetric(horizontal: 2),
                            child: FilterChip(
                              label: Text(
                                _getCompactLabel(key, info.name),
                                style: TextStyle(
                                  fontSize: isLandscape ? 8 : 10,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              selected: isCurrent,
                              onSelected: (selected) {
                                setState(() {
                                  _currentPointType = selected ? key : null;
                                });
                              },
                              selectedColor: info.color.withValues(alpha: 0.3),
                              backgroundColor: Colors.transparent,
                              side: BorderSide(
                                color: isMarked
                                    ? Colors.green
                                    : info.color.withValues(alpha: 0.5),
                                width: 1,
                              ),
                              avatar: CircleAvatar(
                                backgroundColor: isMarked
                                    ? Colors.green
                                    : info.color,
                                radius: isLandscape ? 4 : 6,
                                child: Icon(
                                  isMarked ? Icons.check : _getPointIcon(key),
                                  size: isLandscape ? 8 : 10,
                                  color: Colors.white,
                                ),
                              ),
                            ),
                          ),
                        );
                      }).toList(),
                    ),
                  ),

                  // Compact action buttons
                  Row(
                    children: [
                      Expanded(
                        child: TextButton(
                          onPressed: _clearCurrentPoint,
                          style: TextButton.styleFrom(
                            backgroundColor: Colors.grey.withValues(alpha: 0.3),
                            padding: EdgeInsets.symmetric(
                              vertical: isLandscape ? 4 : 6,
                            ),
                          ),
                          child: Text(
                            'Clear',
                            style: TextStyle(
                              fontSize: isLandscape ? 10 : 12,
                              color: Colors.white,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: TextButton(
                          onPressed: _skipCurrentPoint,
                          style: TextButton.styleFrom(
                            backgroundColor: Colors.blue.withValues(alpha: 0.3),
                            padding: EdgeInsets.symmetric(
                              vertical: isLandscape ? 4 : 6,
                            ),
                          ),
                          child: Text(
                            'Skip',
                            style: TextStyle(
                              fontSize: isLandscape ? 10 : 12,
                              color: Colors.white,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        flex: 2,
                        child: ElevatedButton(
                          onPressed: canSave ? _saveCalibration : null,
                          style: ElevatedButton.styleFrom(
                            backgroundColor: canSave
                                ? Colors.orange.withValues(alpha: 0.8)
                                : Colors.grey.withValues(alpha: 0.3),
                            foregroundColor: Colors.white,
                            padding: EdgeInsets.symmetric(
                              vertical: isLandscape ? 4 : 6,
                            ),
                          ),
                          child: Text(
                            canSave
                                ? 'Save'
                                : 'Need ${totalPoints - markedPoints}',
                            style: TextStyle(fontSize: isLandscape ? 10 : 12),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  void _onTapDown(TapDownDetails details) {
    if (_currentPointType == null) return;

    // Get the widget's render box to convert screen coordinates to normalized coordinates
    final RenderBox renderBox = context.findRenderObject() as RenderBox;
    final size = renderBox.size;

    // Convert screen coordinates to normalized coordinates (0.0 - 1.0)
    final normalizedX = details.localPosition.dx / size.width;
    final normalizedY = details.localPosition.dy / size.height;

    setState(() {
      _points[_currentPointType!] = Position(normalizedX, normalizedY);

      // Move to next unmarked point
      _moveToNextPoint();
    });
  }

  void _moveToNextPoint() {
    final availableKeys = _availablePoints.keys.toList();
    final currentIndex = availableKeys.indexOf(_currentPointType!);

    // Find next unmarked point
    for (int i = 1; i < availableKeys.length; i++) {
      final nextIndex = (currentIndex + i) % availableKeys.length;
      final nextKey = availableKeys[nextIndex];
      if (_points[nextKey] == null) {
        _currentPointType = nextKey;
        return;
      }
    }

    // All points marked
    _currentPointType = null;
  }

  void _clearCurrentPoint() {
    if (_currentPointType != null) {
      setState(() {
        _points[_currentPointType!] = null;
      });
    }
  }

  void _skipCurrentPoint() {
    if (_currentPointType != null) {
      setState(() {
        _moveToNextPoint();
      });
    }
  }

  void _saveCalibration() {
    // Check that we have all 4 essential points
    final requiredPoints = [
      'front_left',
      'front_right',
      'short_left',
      'short_right',
    ];
    final markedPoints = requiredPoints
        .where((key) => _points[key] != null)
        .toList();

    if (markedPoints.length < 4) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Please mark all 4 essential points (${markedPoints.length}/4 marked)',
          ),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    try {
      // Create calibration with the 4 essential points
      final frontLeft = _points['front_left'];
      final frontRight = _points['front_right'];
      final shortLeft = _points['short_left'];
      final shortRight = _points['short_right'];

      // All 4 points are required for proper calibration
      if (frontLeft == null ||
          frontRight == null ||
          shortLeft == null ||
          shortRight == null) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'All 4 essential points are required for calibration',
            ),
            backgroundColor: Colors.red,
          ),
        );
        return;
      }

      final calibration = CourtCalibration(
        frontWallLeft: frontLeft,
        frontWallRight: frontRight,
        shortLineLeft: shortLeft,
        shortLineRight: shortRight,
      );

      // Use the CourtCalibrationService instead of SharedPreferences directly
      CourtCalibrationService.saveCalibration(calibration);

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Court calibration saved with ${markedPoints.length} essential points!',
            ),
            backgroundColor: Colors.green,
          ),
        );

        // Call completion callback
        widget.onSetupComplete();
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error saving calibration: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }
}

class CourtPointsPainter extends CustomPainter {
  final Map<String, Position?> points;
  final String? currentPointType;
  final Map<String, PointInfo> availablePoints;

  CourtPointsPainter(this.points, this.currentPointType, this.availablePoints);

  /// Generate compact abbreviations for point labels on canvas
  String _getPointAbbreviation(String key) {
    switch (key) {
      case 'short_left':
        return 'SL';
      case 'short_right':
        return 'SR';
      case 'front_left':
        return 'FL';
      case 'front_right':
        return 'FR';
      case 't_center':
        return 'T';
      case 'back_left':
        return 'BL';
      case 'back_right':
        return 'BR';
      case 'half_court_back':
        return 'H';
      default:
        // Fallback to first letters
        final words = availablePoints[key]?.name.split(' ') ?? [key];
        return words.map((word) => word.isNotEmpty ? word[0] : '').join();
    }
  }

  @override
  void paint(Canvas canvas, Size size) {
    // Draw existing points
    for (final entry in points.entries) {
      final key = entry.key;
      final point = entry.value;
      if (point != null) {
        final info = availablePoints[key]!;
        final circlePaint = Paint()
          ..color = info.color
          ..style = PaintingStyle.fill;

        // Convert normalized coordinates to screen coordinates for drawing
        final screenX = point.x * size.width;
        final screenY = point.y * size.height;

        canvas.drawCircle(Offset(screenX, screenY), 12, circlePaint);

        // Draw point label
        final textPainter = TextPainter(
          text: TextSpan(
            text: _getPointAbbreviation(key),
            style: const TextStyle(
              color: Colors.white,
              fontSize: 10,
              fontWeight: FontWeight.bold,
            ),
          ),
          textDirection: TextDirection.ltr,
        );
        textPainter.layout();
        textPainter.paint(
          canvas,
          Offset(
            screenX - textPainter.width / 2,
            screenY - textPainter.height / 2,
          ),
        );
      }
    }

    // Draw helper text for current point (minimal and translucent)
    if (currentPointType != null) {
      final info = availablePoints[currentPointType]!;
      final isLandscape = size.width > size.height;

      final textPainter = TextPainter(
        text: TextSpan(
          text: 'Tap: ${info.name}',
          style: TextStyle(
            color: info.color.withValues(alpha: 0.8),
            fontSize: isLandscape ? 12 : 14,
            fontWeight: FontWeight.w500,
            shadows: [
              Shadow(
                color: Colors.black.withValues(alpha: 0.6),
                offset: const Offset(0.5, 0.5),
                blurRadius: 1,
              ),
            ],
          ),
        ),
        textDirection: TextDirection.ltr,
      );
      textPainter.layout();

      // Position instruction text in center but smaller
      final x = size.width / 2 - textPainter.width / 2;
      final y = size.height * 0.5 - textPainter.height / 2;

      // Draw semi-transparent background
      final backgroundRect = Rect.fromLTWH(
        x - 8,
        y - 4,
        textPainter.width + 16,
        textPainter.height + 8,
      );
      final backgroundPaint = Paint()
        ..color = Colors.black.withValues(alpha: 0.3)
        ..style = PaintingStyle.fill;

      canvas.drawRRect(
        RRect.fromRectAndRadius(backgroundRect, const Radius.circular(4)),
        backgroundPaint,
      );

      textPainter.paint(canvas, Offset(x, y));
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => true;
}
