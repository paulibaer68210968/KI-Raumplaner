import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:vector_math/vector_math_64.dart' as vm;
import '../../models/floor_plan.dart';
import '../../models/wall.dart';
import '../../models/opening.dart';
import '../../models/furniture.dart';

class Room3DViewer extends StatefulWidget {
  final FloorPlan plan;

  const Room3DViewer({super.key, required this.plan});

  @override
  State<Room3DViewer> createState() => _Room3DViewerState();
}

class _Room3DViewerState extends State<Room3DViewer> {
  double _rotationY = 0.6;
  double _rotationX = 0.4;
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
        _zoom = (_lastScale * details.scale).clamp(0.3, 4.0);
      } else {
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
                    furniture: widget.plan.furniture,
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
              'Wände, Öffnungen und Möbel werden in 3D dargestellt.',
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
  final List<PlacedFurniture> furniture;
  final double scale;
  final double rotationY;
  final double rotationX;
  final double zoom;
  final Offset pan;

  _Room3DPainter({
    required this.walls,
    required this.furniture,
    required this.scale,
    required this.rotationY,
    required this.rotationX,
    required this.zoom,
    required this.pan,
  });

  vm.Vector3 _toMeters(Offset p) {
    return vm.Vector3(p.dx / scale, 0, p.dy / scale);
  }

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2) + pan;

    final matrix = vm.Matrix4.identity()
      ..translateByVector3(vm.Vector3(center.dx, center.dy, 0))
      ..scaleByDouble(80.0 * zoom, 80.0 * zoom, 80.0 * zoom, 1.0)
      ..rotateX(rotationX)
      ..rotateY(rotationY);

    if (walls.isNotEmpty) {
      _drawFloor(canvas, matrix);
    }

    for (final wall in walls) {
      _drawWallWithOpenings(canvas, matrix, wall);
    }

    for (final f in furniture) {
      _drawFurnitureBox(canvas, matrix, f);
    }

    _drawAxes(canvas, matrix);
  }

  void _drawFurnitureBox(Canvas canvas, vm.Matrix4 matrix, PlacedFurniture f) {
    final pos = _toMeters(f.position);
    final w = f.width;
    final d = f.depth;
    final h = f.height;

    // Simple axis-aligned box for now (rotation can be added later)
    final hw = w / 2;
    final hd = d / 2;

    final corners = [
      vm.Vector3(pos.x - hw, 0, pos.z - hd),
      vm.Vector3(pos.x + hw, 0, pos.z - hd),
      vm.Vector3(pos.x + hw, 0, pos.z + hd),
      vm.Vector3(pos.x - hw, 0, pos.z + hd),
      vm.Vector3(pos.x - hw, h, pos.z - hd),
      vm.Vector3(pos.x + hw, h, pos.z - hd),
      vm.Vector3(pos.x + hw, h, pos.z + hd),
      vm.Vector3(pos.x - hw, h, pos.z + hd),
    ];

    final projected = corners.map((c) => _project(matrix, c)).toList();

    // Draw faces (simple, no proper depth sorting)
    final faces = [
      [0, 1, 2, 3], // bottom
      [4, 5, 6, 7], // top
      [0, 1, 5, 4],
      [1, 2, 6, 5],
      [2, 3, 7, 6],
      [3, 0, 4, 7],
    ];

    for (final face in faces) {
      final path = Path()
        ..moveTo(projected[face[0]].dx, projected[face[0]].dy)
        ..lineTo(projected[face[1]].dx, projected[face[1]].dy)
        ..lineTo(projected[face[2]].dx, projected[face[2]].dy)
        ..lineTo(projected[face[3]].dx, projected[face[3]].dy)
        ..close();

      canvas.drawPath(path, Paint()..color = f.color.withValues(alpha: 0.85));
      canvas.drawPath(
        path,
        Paint()
          ..color = Colors.black54
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.0,
      );
    }
  }

  void _drawFloor(Canvas canvas, vm.Matrix4 matrix) {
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

    canvas.drawPath(path, Paint()..color = const Color(0xFFB0BEC5).withValues(alpha: 0.5));
    canvas.drawPath(path, Paint()..color = const Color(0xFF78909C)..style = PaintingStyle.stroke..strokeWidth = 1.5);
  }

  void _drawWallWithOpenings(Canvas canvas, vm.Matrix4 matrix, Wall wall) {
    final startM = _toMeters(wall.start);
    final endM = _toMeters(wall.end);
    final dir = (endM - startM);
    final wallLen = dir.length;
    if (wallLen < 1e-6) return;

    final dirN = dir / wallLen;
    final h = wall.height;

    if (wall.openings.isEmpty) {
      _drawWallSegment(canvas, matrix, startM, endM, 0, h);
      return;
    }

    final sorted = List<Opening>.from(wall.openings)..sort((a, b) => a.position.compareTo(b.position));
    double cursor = 0.0;

    for (final op in sorted) {
      final half = (op.width / 2) / wallLen;
      final t0 = (op.position - half).clamp(0.0, 1.0);
      final t1 = (op.position + half).clamp(0.0, 1.0);

      if (t0 > cursor + 0.001) {
        final a = startM + dirN * (cursor * wallLen);
        final b = startM + dirN * (t0 * wallLen);
        _drawWallSegment(canvas, matrix, a, b, 0, h);
      }

      final sill = op.sillHeight;
      final top = (sill + op.height).clamp(0.0, h);

      if (sill > 0.05) {
        final a = startM + dirN * (t0 * wallLen);
        final b = startM + dirN * (t1 * wallLen);
        _drawWallSegment(canvas, matrix, a, b, 0, sill);
      }
      if (top < h - 0.05) {
        final a = startM + dirN * (t0 * wallLen);
        final b = startM + dirN * (t1 * wallLen);
        _drawWallSegment(canvas, matrix, a, b, top, h);
      }

      cursor = t1;
    }

    if (cursor < 0.999) {
      final a = startM + dirN * (cursor * wallLen);
      _drawWallSegment(canvas, matrix, a, endM, 0, h);
    }
  }

  void _drawWallSegment(Canvas canvas, vm.Matrix4 matrix, vm.Vector3 start, vm.Vector3 end, double y0, double y1) {
    final p1 = _project(matrix, start + vm.Vector3(0, y0, 0));
    final p2 = _project(matrix, end + vm.Vector3(0, y0, 0));
    final p3 = _project(matrix, end + vm.Vector3(0, y1, 0));
    final p4 = _project(matrix, start + vm.Vector3(0, y1, 0));

    final path = Path()
      ..moveTo(p1.dx, p1.dy)
      ..lineTo(p2.dx, p2.dy)
      ..lineTo(p3.dx, p3.dy)
      ..lineTo(p4.dx, p4.dy)
      ..close();

    canvas.drawPath(path, Paint()..color = const Color(0xFF546E7A));
    canvas.drawPath(path, Paint()..color = const Color(0xFF263238)..style = PaintingStyle.stroke..strokeWidth = 1.8);
  }

  void _drawAxes(Canvas canvas, vm.Matrix4 matrix) {
    final origin = _project(matrix, vm.Vector3.zero());
    canvas.drawLine(origin, _project(matrix, vm.Vector3(2, 0, 0)), Paint()..color = Colors.red..strokeWidth = 2);
    canvas.drawLine(origin, _project(matrix, vm.Vector3(0, 2, 0)), Paint()..color = Colors.green..strokeWidth = 2);
    canvas.drawLine(origin, _project(matrix, vm.Vector3(0, 0, 2)), Paint()..color = Colors.blue..strokeWidth = 2);
  }

  Offset _project(vm.Matrix4 matrix, vm.Vector3 point) {
    final transformed = matrix.transform3(point);
    final perspective = 1.0 / (1.0 + transformed.z * 0.15);
    return Offset(transformed.x * perspective, -transformed.y * perspective);
  }

  @override
  bool shouldRepaint(covariant _Room3DPainter oldDelegate) => true;
}
