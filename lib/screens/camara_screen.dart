import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:ultralytics_yolo/yolo_result.dart';
import 'package:ultralytics_yolo/yolo_task.dart';
import 'package:ultralytics_yolo/yolo_view.dart';
import 'package:ultralytics_yolo/yolo_streaming_config.dart';
import '../services/person_tracker.dart';
import '../services/court_calibration_service.dart';
import '../models/tracked_person.dart';
import '../models/court_calibration.dart';
import '../widgets/movement_trail_painter.dart';
import '../widgets/court_setup_overlay.dart';
import '../widgets/court_visualization_overlay.dart';
import '../widgets/court_2d_overlay.dart';
import '../widgets/unified_control_panel.dart';

class CameraScreen extends StatefulWidget {
  const CameraScreen({super.key});

  @override
  _CameraScreenState createState() => _CameraScreenState();
}

class _CameraScreenState extends State<CameraScreen> {
  late YOLOViewController controller;
  List<YOLOResult> currentResults = [];
  List<YOLOResult> personDetections = [];

  // Person tracking system
  // Track when we last received results to detect event sink issues
  DateTime? _lastResultTime;
  int _resultCallbackCount = 0;
  int _yoloViewKey = 0; // Key to force YOLOView rebuild during recovery

  final PersonTracker _personTracker = PersonTracker();
  List<TrackedPerson> trackedPersons = [];
  bool showTrails = true; // Control trail visibility

  // Court calibration
  CourtCalibration? _courtCalibration;
  bool _showCourtSetupOverlay = false; // Control court setup overlay
  int _calibrationUpdateCounter =
      0; // Track calibration updates to force rebuilds

  // Court visualization controls
  bool _showCourtVisualization = false;
  bool _showKeypoints = true;
  bool _showCourtLines = true;
  bool _showZones = false;
  bool _showGrid = false;
  bool _show2DCourtOverlay = false;

  // Heatmap controls
  bool _showHeatmap = false;
  int _selectedPlayer = -1; // -1 means all players

  @override
  void initState() {
    super.initState();
    _initializeYOLOController();

    // Allow automatic orientation based on device rotation
    SystemChrome.setPreferredOrientations([
      DeviceOrientation.portraitUp,
      DeviceOrientation.portraitDown,
      DeviceOrientation.landscapeLeft,
      DeviceOrientation.landscapeRight,
    ]);

    // Add initialization delay to help with YOLO event sink timing and hot restart issues
    Future.delayed(Duration(milliseconds: 1000), () {
      if (mounted) {
        _loadCourtCalibration();
        print(
          '🔄 CameraScreen delayed initialization completed after hot restart',
        );
      }
    });

    // Add additional delay for PersonTracker stabilization after hot restart
    Future.delayed(Duration(milliseconds: 2000), () {
      if (mounted) {
        print(
          '🔄 PersonTracker stabilization period complete - ready for consistent tracking',
        );

        // Clear any stale tracking state and heatmap data for fresh start
        _personTracker.clearAll();

        // Reset YOLO callback counter to track post-restart performance
        _resultCallbackCount = 0;
        _lastResultTime = null;

        // Force a UI update to ensure tracking display is ready
        setState(() {
          trackedPersons = [];
          // Trigger rebuild to ensure tracking UI is properly initialized
        });
      }
    });

    // Start monitoring for event sink issues and auto-recovery
    _startEventSinkMonitoring();

    // Debug hot restart tracking issue
    print(
      '🔄 CameraScreen initState - PersonTracker initialized, trackedPersons count: ${trackedPersons.length}',
    );
  }

  void _initializeYOLOController() {
    controller = YOLOViewController();
    controller.setNumItemsThreshold(10);
    controller.setIoUThreshold(0.6);
  }

