import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:vector_math/vector_math_64.dart' as vm;
import '../../models/floor_plan.dart';
import '../../models/wall.dart';

class Room3DViewer extends StatefulWidget {
  final FloorPlan plan;

  const Room3DViewer({super.key, required this.plan});

  @override
  State<Room3DViewer> createState() => _Room3DViewerState();
}

class _Room3DViewerState extends State<Room3DViewer> {
  // Kamera-Steuerung
  double _rotationY = 0.6; // horizontal
  double _rotationX = 0.4; // vertikal (Neigung)
  double _zoom = 1.0;
  Offset _pan = Offset.zero;

  Offset _lastFocal = Offset.zero;
  double _lastScale = 1.0;

  void _onScaleStart(ScaleStartDetails details) {
    _lastFocal = details.focalPoint;
    _lastScale = _zoom;
  }

  void _onScaleUpdate(ScaleUpdateDetails details) {
    setState(() {
      if (details.pointerCount >= 2) {
        // Zoom
        _zoom = (_lastScale * details.scale).clamp(0.3, 4.0);
      } else {
        // Rotation / Pan
        final delta = details.focalPoint - _lastFocal;
        _rotationY += delta.dx * 0.008;
        _rotationX = (_rotationX + delta.dy * 0.006).clamp(-0.2, 1.4);
        _lastFocal = details.focalPoint;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('3D Ansicht'),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            tooltip: 'Ansicht zurücksetzen',
            onPressed: () {
              setState(() {
                _rotationY = 0.6;
                _rotationX = 0.4;
                _zoom = 1.0;
                _pan = Offset.zero;
              });
            },
          ),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            child: GestureDetector(
              onScaleStart: _onScaleStart,
              onScaleUpdate: _onScaleUpdate,
              child: Container(
                color: const Color(0xFFE8EEF2),
                child: CustomPaint(
                  painter: _Room3DPainter(
                    walls: widget.plan.walls,
                    scale: widget.plan.scale,
                    rotationY: _rotationY,
                    rotationX: _rotationX,
                    zoom: _zoom,
                    pan: _pan,
                  ),
                  child: const SizedBox.expand(),
                ),
              ),
            ),
          ),
          Container(
            padding: const EdgeInsets.all(12),
            color: Theme.of(context).colorScheme.surfaceContainerHighest,
            child: const Text(
              'Ein Finger = Drehen  •  Zwei Finger = Zoomen\n'
              'Die Wände werden aus deinem 2D-Grundriss extrudiert.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 13),
            ),
          ),
        ],
      ),
    );
  }
}

class _Room3DPainter extends CustomPainter {
  final List<Wall> walls;
  final double scale; // px pro Meter aus dem 2D-Plan
  final double rotationY;
  final double rotationX;
  final double zoom;
  final Offset pan;

  _Room3DPainter({
    required this.walls,
    required this.scale,
    required this.rotationY,
    required this.rotationX,
    required this.zoom,
    required this.pan,
  });

