import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../models/furniture.dart';
import '../../models/material_def.dart';
import '../../models/opening.dart';
import '../../models/room.dart';
import '../../models/wall.dart';

class FloorPlanPainter extends CustomPainter {
  final List<Wall> walls;
  final List<Room> rooms;
  final List<PlacedFurniture> furniture;
  final PlacedFurniture? selectedFurniture;
  final Wall? selectedWall;
  final Offset? drawStart;
  final Offset? drawCurrent;
  final Offset offset;
  final double scale;
  final double gridSize;
  final double planScale;
  final Color? floorColor;
  final double defaultWallThickness;
  final String defaultWallMaterialId;

  FloorPlanPainter({
    required this.walls,
    required this.rooms,
    required this.furniture,
    this.selectedFurniture,
    this.selectedWall,
    this.drawStart,
    this.drawCurrent,
    required this.offset,
    required this.scale,
    required this.gridSize,
    required this.planScale,
    this.floorColor,
    this.defaultWallThickness = 0.2,
    this.defaultWallMaterialId = 'wall_white',
  });

  Offset _toScreen(Offset world) => world * scale + offset;

  @override
  void paint(Canvas canvas, Size size) {
    final gridPaint = Paint()
      ..color = Colors.grey.withValues(alpha: 0.22)
      ..strokeWidth = 1;
    final worldTopLeft = (Offset.zero - offset) / scale;
    final worldBottomRight = (Offset(size.width, size.height) - offset) / scale;
    final startX = (worldTopLeft.dx / gridSize).floor() * gridSize;
    final startY = (worldTopLeft.dy / gridSize).floor() * gridSize;

    for (double x = startX; x < worldBottomRight.dx; x += gridSize) {
      canvas.drawLine(
        _toScreen(Offset(x, worldTopLeft.dy)),
        _toScreen(Offset(x, worldBottomRight.dy)),
        gridPaint,
      );
    }
    for (double y = startY; y < worldBottomRight.dy; y += gridSize) {
      canvas.drawLine(
        _toScreen(Offset(worldTopLeft.dx, y)),
        _toScreen(Offset(worldBottomRight.dx, y)),
        gridPaint,
      );
    }

    for (final room in rooms) {
      if (room.polygon.length < 3) continue;
      final path = Path();
      final first = _toScreen(room.polygon.first);
      path.moveTo(first.dx, first.dy);
      for (int i = 1; i < room.polygon.length; i++) {
        final p = _toScreen(room.polygon[i]);
        path.lineTo(p.dx, p.dy);
      }
      path.close();
      canvas.drawPath(path, Paint()..color = room.color);
      final center = _toScreen(room.centroid);
      final area = room.areaInSquareMeters(planScale);
      final tp = TextPainter(
        text: TextSpan(
          text: '${room.name}\n${area.toStringAsFixed(1)} m\u00b2',
          style: const TextStyle(
            color: Colors.black87,
            fontSize: 11,
            fontWeight: FontWeight.w600,
            height: 1.2,
          ),
        ),
        textAlign: TextAlign.center,
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(canvas, center - Offset(tp.width / 2, tp.height / 2));
    }

    for (final wall in walls) {
      _drawThickWall(canvas, wall, selected: wall == selectedWall);
    }
    for (final wall in walls) {
      for (final op in wall.openings) {
        _drawOpeningSymbol(canvas, wall, op);
      }
    }
    for (final wall in walls) {
      _drawWallLengthLabel(canvas, wall);
    }
    for (final f in furniture) {
      _drawFurniture(canvas, f, f == selectedFurniture);
    }

    if (drawStart != null && drawCurrent != null) {
      final preview = Wall(
        start: drawStart!,
        end: drawCurrent!,
        thickness: defaultWallThickness,
        materialId: defaultWallMaterialId,
        color: MaterialLibrary.byId(defaultWallMaterialId)?.color,
      );
      _drawThickWall(canvas, preview, previewColor: preview.color);
      _drawWallLengthLabel(canvas, preview, highlight: true);
    }
  }

  void _drawThickWall(
    Canvas canvas,
    Wall wall, {
    Color? previewColor,
    bool selected = false,
  }) {
    final thicknessPx = wall.thickness * planScale;
    final half = thicknessPx / 2;
    final dir = wall.direction;
    if (dir == Offset.zero) return;
    final normal = Offset(-dir.dy, dir.dx);

    final segments = <({double t0, double t1})>[];
    if (wall.openings.isEmpty) {
      segments.add((t0: 0.0, t1: 1.0));
    } else {
      final sorted = List<Opening>.from(wall.openings)
        ..sort((a, b) => a.position.compareTo(b.position));
      double cursor = 0.0;
      final wallLen = wall.length;
      for (final op in sorted) {
        final halfRel = (op.width * planScale / 2) / wallLen;
        final t0 = (op.position - halfRel).clamp(0.0, 1.0);
        final t1 = (op.position + halfRel).clamp(0.0, 1.0);
        if (t0 > cursor + 0.001) segments.add((t0: cursor, t1: t0));
        cursor = t1;
      }
      if (cursor < 0.999) segments.add((t0: cursor, t1: 1.0));
    }

    final fill = Paint()
      ..color = previewColor ?? wall.color
      ..style = PaintingStyle.fill;
    final stroke = Paint()
      ..color = selected
          ? const Color(0xFF1565C0)
          : (previewColor != null
              ? previewColor.withValues(alpha: 0.9)
              : const Color(0xFF37474F))
      ..style = PaintingStyle.stroke
      ..strokeWidth = selected ? 2.4 : 1.2;

    for (final seg in segments) {
      final a = wall.pointAt(seg.t0);
      final b = wall.pointAt(seg.t1);
      final p1 = _toScreen(a + normal * half);
      final p2 = _toScreen(b + normal * half);
      final p3 = _toScreen(b - normal * half);
      final p4 = _toScreen(a - normal * half);
      final path = Path()
        ..moveTo(p1.dx, p1.dy)
        ..lineTo(p2.dx, p2.dy)
        ..lineTo(p3.dx, p3.dy)
        ..lineTo(p4.dx, p4.dy)
        ..close();
      canvas.drawPath(path, fill);
      canvas.drawPath(path, stroke);
    }
  }

  void _drawWallLengthLabel(Canvas canvas, Wall wall, {bool highlight = false}) {
    final meters = wall.length / planScale;
    final cm = (meters * 100).round();
    if (cm < 5) return;
    final mid = _toScreen(wall.pointAt(0.5));
    final dir = wall.direction;
    final angle = math.atan2(dir.dy, dir.dx);
    final normal = Offset(-dir.dy, dir.dx);
    final labelPos = mid + normal * (12 * scale.clamp(0.8, 1.5));
    final tp = TextPainter(
      text: TextSpan(
        text: '$cm cm',
        style: TextStyle(
          color: highlight ? const Color(0xFF1B5E20) : const Color(0xFF37474F),
          fontSize: (11 * scale).clamp(10.0, 16.0),
          fontWeight: FontWeight.w700,
          backgroundColor: Colors.white.withValues(alpha: 0.85),
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    canvas.save();
    canvas.translate(labelPos.dx, labelPos.dy);
    var rot = angle;
    if (rot > math.pi / 2 || rot < -math.pi / 2) rot += math.pi;
    canvas.rotate(rot);
    tp.paint(canvas, Offset(-tp.width / 2, -tp.height / 2));
    canvas.restore();
  }

  void _drawOpeningSymbol(Canvas canvas, Wall wall, Opening opening) {
    final center = _toScreen(wall.pointAt(opening.position));
    final dir = wall.direction;
    final normal = Offset(-dir.dy, dir.dx);
    final isDoor = opening.type == OpeningType.door;
    final color = isDoor ? Colors.brown.shade700 : Colors.lightBlue.shade700;
    final halfW = (opening.width * planScale / 2) * scale;
    final halfH = math.max(4.0, wall.thickness * planScale * scale * 0.6);
    final path = Path()
      ..moveTo((center + dir * halfW + normal * halfH).dx,
          (center + dir * halfW + normal * halfH).dy)
      ..lineTo((center - dir * halfW + normal * halfH).dx,
          (center - dir * halfW + normal * halfH).dy)
      ..lineTo((center - dir * halfW - normal * halfH).dx,
          (center - dir * halfW - normal * halfH).dy)
      ..lineTo((center + dir * halfW - normal * halfH).dx,
          (center + dir * halfW - normal * halfH).dy)
      ..close();
    canvas.drawPath(path, Paint()..color = color.withValues(alpha: 0.95));
    canvas.drawPath(
      path,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2,
    );
    final cm = (opening.width * 100).round();
    final tp = TextPainter(
      text: TextSpan(
        text: '${isDoor ? 'T' : 'F'} $cm',
        style: TextStyle(
          color: Colors.white,
          fontSize: (9 * scale).clamp(8.0, 13.0),
          fontWeight: FontWeight.bold,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    tp.paint(canvas, center - Offset(tp.width / 2, tp.height / 2));
  }

  void _drawFurniture(Canvas canvas, PlacedFurniture f, bool selected) {
    final w = f.width * planScale * scale;
    final d = f.depth * planScale * scale;
    final center = _toScreen(f.position);
    canvas.save();
    canvas.translate(center.dx, center.dy);
    canvas.rotate(f.rotation);
    final rect = Rect.fromCenter(center: Offset.zero, width: w, height: d);
    final rrect = RRect.fromRectAndRadius(rect, const Radius.circular(3));
    canvas.drawRRect(
      rrect,
      Paint()..color = f.color.withValues(alpha: selected ? 1.0 : 0.88),
    );
    canvas.drawRRect(
      rrect,
      Paint()
        ..color = selected ? Colors.blueAccent : Colors.black54
        ..style = PaintingStyle.stroke
        ..strokeWidth = selected ? 2.2 : 1.0,
    );
    final tp = TextPainter(
      text: TextSpan(
        text: f.name,
        style: TextStyle(
          color: Colors.white,
          fontSize: (10 * scale).clamp(8.0, 13.0),
          fontWeight: FontWeight.w600,
        ),
      ),
      textDirection: TextDirection.ltr,
      maxLines: 1,
    )..layout(maxWidth: w - 4);
    tp.paint(canvas, Offset(-tp.width / 2, -tp.height / 2));
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant FloorPlanPainter oldDelegate) => true;
}
