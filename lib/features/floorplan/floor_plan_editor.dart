import 'package:flutter/material.dart';
import '../../models/wall.dart';
import '../../models/floor_plan.dart';
import '../../models/opening.dart';
import '../../models/room.dart';
import '../../services/room_detector.dart';
import '../room3d/room_3d_viewer.dart';

enum EditorTool { drawWall, door, window, pan }

class FloorPlanEditor extends StatefulWidget {
  const FloorPlanEditor({super.key});

  @override
  State<FloorPlanEditor> createState() => _FloorPlanEditorState();
}

class _FloorPlanEditorState extends State<FloorPlanEditor> {
  FloorPlan plan = FloorPlan(name: 'Mein Grundriss');
  EditorTool currentTool = EditorTool.drawWall;
  List<Room> detectedRooms = [];

  // Für das Zeichnen einer neuen Wand
  Offset? _drawStart;
  Offset? _drawCurrent;

  // Transformation (Pan & Zoom)
  Offset _offset = Offset.zero;
  double _scale = 1.0;
  Offset _lastFocalPoint = Offset.zero;
  double _lastScale = 1.0;

  static const double gridSize = 20.0;

  Offset _snap(Offset point) {
    final dx = (point.dx / gridSize).round() * gridSize;
    final dy = (point.dy / gridSize).round() * gridSize;
    return Offset(dx, dy);
  }

  Offset _screenToWorld(Offset screen) {
    return (screen - _offset) / _scale;
  }

  void _updateRooms() {
    detectedRooms = RoomDetector.detect(plan.walls);
  }

  // ---------- Gesten ----------

  void _onScaleStart(ScaleStartDetails details) {
    _lastFocalPoint = details.focalPoint;
    _lastScale = _scale;

    if (details.pointerCount == 1) {
      final world = _screenToWorld(details.localFocalPoint);

      if (currentTool == EditorTool.drawWall) {
        final snapped = _snap(world);
        setState(() {
          _drawStart = snapped;
          _drawCurrent = snapped;
        });
      } else if (currentTool == EditorTool.door || currentTool == EditorTool.window) {
        _tryPlaceOpening(world);
      }
    }
  }

  void _onScaleUpdate(ScaleUpdateDetails details) {
    if (details.pointerCount >= 2 || currentTool == EditorTool.pan) {
      setState(() {
        _scale = (_lastScale * details.scale).clamp(0.3, 5.0);
        final delta = details.focalPoint - _lastFocalPoint;
        _offset += delta;
        _lastFocalPoint = details.focalPoint;
      });
    } else if (currentTool == EditorTool.drawWall && _drawStart != null) {
      final world = _snap(_screenToWorld(details.localFocalPoint));
      setState(() {
        _drawCurrent = world;
      });
    }
  }

  void _onScaleEnd(ScaleEndDetails details) {
    if (currentTool == EditorTool.drawWall &&
        _drawStart != null &&
        _drawCurrent != null) {
      final start = _drawStart!;
      final end = _drawCurrent!;

      if ((end - start).distance > 10) {
        setState(() {
          plan.walls.add(Wall(start: start, end: end));
          _updateRooms();
        });
      }
    }
    setState(() {
      _drawStart = null;
      _drawCurrent = null;
    });
  }

  // ---------- Öffnungen platzieren ----------

  void _tryPlaceOpening(Offset worldPoint) {
    if (plan.walls.isEmpty) return;

    // Nächste Wand finden
    Wall? closestWall;
    double closestDist = 40.0; // max Abstand in Welt-Pixeln
    double bestT = 0.5;

    for (final wall in plan.walls) {
      final result = _distanceToSegment(worldPoint, wall.start, wall.end);
      if (result.distance < closestDist) {
        closestDist = result.distance;
        closestWall = wall;
        bestT = result.t;
      }
    }

    if (closestWall == null) return;

    final isDoor = currentTool == EditorTool.door;
    final opening = Opening(
      type: isDoor ? OpeningType.door : OpeningType.window,
      position: bestT.clamp(0.1, 0.9),
      width: isDoor ? 0.9 : 1.2, // Meter
      height: isDoor ? 2.1 : 1.4,
      sillHeight: isDoor ? 0.0 : 0.9,
    );

    // Position in relative Länge umrechnen (width in Metern → relative)
    // scale = px pro Meter → widthPx = width * scale
    final wallLenPx = closestWall.length;
    final widthPx = opening.width * plan.scale;
    final halfRel = (widthPx / 2) / wallLenPx;

    // Sicherstellen, dass die Öffnung nicht über die Wand ragt
    opening.position = opening.position.clamp(halfRel + 0.02, 1.0 - halfRel - 0.02);

    setState(() {
      closestWall!.openings.add(opening);
    });
  }

