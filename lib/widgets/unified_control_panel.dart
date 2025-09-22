import 'package:flutter/material.dart';

class UnifiedControlPanel extends StatefulWidget {
  final bool showTrails;
  final bool showCourtVisualization;
  final bool show2DCourtOverlay;
  final bool hasCourtCalibration;
  final int callbackCount;

  // Court visualization detail controls
  final bool showKeypoints;
  final bool showCourtLines;
  final bool showZones;
  final bool showGrid;

  // Heatmap controls
  final bool showHeatmap;
  final int selectedPlayer; // -1 for all players
  final List<int> availablePlayers;

  // Callbacks
  final VoidCallback onToggleTrails;
  final VoidCallback onToggleCourtVisualization;
  final VoidCallback onToggle2DCourt;
  final VoidCallback onOpenCourtSetup;
  final VoidCallback onResetTracking;
  final VoidCallback onRecoverEventSink;

  // Court visualization callbacks
  final Function(bool) onToggleKeypoints;
  final Function(bool) onToggleCourtLines;
  final Function(bool) onToggleZones;
  final Function(bool) onToggleGrid;

  // Heatmap callbacks
  final VoidCallback onToggleHeatmap;
  final Function(int) onPlayerSelected;

  const UnifiedControlPanel({
    super.key,
    required this.showTrails,
    required this.showCourtVisualization,
    required this.show2DCourtOverlay,
    required this.hasCourtCalibration,
    required this.callbackCount,
    required this.showKeypoints,
    required this.showCourtLines,
    required this.showZones,
    required this.showGrid,
    required this.showHeatmap,
    required this.selectedPlayer,
    required this.availablePlayers,
    required this.onToggleTrails,
    required this.onToggleCourtVisualization,
    required this.onToggle2DCourt,
    required this.onOpenCourtSetup,
    required this.onResetTracking,
    required this.onRecoverEventSink,
    required this.onToggleKeypoints,
    required this.onToggleCourtLines,
    required this.onToggleZones,
    required this.onToggleGrid,
    required this.onToggleHeatmap,
    required this.onPlayerSelected,
  });

  @override
  State<UnifiedControlPanel> createState() => _UnifiedControlPanelState();
}

