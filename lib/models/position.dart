import 'dart:ui';
import 'dart:math';

/// Represents a 2D position with x, y coordinates
class Position {
  final double x;
  final double y;

  const Position(this.x, this.y);

  /// Create a position from an Offset
  Position.fromOffset(Offset offset) : x = offset.dx, y = offset.dy;

  /// Convert to Offset for drawing operations
  Offset toOffset() => Offset(x, y);

  /// Calculate the distance to another position
  double distanceTo(Position other) {
    final dx = x - other.x;
    final dy = y - other.y;
    return sqrt(dx * dx + dy * dy);
  }

  /// Calculate the squared distance (faster for comparisons)
  double squaredDistanceTo(Position other) {
    final dx = x - other.x;
    final dy = y - other.y;
    return dx * dx + dy * dy;
  }

  /// Calculate the angle (in radians) to another position
  double angleTo(Position other) {
    return atan2(other.y - y, other.x - x);
  }

  /// Linear interpolation between this position and another
  Position lerp(Position other, double t) {
    return Position(x + (other.x - x) * t, y + (other.y - y) * t);
  }

  @override
  String toString() => 'Position($x, $y)';

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is Position &&
          runtimeType == other.runtimeType &&
          x == other.x &&
          y == other.y;

  @override
  int get hashCode => x.hashCode ^ y.hashCode;
}

/// Represents a movement vector with speed and direction
class MovementVector {
  final double speed; // pixels per second
  final double direction; // radians
  final Position velocity; // x and y components

  MovementVector({
    required this.speed,
    required this.direction,
    required this.velocity,
  });

  /// Create a movement vector from two positions and time difference
  factory MovementVector.fromPositions(
    Position from,
    Position to,
    Duration timeDiff,
  ) {
    final distance = from.distanceTo(to);
    final timeInSeconds = timeDiff.inMilliseconds / 1000.0;
    final speed = timeInSeconds > 0 ? distance / timeInSeconds : 0.0;
    final direction = from.angleTo(to);

    final velocity = Position(
      (to.x - from.x) / timeInSeconds,
      (to.y - from.y) / timeInSeconds,
    );

    return MovementVector(
      speed: speed,
      direction: direction,
      velocity: velocity,
    );
  }

  /// Check if the movement is significant (above threshold)
  bool isSignificant({double minSpeed = 5.0}) => speed >= minSpeed;

  @override
  String toString() =>
      'MovementVector(speed: ${speed.toStringAsFixed(1)}, direction: ${(direction * 180 / pi).toStringAsFixed(1)}°)';
}