  void _startEventSinkMonitoring() {
    // Check every 5 seconds if we're still receiving callbacks
    Timer.periodic(Duration(seconds: 5), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }

      final now = DateTime.now();
      if (_lastResultTime != null) {
        final timeSinceLastResult = now.difference(_lastResultTime!);

        // If we haven't received results in 10 seconds, try to recover
        if (timeSinceLastResult.inSeconds > 10) {
          _recoverEventSink();
        }
      } else if (_resultCallbackCount == 0 &&
          now.difference(DateTime.now()).inSeconds > 15) {
        // If we've never received any callbacks after 15 seconds, try recovery
        _recoverEventSink();
      }
    });
  }

  void _recoverEventSink() {
    // Force complete YOLOView rebuild by changing its key
    setState(() {
      _yoloViewKey++;
      _initializeYOLOController();
    });

    // Reset tracking counters
    _resultCallbackCount = 0;
    _lastResultTime = null;
  }

  @override
  void dispose() {
    // Reset to default orientations when leaving
    SystemChrome.setPreferredOrientations([
      DeviceOrientation.portraitUp,
      DeviceOrientation.portraitDown,
      DeviceOrientation.landscapeLeft,
      DeviceOrientation.landscapeRight,
    ]);
    super.dispose();
  }

  Future<void> _loadCourtCalibration() async {
    final calibration = await CourtCalibrationService.loadCalibration();
    setState(() {
      _courtCalibration = calibration;
      _calibrationUpdateCounter++; // Increment to force widget rebuilds
      // Auto-enable visualization when calibration is loaded
      if (calibration != null && !_showCourtVisualization) {
        _showCourtVisualization = true;
        print('🏟️ Court calibration loaded, visualization auto-enabled');
      }
    });

    // Update PersonTracker with the new calibration for heatmap functionality
    _personTracker.setCourtCalibration(calibration);

    // If no calibration exists, optionally create a default one for testing
    // This can be removed once users set up their own calibration
  }

  void _openCourtSetup() {
    setState(() {
      _showCourtSetupOverlay = true;
    });
  }

  void _onCourtSetupComplete() async {
    // First hide the overlay
    setState(() {
      _showCourtSetupOverlay = false;
    });

    // Reload calibration from memory (should be immediate since it's in-memory)
    await _loadCourtCalibration();
    print(
      '🏟️ Court setup completed, calibration reloaded: ${_courtCalibration != null ? 'Success' : 'Failed'}',
    );

    if (_courtCalibration != null) {
      // Force a final state update to ensure all widgets rebuild
      setState(() {});
    }
  }

  void _onCourtSetupCancelled() {
    setState(() {
      _showCourtSetupOverlay = false;
    });
  }

  void _filterPersonDetections(List<YOLOResult> results) {
    // Filter only person detections using classIndex (more reliable than string matching)
    // In COCO dataset, person is class index 0
    final persons = results.where((result) {
      return result.classIndex == 0;
    }).toList();

    // Update person tracking system
    _personTracker.updateTracking(persons);

    setState(() {
      currentResults = results;
      personDetections = persons;
      // Make a defensive copy to avoid reference issues with PersonTracker's internal list
      trackedPersons = List.from(_personTracker.trackedPersons);
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Stack(
        children: [
          YOLOView(
            key: ValueKey(_yoloViewKey), // Force rebuild during recovery
            modelPath: 'yolo11n',
            task: YOLOTask.detect,
            controller: controller,
            showNativeUI: false, // Hide native UI controls
            streamingConfig: YOLOStreamingConfig.custom(
              maxFPS: 20, // Optimized for real-time tracking
              includeMasks: false,
              includeOriginalImage: false,
              includeDetections: true,
              includeProcessingTimeMs: true,
              includeFps: true,
              inferenceFrequency: 15, // Inference 15 times per second
            ),
            onResult: (results) {
              try {
                _resultCallbackCount++;
                _lastResultTime = DateTime.now();
                if (mounted && results.isNotEmpty) {
                  _filterPersonDetections(results);
                }
              } catch (e, stackTrace) {
                print('❌ Error in onResult callback: $e');
                print('Stack trace: $stackTrace');
              }
            },
          ),

          // Movement trail overlay - shows trails of tracked persons
          if (trackedPersons.isNotEmpty && showTrails)
            Positioned.fill(
              child: MovementTrailOverlay(trackedPersons: trackedPersons),
            ),

          // Court visualization overlay - shows court boundaries and zones
          if (_courtCalibration != null && _showCourtVisualization)
            Positioned.fill(
              child: CourtVisualizationOverlay(
                key: ValueKey(
                  '${_courtCalibration.hashCode}_$_calibrationUpdateCounter',
                ), // Force rebuild when calibration changes
                courtCalibration: _courtCalibration,
                screenSize: MediaQuery.of(context).size,
                showKeypoints: _showKeypoints,
                showCourtLines: _showCourtLines,
                showZones: _showZones,
                showGrid: _showGrid,
              ),
            ),

          // 2D Court overlay - shows top-down view with player positions
          if (_courtCalibration != null && _show2DCourtOverlay)
            Court2DOverlay(
              courtCalibration: _courtCalibration,
              trackedPersons: trackedPersons,
              showTrails: showTrails,
              showHeatmap: _showHeatmap,
              heatmapData: _personTracker.heatmapData,
            ),

          // Compact status bar - essential info only
          Positioned(
            top: 50,
            left: 20,
            right: 20,
            child: Container(
              padding: EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: Colors.black.withOpacity(0.7),
                borderRadius: BorderRadius.circular(20),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  // YOLO status indicator
                  Row(
                    children: [
                      Container(
                        width: 8,
                        height: 8,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: _resultCallbackCount > 0
                              ? (_lastResultTime != null &&
                                        DateTime.now()
                                                .difference(_lastResultTime!)
                                                .inSeconds <
                                            3
                                    ? Colors.green
                                    : Colors.yellow)
                              : Colors.red,
                        ),
                      ),
                      SizedBox(width: 6),
                      Text(
                        'YOLO: $_resultCallbackCount',
                        style: TextStyle(color: Colors.white, fontSize: 12),
                      ),
                    ],
                  ),

                  // Detection count
                  Row(
                    children: [
                      Icon(Icons.visibility, color: Colors.yellow, size: 16),
                      SizedBox(width: 4),
                      Text(
                        '${personDetections.length}',
                        style: TextStyle(
                          color: Colors.yellow,
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),

                  // Tracking count
                  Row(
                    children: [
                      Icon(Icons.track_changes, color: Colors.green, size: 16),
                      SizedBox(width: 4),
                      Text(
                        '${trackedPersons.length}',
                        style: TextStyle(
                          color: Colors.green,
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),

                  // Court status
                  Row(
                    children: [
                      Icon(
                        _courtCalibration != null
                            ? Icons.sports_tennis
                            : Icons.sports_tennis_outlined,
                        color: _courtCalibration != null
                            ? Colors.blue
                            : Colors.grey,
                        size: 16,
                      ),
                      SizedBox(width: 4),
                      Text(
                        _courtCalibration != null ? 'CAL' : 'N/C',
                        style: TextStyle(
                          color: _courtCalibration != null
                              ? Colors.blue
                              : Colors.grey,
                          fontSize: 10,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),

          // Court setup overlay (when active)
          if (_showCourtSetupOverlay)
            Positioned.fill(
              child: CourtSetupOverlay(
                onSetupComplete: _onCourtSetupComplete,
                onSetupCancelled: _onCourtSetupCancelled,
              ),
            ),

          // Unified control panel - replaces all scattered buttons
          UnifiedControlPanel(
            showTrails: showTrails,
            showCourtVisualization: _showCourtVisualization,
            show2DCourtOverlay: _show2DCourtOverlay,
            hasCourtCalibration: _courtCalibration != null,
            callbackCount: _resultCallbackCount,
            showKeypoints: _showKeypoints,
            showCourtLines: _showCourtLines,
            showZones: _showZones,
            showGrid: _showGrid,
            showHeatmap: _showHeatmap,
            selectedPlayer: _selectedPlayer,
            availablePlayers: _personTracker.heatmapData.playerIds,
            onToggleTrails: () {
              setState(() {
                showTrails = !showTrails;
              });
              print('� Feet trails ${showTrails ? 'enabled' : 'disabled'}');
            },
            onToggleCourtVisualization: () {
              setState(() {
                _showCourtVisualization = !_showCourtVisualization;
              });
              print(
                '🏟️ Court visualization ${_showCourtVisualization ? 'enabled' : 'disabled'}',
              );
            },
            onToggle2DCourt: () {
              setState(() {
                _show2DCourtOverlay = !_show2DCourtOverlay;
              });
              print(
                '🎯 2D Court overlay ${_show2DCourtOverlay ? 'enabled' : 'disabled'}',
              );
            },
            onOpenCourtSetup: _openCourtSetup,
            onResetTracking: () {
              _personTracker
                  .clearAll(); // Clears both tracking and heatmap data
              setState(() {
                trackedPersons = [];
              });
            },
            onRecoverEventSink: () {
              print('🔧 Manual event sink recovery triggered');
              _recoverEventSink();
            },
            onToggleKeypoints: (value) =>
                setState(() => _showKeypoints = value),
            onToggleCourtLines: (value) =>
                setState(() => _showCourtLines = value),
            onToggleZones: (value) => setState(() => _showZones = value),
            onToggleGrid: (value) => setState(() => _showGrid = value),
            onToggleHeatmap: () {
              setState(() {
                _showHeatmap = !_showHeatmap;
              });
              print('🔥 Heatmap ${_showHeatmap ? 'enabled' : 'disabled'}');
            },
            onPlayerSelected: (playerId) {
              setState(() {
                _selectedPlayer = playerId;
                _personTracker.heatmapData.setSelectedPlayer(playerId);
              });
              final playerName = playerId == -1
                  ? 'All Players'
                  : 'Player $playerId';
              print('👤 Heatmap view switched to: $playerName');
            },
          ),
        ],
      ),
    );
  }
}
