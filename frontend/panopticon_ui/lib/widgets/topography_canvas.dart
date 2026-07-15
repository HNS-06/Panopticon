import 'dart:math';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../panopticon_state.dart';

class TopographyCanvas extends StatefulWidget {
  const TopographyCanvas({Key? key}) : super(key: key);

  @override
  State<TopographyCanvas> createState() => _TopographyCanvasState();
}

class _TopographyCanvasState extends State<TopographyCanvas> with SingleTickerProviderStateMixin {
  late AnimationController _animationController;
  final Map<String, Offset> _nodePositions = {};

  @override
  void initState() {
    super.initState();
    _animationController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 4),
    )..repeat();
  }

  @override
  void dispose() {
    _animationController.dispose();
    super.dispose();
  }

  void _handleTap(TapDownDetails details, Size canvasSize, List<Device> devices) {
    final state = Provider.of<PanopticonState>(context, listen: false);
    final tapPos = details.localPosition;
    
    // Check if user tapped a device node
    String? tappedMac;
    double minDistance = 24.0; // Click radius target
    
    _nodePositions.forEach((mac, pos) {
      final dist = (tapPos - pos).distance;
      if (dist < minDistance) {
        minDistance = dist;
        tappedMac = mac;
      }
    });

    if (tappedMac != null) {
      final dev = devices.firstWhere((d) => d.mac == tappedMac);
      state.selectDevice(dev);
    } else {
      state.selectDevice(null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = Provider.of<PanopticonState>(context);
    final devices = state.devices;
    final theme = Theme.of(context);
    final primaryColor = theme.colorScheme.primary;
    final secondaryColor = theme.colorScheme.secondary;

    return LayoutBuilder(
      builder: (context, constraints) {
        final canvasSize = Size(constraints.maxWidth, constraints.maxHeight);
        
        // Calculate and cache positions
        _calculatePositions(canvasSize, devices);

        return GestureDetector(
          onTapDown: (details) => _handleTap(details, canvasSize, devices),
          child: AnimatedBuilder(
            animation: _animationController,
            builder: (context, child) {
              return CustomPaint(
                size: canvasSize,
                painter: TopographyPainter(
                  devices: devices,
                  nodePositions: _nodePositions,
                  selectedMac: state.selectedDevice?.mac,
                  isScanActive: state.isScanRunning,
                  animValue: _animationController.value,
                  primaryColor: primaryColor,
                  secondaryColor: secondaryColor,
                ),
              );
            },
          ),
        );
      },
    );
  }

  void _calculatePositions(Size size, List<Device> devices) {
    _nodePositions.clear();
    if (size.width == 0 || size.height == 0) return;

    final center = Offset(size.width / 2, size.height / 2);
    _nodePositions["orchestrator"] = center;

    final trusted = devices.where((d) => d.trustStatus == 'trusted').toList();
    final unknown = devices.where((d) => d.trustStatus == 'unknown').toList();
    final stale = devices.where((d) => d.trustStatus == 'stale').toList();

    final rBase = min(size.width, size.height);
    final r1 = rBase * 0.22; // Trusted inner ring
    final r2 = rBase * 0.38; // Unknown middle ring
    final r3 = rBase * 0.45; // Stale outer ring

    _positionRingDevices(trusted, center, r1);
    _positionRingDevices(unknown, center, r2);
    _positionRingDevices(stale, center, r3);
  }

  void _positionRingDevices(List<Device> ringDevices, Offset center, double radius) {
    if (ringDevices.isEmpty) return;
    
    final count = ringDevices.length;
    final angleStep = 2 * pi / count;
    
    // Rotate offset slightly per ring to align nodes staggered
    final offsetAngle = radius * 0.05;

    for (int i = 0; i < count; i++) {
      final angle = i * angleStep + offsetAngle;
      final x = center.dx + radius * cos(angle);
      final y = center.dy + radius * sin(angle);
      _nodePositions[ringDevices[i].mac] = Offset(x, y);
    }
  }
}

class TopographyPainter extends CustomPainter {
  final List<Device> devices;
  final Map<String, Offset> nodePositions;
  final String? selectedMac;
  final bool isScanActive;
  final double animValue;
  final Color primaryColor;
  final Color secondaryColor;

  TopographyPainter({
    required this.devices,
    required this.nodePositions,
    required this.selectedMac,
    required this.isScanActive,
    required this.animValue,
    required this.primaryColor,
    required this.secondaryColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final rBase = min(size.width, size.height);

    // Paints
    final linePaint = Paint()
      ..color = primaryColor.withOpacity(0.12)
      ..strokeWidth = 1.0
      ..style = PaintingStyle.stroke;

    final gridPaint = Paint()
      ..color = primaryColor.withOpacity(0.03)
      ..strokeWidth = 0.5
      ..style = PaintingStyle.stroke;

    // Draw grid lines
    for (double i = 0; i < size.width; i += 40) {
      canvas.drawLine(Offset(i, 0), Offset(i, size.height), gridPaint);
    }
    for (double i = 0; i < size.height; i += 40) {
      canvas.drawLine(Offset(0, i), Offset(size.width, i), gridPaint);
    }

    // Draw concentric telemetry rings
    canvas.drawCircle(center, rBase * 0.22, linePaint);
    canvas.drawCircle(center, rBase * 0.38, linePaint);
    canvas.drawCircle(center, rBase * 0.45, linePaint);

    // If active scan, draw radar sweep
    if (isScanActive) {
      final sweepPaint = Paint()
        ..shader = SweepGradient(
          colors: [
            primaryColor.withOpacity(0.0),
            primaryColor.withOpacity(0.20),
          ],
          stops: const [0.8, 1.0],
          transform: GradientRotation(animValue * 2 * pi),
        ).createShader(Rect.fromCircle(center: center, radius: rBase * 0.45));
        
      canvas.drawCircle(center, rBase * 0.45, sweepPaint);
    }

    // Draw connections to nodes
    nodePositions.forEach((mac, pos) {
      if (mac == "orchestrator") return;
      
      final dev = devices.firstWhere((d) => d.mac == mac);
      Color lineColor = primaryColor.withOpacity(0.18); // Trusted/Default
      if (dev.trustStatus == 'unknown') {
        lineColor = secondaryColor.withOpacity(0.22); // Unknown
      } else if (dev.trustStatus == 'stale') {
        lineColor = Colors.grey.withOpacity(0.08);
      }

      final connectionPaint = Paint()
        ..color = lineColor
        ..strokeWidth = 1.2
        ..style = PaintingStyle.stroke;
      
      canvas.drawLine(center, pos, connectionPaint);

      // Draw moving telemetry signal dots on lines if scan is active
      if (isScanActive) {
        final t = (animValue * 1.5) % 1.0;
        final signalPos = Offset.lerp(center, pos, t)!;
        canvas.drawCircle(
          signalPos,
          2.5,
          Paint()..color = (dev.trustStatus == 'unknown') ? secondaryColor : primaryColor,
        );
      }
    });

    // Draw orchestrator core (center node)
    final corePaint = Paint()
      ..color = primaryColor
      ..style = PaintingStyle.fill;
    
    // Core outer breathe ring
    final coreBreatheRadius = 15.0 + 5.0 * sin(animValue * 2 * pi);
    final coreBreathePaint = Paint()
      ..color = primaryColor.withOpacity(0.12)
      ..style = PaintingStyle.fill;
    canvas.drawCircle(center, coreBreatheRadius, coreBreathePaint);
    canvas.drawCircle(center, 8.0, corePaint);

    // Label for orchestrator core
    _drawText(canvas, center + const Offset(0, 16), "CORE_ORCHESTRATOR", primaryColor, fontSize: 9);

    // Draw device nodes
    nodePositions.forEach((mac, pos) {
      if (mac == "orchestrator") return;
      
      final dev = devices.firstWhere((d) => d.mac == mac);
      final isSelected = (mac == selectedMac);
      
      Color nodeColor = primaryColor;
      if (dev.trustStatus == 'unknown') {
        nodeColor = secondaryColor;
      } else if (dev.trustStatus == 'stale') {
        nodeColor = Colors.grey;
      }

      // Draw halo ring around selected
      if (isSelected) {
        canvas.drawCircle(
          pos,
          11.0,
          Paint()
            ..color = nodeColor.withOpacity(0.25)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.5,
        );
      }

      // Pulse ring for unknown devices
      if (dev.trustStatus == 'unknown') {
        final pulseRadius = 6.0 + 4.0 * sin(animValue * 4 * pi);
        canvas.drawCircle(
          pos,
          pulseRadius,
          Paint()
            ..color = nodeColor.withOpacity(0.12)
            ..style = PaintingStyle.fill,
        );
      }

      // Draw node circle
      canvas.drawCircle(pos, 5.0, Paint()..color = nodeColor);

      // Device name or IP details text
      final label = dev.name.isNotEmpty ? dev.name : dev.ip;
      final labelColor = (dev.trustStatus == 'stale') ? Colors.grey : Colors.white;
      _drawText(canvas, pos + const Offset(0, 10), label, labelColor, fontSize: 8);
    });
  }

  void _drawText(Canvas canvas, Offset pos, String text, Color color, {double fontSize = 8}) {
    final textPainter = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(
          fontFamily: 'monospace',
          fontSize: fontSize,
          color: color,
          fontWeight: FontWeight.bold,
          backgroundColor: Colors.black.withOpacity(0.5),
        ),
      ),
      textDirection: TextDirection.ltr,
    );
    textPainter.layout();
    textPainter.paint(canvas, pos - Offset(textPainter.width / 2, 0));
  }

  @override
  bool shouldRepaint(covariant TopographyPainter oldDelegate) {
    return oldDelegate.devices != devices ||
        oldDelegate.selectedMac != selectedMac ||
        oldDelegate.isScanActive != isScanActive ||
        oldDelegate.animValue != animValue ||
        oldDelegate.primaryColor != primaryColor ||
        oldDelegate.secondaryColor != secondaryColor;
  }
}