class _UnifiedControlPanelState extends State<UnifiedControlPanel>
    with SingleTickerProviderStateMixin {
  bool _isExpanded = false;
  late AnimationController _animationController;
  late Animation<double> _expandAnimation;

  @override
  void initState() {
    super.initState();
    _animationController = AnimationController(
      duration: Duration(milliseconds: 200),
      vsync: this,
    );
    _expandAnimation = CurvedAnimation(
      parent: _animationController,
      curve: Curves.easeInOut,
    );
  }

  @override
  void dispose() {
    _animationController.dispose();
    super.dispose();
  }

  void _togglePanel() {
    setState(() {
      _isExpanded = !_isExpanded;
      if (_isExpanded) {
        _animationController.forward();
      } else {
        _animationController.reverse();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return Positioned(
      bottom: 30,
      right: 20,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          // Expanded controls panel
          AnimatedBuilder(
            animation: _expandAnimation,
            builder: (context, child) {
              return Transform.scale(
                scale: _expandAnimation.value,
                alignment: Alignment.bottomRight,
                child: Opacity(
                  opacity: _expandAnimation.value,
                  child: _isExpanded ? _buildControlsPanel() : Container(),
                ),
              );
            },
          ),

          SizedBox(height: 12),

          // Main toggle button
          FloatingActionButton(
            onPressed: _togglePanel,
            backgroundColor: _isExpanded ? Colors.red : Colors.blue,
            child: AnimatedRotation(
              turns: _isExpanded
                  ? 0.125
                  : 0, // 45 degree rotation when expanded
              duration: Duration(milliseconds: 200),
              child: Icon(
                _isExpanded ? Icons.close : Icons.tune,
                color: Colors.white,
              ),
            ),
            tooltip: _isExpanded ? 'Close controls' : 'Open controls',
          ),
        ],
      ),
    );
  }

  Widget _buildControlsPanel() {
    return Container(
      padding: EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.black87,
        borderRadius: BorderRadius.circular(12),
        boxShadow: [
          BoxShadow(color: Colors.black26, blurRadius: 8, offset: Offset(0, 2)),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Tracking section
          _buildSection('Tracking', Icons.track_changes, [
            _buildToggleButton(
              'Trails',
              widget.showTrails,
              Icons.timeline,
              Colors.green,
              widget.onToggleTrails,
            ),
            _buildActionButton(
              'Reset',
              Icons.refresh,
              Colors.red,
              widget.onResetTracking,
            ),
          ]),

          Divider(color: Colors.white24, height: 24),

          // Court section
          _buildSection('Court', Icons.sports_tennis, [
            _buildActionButton(
              'Setup',
              widget.hasCourtCalibration
                  ? Icons.sports_tennis
                  : Icons.sports_tennis_outlined,
              widget.hasCourtCalibration ? Colors.blue : Colors.orange,
              widget.onOpenCourtSetup,
            ),
            _buildToggleButton(
              '3D View',
              widget.showCourtVisualization,
              Icons.view_in_ar,
              Colors.purple,
              widget.onToggleCourtVisualization,
            ),
            _buildToggleButton(
              '2D Map',
              widget.show2DCourtOverlay,
              Icons.map,
              Colors.teal,
              widget.onToggle2DCourt,
            ),

            // Advanced court visualization controls (when 3D view is active)
            if (widget.showCourtVisualization &&
                widget.hasCourtCalibration) ...[
              SizedBox(
                width: 100,
                child: Divider(color: Colors.white24, height: 12),
              ),
              _buildFunctionToggleButton(
                'Points',
                widget.showKeypoints,
                Icons.place,
                Colors.red,
                widget.onToggleKeypoints,
              ),
              _buildFunctionToggleButton(
                'Lines',
                widget.showCourtLines,
                Icons.border_all,
                Colors.yellow,
                widget.onToggleCourtLines,
              ),
              _buildFunctionToggleButton(
                'Zones',
                widget.showZones,
                Icons.layers,
                Colors.green,
                widget.onToggleZones,
              ),
              _buildFunctionToggleButton(
                'Grid',
                widget.showGrid,
                Icons.grid_3x3,
                Colors.white,
                widget.onToggleGrid,
              ),
            ],
          ]),

          Divider(color: Colors.white24, height: 24),

          // Heatmap section - only show if 2D overlay is enabled
          if (widget.show2DCourtOverlay) ...[
            _buildSection('Heatmap', Icons.grid_on, [
              _buildToggleButton(
                'Show Heatmap',
                widget.showHeatmap,
                Icons.grid_on,
                Colors.teal,
                widget.onToggleHeatmap,
              ),
              if (widget.showHeatmap && widget.availablePlayers.isNotEmpty) ...[
                const SizedBox(height: 8),
                _buildPlayerSelector(),
              ],
            ]),
            Divider(color: Colors.white24, height: 24),
          ],

          // Debug section
          _buildSection('Debug', Icons.bug_report, [
            _buildActionButton(
              'Fix YOLO',
              Icons.sync_problem,
              widget.callbackCount > 0 ? Colors.orange : Colors.deepOrange,
              widget.onRecoverEventSink,
            ),
          ]),
        ],
      ),
    );
  }

  Widget _buildSection(String title, IconData icon, List<Widget> children) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(icon, color: Colors.white70, size: 16),
            SizedBox(width: 6),
            Text(
              title,
              style: TextStyle(
                color: Colors.white70,
                fontSize: 12,
                fontWeight: FontWeight.bold,
              ),
            ),
          ],
        ),
        SizedBox(height: 8),
        Wrap(spacing: 6, runSpacing: 6, children: children),
      ],
    );
  }

  Widget _buildToggleButton(
    String label,
    bool isActive,
    IconData icon,
    Color activeColor,
    VoidCallback onPressed,
  ) {
    return GestureDetector(
      onTap: onPressed,
      child: Container(
        padding: EdgeInsets.symmetric(horizontal: 8, vertical: 6),
        decoration: BoxDecoration(
          color: isActive ? activeColor : Colors.grey[700],
          borderRadius: BorderRadius.circular(6),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, color: Colors.white, size: 14),
            SizedBox(width: 4),
            Text(
              label,
              style: TextStyle(
                color: Colors.white,
                fontSize: 11,
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildActionButton(
    String label,
    IconData icon,
    Color color,
    VoidCallback onPressed,
  ) {
    return GestureDetector(
      onTap: onPressed,
      child: Container(
        padding: EdgeInsets.symmetric(horizontal: 8, vertical: 6),
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(6),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, color: Colors.white, size: 14),
            SizedBox(width: 4),
            Text(
              label,
              style: TextStyle(
                color: Colors.white,
                fontSize: 11,
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildFunctionToggleButton(
    String label,
    bool isActive,
    IconData icon,
    Color activeColor,
    Function(bool) onPressed,
  ) {
    return GestureDetector(
      onTap: () => onPressed(!isActive),
      child: Container(
        padding: EdgeInsets.symmetric(horizontal: 8, vertical: 6),
        decoration: BoxDecoration(
          color: isActive ? activeColor : Colors.grey[700],
          borderRadius: BorderRadius.circular(6),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, color: Colors.white, size: 14),
            SizedBox(width: 4),
            Text(
              label,
              style: TextStyle(
                color: Colors.white,
                fontSize: 11,
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Build player selector for heatmap visualization
  Widget _buildPlayerSelector() {
    final playerColors = [
      Colors.red,
      Colors.blue,
      Colors.green,
      Colors.orange,
      Colors.purple,
      Colors.teal,
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Player View',
          style: TextStyle(
            color: Colors.white70,
            fontSize: 12,
            fontWeight: FontWeight.w500,
          ),
        ),
        const SizedBox(height: 6),
        Wrap(
          spacing: 6,
          runSpacing: 4,
          children: [
            // All players button
            _buildPlayerButton(
              label: 'All',
              isSelected: widget.selectedPlayer == -1,
              color: Colors.grey[600]!,
              onTap: () => widget.onPlayerSelected(-1),
            ),
            // Individual player buttons
            ...widget.availablePlayers.map((playerId) {
              final colorIndex = playerId % playerColors.length;
              return _buildPlayerButton(
                label: 'P$playerId',
                isSelected: widget.selectedPlayer == playerId,
                color: playerColors[colorIndex],
                onTap: () => widget.onPlayerSelected(playerId),
              );
            }),
          ],
        ),
      ],
    );
  }

  /// Build individual player button
  Widget _buildPlayerButton({
    required String label,
    required bool isSelected,
    required Color color,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: isSelected ? color : color.withOpacity(0.3),
          borderRadius: BorderRadius.circular(12),
          border: isSelected
              ? Border.all(color: Colors.white, width: 2)
              : Border.all(color: color.withOpacity(0.5), width: 1),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: Colors.white,
            fontSize: 12,
            fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
          ),
        ),
      ),
    );
  }
}
