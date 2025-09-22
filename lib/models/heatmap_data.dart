import 'dart:math';
import 'package:flutter/material.dart';
import 'position.dart';

/// Individual player's heatmap data
class PlayerHeatmapData {
  static const int gridWidth = 32;
  static const int gridHeight = 50;

  final int playerId;
  final Color baseColor;
  late List<List<int>> _activityGrid;
  int _totalSamples = 0;
  int _maxActivity = 0;

  PlayerHeatmapData({required this.playerId, required this.baseColor}) {
    _initializeGrid();
  }

  void _initializeGrid() {
    _activityGrid = List.generate(gridHeight, (_) => List.filled(gridWidth, 0));
    _totalSamples = 0;
    _maxActivity = 0;
  }

  void addSample(Position courtPosition) {
    // Convert court coordinates to grid indices
    final x = (courtPosition.x / HeatmapData.courtWidth * gridWidth)
        .clamp(0, gridWidth - 1)
        .floor();
    final y = (courtPosition.y / HeatmapData.courtLength * gridHeight)
        .clamp(0, gridHeight - 1)
        .floor();

    _activityGrid[y][x]++;
    _totalSamples++;
    _maxActivity = max(_maxActivity, _activityGrid[y][x]);
  }

  double getIntensity(int gridX, int gridY) {
    if (gridX < 0 || gridX >= gridWidth || gridY < 0 || gridY >= gridHeight) {
      return 0.0;
    }

    if (_maxActivity == 0) return 0.0;

    return _activityGrid[gridY][gridX] / _maxActivity;
  }

  int getActivityCount(int gridX, int gridY) {
    if (gridX < 0 || gridX >= gridWidth || gridY < 0 || gridY >= gridHeight) {
      return 0;
    }
    return _activityGrid[gridY][gridX];
  }

  void clear() {
    _initializeGrid();
  }

  bool get hasData => _totalSamples > 0;
  int get totalSamples => _totalSamples;
  int get maxActivity => _maxActivity;
}

/// Represents heatmap data for tracking multiple players' activity on the squash court
class HeatmapData {
  // Grid resolution for the heatmap (higher = more detail)
  static const int gridWidth = 32;
  static const int gridHeight = 50; // Longer court dimension

  // Court dimensions in meters (matching Court2DPainter constants)
  static const double courtLength = 9.75;
  static const double courtWidth = 6.4;

  // Player-specific heatmap data
  final Map<int, PlayerHeatmapData> _playerData = {};

  // Currently selected player for display (-1 means all players)
  int _selectedPlayer = -1;

  // Player color schemes
  static const List<Color> playerColors = [
    Colors.red,
    Colors.blue,
    Colors.green,
    Colors.orange,
    Colors.purple,
    Colors.teal,
  ];

  HeatmapData();

  /// Add a position sample to the heatmap for a specific player
  void addSample(Position courtPosition, int playerId) {
    _ensurePlayerExists(playerId);
    _playerData[playerId]!.addSample(courtPosition);
  }

  /// Ensure a player exists in the data map
  void _ensurePlayerExists(int playerId) {
    if (!_playerData.containsKey(playerId)) {
      final colorIndex = playerId % playerColors.length;
      _playerData[playerId] = PlayerHeatmapData(
        playerId: playerId,
        baseColor: playerColors[colorIndex],
      );
    }
  }

  /// Get the normalized activity intensity at a specific grid cell for the selected player
  double getIntensity(int gridX, int gridY) {
    if (_selectedPlayer == -1) {
      // Combined intensity from all players
      double maxIntensity = 0.0;
      for (final playerData in _playerData.values) {
        maxIntensity = max(maxIntensity, playerData.getIntensity(gridX, gridY));
      }
      return maxIntensity;
    } else {
      final playerData = _playerData[_selectedPlayer];
      return playerData?.getIntensity(gridX, gridY) ?? 0.0;
    }
  }

  /// Get the raw activity count at a specific grid cell
  int getActivityCount(int gridX, int gridY, {int? playerId}) {
    if (playerId != null) {
      return _playerData[playerId]?.getActivityCount(gridX, gridY) ?? 0;
    }

    if (_selectedPlayer == -1) {
      // Combined count from all players
      int totalCount = 0;
      for (final playerData in _playerData.values) {
        totalCount += playerData.getActivityCount(gridX, gridY);
      }
      return totalCount;
    } else {
      return _playerData[_selectedPlayer]?.getActivityCount(gridX, gridY) ?? 0;
    }
  }