  /// Abstand eines Punktes zu einer Strecke + Parameter t (0..1)
  ({double distance, double t}) _distanceToSegment(Offset p, Offset a, Offset b) {
    final ab = b - a;
    final len2 = ab.dx * ab.dx + ab.dy * ab.dy;
    if (len2 < 1e-8) {
      return (distance: (p - a).distance, t: 0.0);
    }
    var t = ((p.dx - a.dx) * ab.dx + (p.dy - a.dy) * ab.dy) / len2;
    t = t.clamp(0.0, 1.0);
    final proj = Offset(a.dx + ab.dx * t, a.dy + ab.dy * t);
    return (distance: (p - proj).distance, t: t);
  }

  // ---------- Aktionen ----------

  void _clearAll() {
    setState(() {
      plan.walls.clear();
      detectedRooms = [];
    });
  }

  void _undo() {
    if (plan.walls.isNotEmpty) {
      setState(() {
        plan.walls.removeLast();
        _updateRooms();
      });
    }
  }

  void _open3D() {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => Room3DViewer(plan: plan),
      ),
    );
  }

  String get _hintText {
    switch (currentTool) {
      case EditorTool.drawWall:
        return 'Tippe und ziehe, um eine Wand zu zeichnen. Zwei Finger = Zoom/Pan.';
      case EditorTool.door:
        return 'Tippe auf eine Wand, um eine Tür zu setzen.';
      case EditorTool.window:
        return 'Tippe auf eine Wand, um ein Fenster zu setzen.';
      case EditorTool.pan:
        return 'Zwei Finger zum Zoomen und Verschieben.';
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(plan.name),
        actions: [
          if (detectedRooms.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: Center(
                child: Text(
                  '${detectedRooms.length} Raum${detectedRooms.length == 1 ? '' : 'e'}',
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
              ),
            ),
          IconButton(
            icon: const Icon(Icons.undo),
            onPressed: plan.walls.isEmpty ? null : _undo,
            tooltip: 'Rückgängig',
          ),
          IconButton(
            icon: const Icon(Icons.delete_outline),
            onPressed: plan.walls.isEmpty ? null : _clearAll,
            tooltip: 'Alles löschen',
          ),
          IconButton(
            icon: const Icon(Icons.view_in_ar),
            onPressed: plan.walls.isEmpty ? null : _open3D,
            tooltip: 'In 3D ansehen',
          ),
        ],
      ),
      body: Column(
        children: [
          // Werkzeugleiste
          Container(
            color: Theme.of(context).colorScheme.surfaceContainerHighest,
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  _ToolButton(
                    icon: Icons.edit,
                    label: 'Wand',
                    selected: currentTool == EditorTool.drawWall,
                    onTap: () => setState(() => currentTool = EditorTool.drawWall),
                  ),
                  const SizedBox(width: 4),
                  _ToolButton(
                    icon: Icons.door_front_door,
                    label: 'Tür',
                    selected: currentTool == EditorTool.door,
                    onTap: () => setState(() => currentTool = EditorTool.door),
                  ),
                  const SizedBox(width: 4),
                  _ToolButton(
                    icon: Icons.window,
                    label: 'Fenster',
                    selected: currentTool == EditorTool.window,
                    onTap: () => setState(() => currentTool = EditorTool.window),
                  ),
                  const SizedBox(width: 4),
                  _ToolButton(
                    icon: Icons.pan_tool_alt,
                    label: 'Verschieben',
                    selected: currentTool == EditorTool.pan,
                    onTap: () => setState(() => currentTool = EditorTool.pan),
                  ),
                  const SizedBox(width: 12),
                  Text(
                    '${plan.walls.length} Wände',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ],
              ),
            ),
          ),

          // Zeichenfläche
          Expanded(
            child: LayoutBuilder(
              builder: (context, constraints) {
                return GestureDetector(
                  onScaleStart: _onScaleStart,
                  onScaleUpdate: _onScaleUpdate,
                  onScaleEnd: _onScaleEnd,
                  child: Container(
                    color: const Color(0xFFF5F5F5),
                    child: CustomPaint(
                      painter: _FloorPlanPainter(
                        walls: plan.walls,
                        rooms: detectedRooms,
                        drawStart: _drawStart,
                        drawCurrent: _drawCurrent,
                        offset: _offset,
                        scale: _scale,
                        gridSize: gridSize,
                        planScale: plan.scale,
                      ),
                      size: Size(constraints.maxWidth, constraints.maxHeight),
                    ),
                  ),
                );
              },
            ),
          ),

          // Hinweis + Raumflächen
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(12),
            color: Theme.of(context).colorScheme.primaryContainer.withValues(alpha: 0.3),
            child: Column(
              children: [
                Text(
                  _hintText,
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.bodySmall,
                ),
                if (detectedRooms.isNotEmpty) ...[
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 8,
                    runSpacing: 4,
                    alignment: WrapAlignment.center,
                    children: detectedRooms.map((r) {
                      final area = r.areaInSquareMeters(plan.scale);
                      return Chip(
                        label: Text('${r.name}: ${area.toStringAsFixed(1)} m²'),
                        visualDensity: VisualDensity.compact,
                        materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      );
                    }).toList(),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ToolButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _ToolButton({
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: selected
          ? Theme.of(context).colorScheme.primary
          : Colors.transparent,
      borderRadius: BorderRadius.circular(8),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(8),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          child: Row(
            children: [
              Icon(
                icon,
                size: 18,
                color: selected
                    ? Theme.of(context).colorScheme.onPrimary
                    : Theme.of(context).colorScheme.onSurface,
              ),
              const SizedBox(width: 4),
              Text(
                label,
                style: TextStyle(
                  fontSize: 13,
                  color: selected
                      ? Theme.of(context).colorScheme.onPrimary
                      : Theme.of(context).colorScheme.onSurface,
                  fontWeight: selected ? FontWeight.w600 : FontWeight.normal,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _FloorPlanPainter extends CustomPainter {
  final List<Wall> walls;
  final List<Room> rooms;
  final Offset? drawStart;
  final Offset? drawCurrent;
  final Offset offset;
  final double scale;
  final double gridSize;
  final double planScale; // px pro Meter

  _FloorPlanPainter({
    required this.walls,
    required this.rooms,
    this.drawStart,
    this.drawCurrent,
    required this.offset,
    required this.scale,
    required this.gridSize,
    required this.planScale,
  });

  @override
  void paint(Canvas canvas, Size size) {
    // Grid
    final gridPaint = Paint()
      ..color = Colors.grey.withValues(alpha: 0.25)
      ..strokeWidth = 1;

    final worldTopLeft = (Offset.zero - offset) / scale;
    final worldBottomRight = (Offset(size.width, size.height) - offset) / scale;

    final startX = (worldTopLeft.dx / gridSize).floor() * gridSize;
    final startY = (worldTopLeft.dy / gridSize).floor() * gridSize;

    for (double x = startX; x < worldBottomRight.dx; x += gridSize) {
      final p1 = Offset(x, worldTopLeft.dy) * scale + offset;
      final p2 = Offset(x, worldBottomRight.dy) * scale + offset;
      canvas.drawLine(p1, p2, gridPaint);
    }
    for (double y = startY; y < worldBottomRight.dy; y += gridSize) {
      final p1 = Offset(worldTopLeft.dx, y) * scale + offset;
      final p2 = Offset(worldBottomRight.dx, y) * scale + offset;
      canvas.drawLine(p1, p2, gridPaint);
    }

    // Räume füllen
    for (final room in rooms) {
      if (room.polygon.length < 3) continue;
      final path = Path();
      final first = room.polygon.first * scale + offset;
      path.moveTo(first.dx, first.dy);
      for (int i = 1; i < room.polygon.length; i++) {
        final p = room.polygon[i] * scale + offset;
        path.lineTo(p.dx, p.dy);
      }
      path.close();
      canvas.drawPath(path, Paint()..color = room.color);

      // Name + Fläche
      final center = room.centroid * scale + offset;
      final area = room.areaInSquareMeters(planScale);
      final text = '${room.name}\n${area.toStringAsFixed(1)} m²';
      final tp = TextPainter(
        text: TextSpan(
          text: text,
          style: const TextStyle(
            color: Colors.black87,
            fontSize: 12,
            fontWeight: FontWeight.w600,
            height: 1.2,
          ),
        ),
        textAlign: TextAlign.center,
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(canvas, center - Offset(tp.width / 2, tp.height / 2));
    }

    // Wände + Öffnungen
    final wallPaint = Paint()
      ..color = const Color(0xFF37474F)
      ..strokeWidth = 6 * scale
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;

    final wallFill = Paint()
      ..color = const Color(0xFF546E7A)
      ..style = PaintingStyle.fill;

    for (final wall in walls) {
      final p1 = wall.start * scale + offset;
      final p2 = wall.end * scale + offset;

      // Wandlinie (später in Segmente splitten für Öffnungen)
      if (wall.openings.isEmpty) {
        canvas.drawLine(p1, p2, wallPaint);
      } else {
        _drawWallWithOpenings(canvas, wall, scale, offset, wallPaint);
      }

      // Endpunkte
      canvas.drawCircle(p1, 5 * scale, wallFill);
      canvas.drawCircle(p2, 5 * scale, wallFill);

      // Öffnungs-Symbole zeichnen
      for (final opening in wall.openings) {
        _drawOpeningSymbol(canvas, wall, opening, scale, offset);
      }
    }

    // Preview-Wand
    if (drawStart != null && drawCurrent != null) {
      final p1 = drawStart! * scale + offset;
      final p2 = drawCurrent! * scale + offset;

      final previewPaint = Paint()
        ..color = Colors.blueAccent
        ..strokeWidth = 5 * scale
        ..strokeCap = StrokeCap.round
        ..style = PaintingStyle.stroke;

      canvas.drawLine(p1, p2, previewPaint);
      canvas.drawCircle(p1, 6 * scale, Paint()..color = Colors.blue);
      canvas.drawCircle(p2, 6 * scale, Paint()..color = Colors.blue);
    }
  }

  void _drawWallWithOpenings(
    Canvas canvas,
    Wall wall,
    double scale,
    Offset offset,
    Paint paint,
  ) {
    // Öffnungen sortieren und Wand in Segmente teilen
    final sorted = List<Opening>.from(wall.openings)
      ..sort((a, b) => a.position.compareTo(b.position));

    final wallLen = wall.length;
    double cursor = 0.0;

    for (final op in sorted) {
      final halfRel = (op.width * planScale / 2) / wallLen;
      final startT = (op.position - halfRel).clamp(0.0, 1.0);
      final endT = (op.position + halfRel).clamp(0.0, 1.0);

      if (startT > cursor) {
        final a = wall.pointAt(cursor) * scale + offset;
        final b = wall.pointAt(startT) * scale + offset;
        canvas.drawLine(a, b, paint);
      }
      cursor = endT;
    }

    // Rest der Wand
    if (cursor < 1.0) {
      final a = wall.pointAt(cursor) * scale + offset;
      final b = wall.pointAt(1.0) * scale + offset;
      canvas.drawLine(a, b, paint);
    }
  }

  void _drawOpeningSymbol(
    Canvas canvas,
    Wall wall,
    Opening opening,
    double scale,
    Offset offset,
  ) {
    final center = wall.pointAt(opening.position) * scale + offset;
    final dir = wall.direction;
    final normal = Offset(-dir.dy, dir.dx); // Senkrechte

    final isDoor = opening.type == OpeningType.door;
    final color = isDoor ? Colors.brown.shade600 : Colors.lightBlue.shade600;

    // Kleines Rechteck quer zur Wand
    final halfW = 8.0 * scale;
    final halfH = 4.0 * scale;

    final path = Path();
    final c1 = center + dir * halfW + normal * halfH;
    final c2 = center - dir * halfW + normal * halfH;
    final c3 = center - dir * halfW - normal * halfH;
    final c4 = center + dir * halfW - normal * halfH;

    path.moveTo(c1.dx, c1.dy);
    path.lineTo(c2.dx, c2.dy);
    path.lineTo(c3.dx, c3.dy);
    path.lineTo(c4.dx, c4.dy);
    path.close();

    canvas.drawPath(path, Paint()..color = color.withValues(alpha: 0.85));
    canvas.drawPath(
      path,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5,
    );

    // Icon-Hinweis
    final icon = isDoor ? 'T' : 'F';
    final tp = TextPainter(
      text: TextSpan(
        text: icon,
        style: TextStyle(
          color: Colors.white,
          fontSize: 10 * scale.clamp(0.8, 1.4),
          fontWeight: FontWeight.bold,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    tp.paint(canvas, center - Offset(tp.width / 2, tp.height / 2));
  }

  @override
  bool shouldRepaint(covariant _FloorPlanPainter oldDelegate) {
    return true; // einfach halten – bei Änderungen immer neu zeichnen
  }
}