  // 2D-Pixel → Meter
  vm.Vector3 _toMeters(Offset p) {
    return vm.Vector3(p.dx / scale, 0, p.dy / scale);
  }

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2) + pan;

    // Transformationsmatrix aufbauen
    final matrix = vm.Matrix4.identity()
      ..translateByVector3(vm.Vector3(center.dx, center.dy, 0))
      ..scaleByDouble(80.0 * zoom, 80.0 * zoom, 80.0 * zoom, 1.0) // Meter → Pixel
      ..rotateX(rotationX)
      ..rotateY(rotationY);

    // Boden zeichnen (einfaches Rechteck um den Plan)
    if (walls.isNotEmpty) {
      _drawFloor(canvas, matrix, size);
    }

    // Jede Wand als 3D-Quader (eigentlich 4 Punkte + Höhe)
    for (final wall in walls) {
      _drawWall(canvas, matrix, wall);
    }

    // Achsen-Hilfe (optional, dezent)
    _drawAxes(canvas, matrix);
  }

  void _drawFloor(Canvas canvas, vm.Matrix4 matrix, Size size) {
    // Bounding Box der Wände finden
    double minX = double.infinity, maxX = -double.infinity;
    double minZ = double.infinity, maxZ = -double.infinity;

    for (final w in walls) {
      final a = _toMeters(w.start);
      final b = _toMeters(w.end);
      minX = math.min(minX, math.min(a.x, b.x));
      maxX = math.max(maxX, math.max(a.x, b.x));
      minZ = math.min(minZ, math.min(a.z, b.z));
      maxZ = math.max(maxZ, math.max(a.z, b.z));
    }

    // Etwas Rand
    minX -= 1;
    maxX += 1;
    minZ -= 1;
    maxZ += 1;

    final points = [
      _project(matrix, vm.Vector3(minX, 0, minZ)),
      _project(matrix, vm.Vector3(maxX, 0, minZ)),
      _project(matrix, vm.Vector3(maxX, 0, maxZ)),
      _project(matrix, vm.Vector3(minX, 0, maxZ)),
    ];

    final path = Path()
      ..moveTo(points[0].dx, points[0].dy)
      ..lineTo(points[1].dx, points[1].dy)
      ..lineTo(points[2].dx, points[2].dy)
      ..lineTo(points[3].dx, points[3].dy)
      ..close();

    canvas.drawPath(
      path,
      Paint()
        ..color = const Color(0xFFB0BEC5).withValues(alpha: 0.5)
        ..style = PaintingStyle.fill,
    );
    canvas.drawPath(
      path,
      Paint()
        ..color = const Color(0xFF78909C)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5,
    );
  }

  void _drawWall(Canvas canvas, vm.Matrix4 matrix, Wall wall) {
    final start = _toMeters(wall.start);
    final end = _toMeters(wall.end);
    final h = wall.height;

    // Die 4 Eckpunkte der Wandfläche (vereinfacht – eine Seite)
    final p1 = _project(matrix, start);
    final p2 = _project(matrix, end);
    final p3 = _project(matrix, end + vm.Vector3(0, h, 0));
    final p4 = _project(matrix, start + vm.Vector3(0, h, 0));

    final path = Path()
      ..moveTo(p1.dx, p1.dy)
      ..lineTo(p2.dx, p2.dy)
      ..lineTo(p3.dx, p3.dy)
      ..lineTo(p4.dx, p4.dy)
      ..close();

    // Füllung
    canvas.drawPath(
      path,
      Paint()
        ..color = const Color(0xFF546E7A)
        ..style = PaintingStyle.fill,
    );

    // Kanten
    canvas.drawPath(
      path,
      Paint()
        ..color = const Color(0xFF263238)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.0,
    );
  }

  void _drawAxes(Canvas canvas, vm.Matrix4 matrix) {
    final origin = _project(matrix, vm.Vector3.zero());
    final xEnd = _project(matrix, vm.Vector3(2, 0, 0));
    final yEnd = _project(matrix, vm.Vector3(0, 2, 0));
    final zEnd = _project(matrix, vm.Vector3(0, 0, 2));

    final paintX = Paint()..color = Colors.red..strokeWidth = 2;
    final paintY = Paint()..color = Colors.green..strokeWidth = 2;
    final paintZ = Paint()..color = Colors.blue..strokeWidth = 2;

    canvas.drawLine(origin, xEnd, paintX);
    canvas.drawLine(origin, yEnd, paintY);
    canvas.drawLine(origin, zEnd, paintZ);
  }

  Offset _project(vm.Matrix4 matrix, vm.Vector3 point) {
    final transformed = matrix.transform3(point);
    // Einfache Perspektive (je weiter weg, desto kleiner)
    final perspective = 1.0 / (1.0 + transformed.z * 0.15);
    return Offset(
      transformed.x * perspective,
      -transformed.y * perspective, // Y nach oben
    );
  }

  @override
  bool shouldRepaint(covariant _Room3DPainter oldDelegate) {
    return oldDelegate.rotationY != rotationY ||
        oldDelegate.rotationX != rotationX ||
        oldDelegate.zoom != zoom ||
        oldDelegate.pan != pan ||
        oldDelegate.walls != walls;
  }
}