  /// Get a color for the given intensity with enhanced gradients
  /// Uses different color schemes based on player or combined view
  Color getHeatColor(double intensity, {double opacity = 0.9}) {
    if (intensity <= 0.0) return Colors.transparent;

    // Clamp intensity to avoid overflow
    intensity = intensity.clamp(0.0, 1.0);

    Color baseColor;
    if (_selectedPlayer == -1) {
      // Multi-player view uses traditional heat colors
      baseColor = _getTraditionalHeatColor(intensity);
    } else {
      // Single player view uses player-specific colors
      final playerData = _playerData[_selectedPlayer];
      baseColor = playerData?.baseColor ?? Colors.red;
    }

    // Enhanced gradient with better frequency differentiation
    return _applyIntensityGradient(baseColor, intensity, opacity);
  }

  /// Traditional blue-to-red heat gradient for multi-player view
  Color _getTraditionalHeatColor(double intensity) {
    if (intensity < 0.25) {
      // Blue to cyan transition (low activity)
      final t = intensity * 4.0;
      return Color.lerp(Colors.blue, Colors.cyan, t) ?? Colors.blue;
    } else if (intensity < 0.5) {
      // Cyan to green transition (medium-low activity)
      final t = (intensity - 0.25) * 4.0;
      return Color.lerp(Colors.cyan, Colors.green, t) ?? Colors.green;
    } else if (intensity < 0.75) {
      // Green to yellow transition (medium-high activity)
      final t = (intensity - 0.5) * 4.0;
      return Color.lerp(Colors.green, Colors.yellow, t) ?? Colors.yellow;
    } else {
      // Yellow to red transition (high activity)
      final t = (intensity - 0.75) * 4.0;
      return Color.lerp(Colors.yellow, Colors.red, t) ?? Colors.red;
    }
  }

  /// Apply intensity-based gradient to base color
  Color _applyIntensityGradient(
    Color baseColor,
    double intensity,
    double opacity,
  ) {
    // For very high intensity (top 10%), make it very bright
    if (intensity > 0.9) {
      return baseColor.withValues(alpha: opacity * 1.0);
    }
    // For high intensity (top 25%), make it bright
    else if (intensity > 0.75) {
      return baseColor.withValues(alpha: opacity * 0.9);
    }
    // For medium intensity (25-75%), more visible
    else if (intensity > 0.25) {
      final adjustedOpacity = opacity * (0.5 + (intensity - 0.25) * 0.8);
      return baseColor.withValues(alpha: adjustedOpacity);
    }
    // For low intensity, still quite visible
    else {
      final adjustedOpacity = opacity * (0.3 + intensity * 0.5);
      return baseColor.withValues(alpha: adjustedOpacity);
    }
  }

  /// Set the selected player for display
  void setSelectedPlayer(int playerId) {
    _selectedPlayer = playerId;
  }

  /// Show all players combined
  void showAllPlayers() {
    _selectedPlayer = -1;
  }

  /// Get current selected player (-1 means all players)
  int get selectedPlayer => _selectedPlayer;

  /// Get list of all player IDs
  List<int> get playerIds => _playerData.keys.toList()..sort();

  /// Get player color for a specific player
  Color getPlayerColor(int playerId) {
    return _playerData[playerId]?.baseColor ??
        playerColors[playerId % playerColors.length];
  }

  /// Clear all heatmap data
  void clear() {
    _playerData.clear();
  }

  /// Clear data for a specific player
  void clearPlayer(int playerId) {
    _playerData[playerId]?.clear();
  }

  /// Get statistics about the heatmap
  HeatmapStats get stats {
    int totalSamples = 0;
    int maxActivity = 0;

    for (final playerData in _playerData.values) {
      totalSamples += playerData.totalSamples;
      maxActivity = max(maxActivity, playerData.maxActivity);
    }

    return HeatmapStats(
      totalSamples: totalSamples,
      maxActivity: maxActivity,
      gridWidth: gridWidth,
      gridHeight: gridHeight,
      playerCount: _playerData.length,
    );
  }

  /// Check if heatmap has any data
  bool get hasData => _playerData.values.any((data) => data.hasData);

  /// Check if a specific player has data
  bool hasPlayerData(int playerId) {
    return _playerData[playerId]?.hasData ?? false;
  }
}

/// Statistics about the heatmap data
class HeatmapStats {
  final int totalSamples;
  final int maxActivity;
  final int gridWidth;
  final int gridHeight;
  final int playerCount;

  const HeatmapStats({
    required this.totalSamples,
    required this.maxActivity,
    required this.gridWidth,
    required this.gridHeight,
    required this.playerCount,
  });

  @override
  String toString() {
    return 'HeatmapStats(samples: $totalSamples, max: $maxActivity, grid: ${gridWidth}x$gridHeight, players: $playerCount)';
  }
}
