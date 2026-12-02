import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../../models/wall.dart';
import '../../models/floor_plan.dart';
import '../../models/opening.dart';
import '../../models/room.dart';
import '../../models/furniture.dart';
import '../../services/room_detector.dart';
import '../room3d/room_3d_viewer.dart';
import 'furniture_catalog_sheet.dart';

enum EditorTool { drawWall, door, window, furniture, select, pan }

class FloorPlanEditor extends StatefulWidget {
  const FloorPlanEditor({super.key});

  @override
  State<FloorPlanEditor> createState() => _FloorPlanEditorState();
}

class _FloorPlanEditorState extends State<FloorPlanEditor> {
  FloorPlan plan = FloorPlan(name: 'Mein Grundriss');
  EditorTool currentTool = EditorTool.drawWall;
  List<Room> detectedRooms = [];

  // Drawing wall
  Offset? _drawStart;
  Offset? _drawCurrent;

  // Selection
  PlacedFurniture? _selectedFurniture;
  Opening? _selectedOpening;
  Wall? _selectedOpeningWall;

  // Pending furniture from catalog
  FurnitureItem? _pendingFurniture;

  // Transform
  Offset _offset = Offset.zero;
  double _scale = 1.0;
  Offset _lastFocalPoint = Offset.zero;
  double _lastScale = 1.0;

  // Drag furniture
  Offset? _dragStartWorld;
  Offset? _furnitureStartPos;

  static const double gridSize = 20.0;

  Offset _snap(Offset point) {
    final dx = (point.dx / gridSize).round() * gridSize;
    final dy = (point.dy / gridSize).round() * gridSize;
    return Offset(dx, dy);
  }

  Offset _screenToWorld(Offset screen) => (screen - _offset) / _scale;

  void _updateRooms() {
    detectedRooms = RoomDetector.detect(plan.walls);
  }

  // ---------- Gestures ----------

  void _onScaleStart(ScaleStartDetails details) {
    _lastFocalPoint = details.focalPoint;
    _lastScale = _scale;

    if (details.pointerCount != 1) return;

    final world = _screenToWorld(details.localFocalPoint);

    switch (currentTool) {
      case EditorTool.drawWall:
        final snapped = _snap(world);
        setState(() {
          _drawStart = snapped;
          _drawCurrent = snapped;
        });
        break;
      case EditorTool.door:
      case EditorTool.window:
        _tryPlaceOrSelectOpening(world);
        break;
      case EditorTool.furniture:
        if (_pendingFurniture != null) {
          _placeFurniture(world);
        } else {
          _trySelectFurniture(world);
        }
        break;
      case EditorTool.select:
        _trySelectFurniture(world);
        if (_selectedFurniture == null) {
          _trySelectOpening(world);
        }
        break;
      case EditorTool.pan:
        break;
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
      return;
    }

    final world = _screenToWorld(details.localFocalPoint);

    if (currentTool == EditorTool.drawWall && _drawStart != null) {
      setState(() => _drawCurrent = _snap(world));
    } else if (_selectedFurniture != null && _dragStartWorld != null) {
      final delta = world - _dragStartWorld!;
      setState(() {
        _selectedFurniture!.position = _furnitureStartPos! + delta;
      });
    }
  }

  void _onScaleEnd(ScaleEndDetails details) {
    if (currentTool == EditorTool.drawWall &&
        _drawStart != null &&
        _drawCurrent != null) {
      if ((_drawCurrent! - _drawStart!).distance > 10) {
        setState(() {
          plan.walls.add(Wall(start: _drawStart!, end: _drawCurrent!));
          _updateRooms();
        });
      }
    }
    setState(() {
      _drawStart = null;
      _drawCurrent = null;
      _dragStartWorld = null;
      _furnitureStartPos = null;
    });
  }

  // ---------- Openings ----------

  void _tryPlaceOrSelectOpening(Offset world) {
    // First try select existing
    for (final wall in plan.walls) {
      for (final op in wall.openings) {
        final center = wall.pointAt(op.position);
        if ((center - world).distance < 25) {
          setState(() {
            _selectedOpening = op;
            _selectedOpeningWall = wall;
            _selectedFurniture = null;
          });
          _showOpeningEditSheet();
          return;
        }
      }
    }
    // Else place new
    _tryPlaceOpening(world);
  }

  void _trySelectOpening(Offset world) {
    for (final wall in plan.walls) {
      for (final op in wall.openings) {
        final center = wall.pointAt(op.position);
        if ((center - world).distance < 25) {
          setState(() {
            _selectedOpening = op;
            _selectedOpeningWall = wall;
            _selectedFurniture = null;
          });
          _showOpeningEditSheet();
          return;
        }
      }
    }
  }

  void _tryPlaceOpening(Offset worldPoint) {
    if (plan.walls.isEmpty) return;

    Wall? closestWall;
    double closestDist = 40.0;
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
      position: bestT.clamp(0.15, 0.85),
      width: isDoor ? 0.9 : 1.2,
      height: isDoor ? 2.1 : 1.4,
      sillHeight: isDoor ? 0.0 : 0.9,
    );

    final wallLenPx = closestWall.length;
    final widthPx = opening.width * plan.scale;
    final halfRel = (widthPx / 2) / wallLenPx;
    opening.position = opening.position.clamp(halfRel + 0.02, 1.0 - halfRel - 0.02);

    setState(() {
      closestWall!.openings.add(opening);
    });
  }

  void _showOpeningEditSheet() {
    if (_selectedOpening == null || _selectedOpeningWall == null) return;
    final op = _selectedOpening!;

    showModalBottomSheet(
      context: context,
      builder: (ctx) {
        return Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                op.type == OpeningType.door ? 'Tür bearbeiten' : 'Fenster bearbeiten',
                style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 16),
              Text('Breite: ${op.width.toStringAsFixed(2)} m'),
              Slider(
                value: op.width,
                min: 0.5,
                max: 2.5,
                divisions: 20,
                label: '${op.width.toStringAsFixed(2)} m',
                onChanged: (v) {
                  setState(() => op.width = v);
                },
              ),
              if (op.type == OpeningType.window) ...[
                Text('Fensterbank-Höhe: ${op.sillHeight.toStringAsFixed(2)} m'),
                Slider(
                  value: op.sillHeight,
                  min: 0.0,
                  max: 1.5,
                  divisions: 15,
                  label: '${op.sillHeight.toStringAsFixed(2)} m',
                  onChanged: (v) {
                    setState(() => op.sillHeight = v);
                  },
                ),
              ],
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      icon: const Icon(Icons.delete, color: Colors.red),
                      label: const Text('Löschen', style: TextStyle(color: Colors.red)),
                      onPressed: () {
                        setState(() {
                          _selectedOpeningWall!.openings.remove(op);
                          _selectedOpening = null;
                          _selectedOpeningWall = null;
                        });
                        Navigator.pop(ctx);
                      },
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: FilledButton(
                      onPressed: () => Navigator.pop(ctx),
                      child: const Text('Fertig'),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
            ],
          ),
        );
      },
    ).whenComplete(() {
      setState(() {});
    });
  }

  ({double distance, double t}) _distanceToSegment(Offset p, Offset a, Offset b) {
    final ab = b - a;
    final len2 = ab.dx * ab.dx + ab.dy * ab.dy;
    if (len2 < 1e-8) return (distance: (p - a).distance, t: 0.0);
    var t = ((p.dx - a.dx) * ab.dx + (p.dy - a.dy) * ab.dy) / len2;
    t = t.clamp(0.0, 1.0);
    final proj = Offset(a.dx + ab.dx * t, a.dy + ab.dy * t);
    return (distance: (p - proj).distance, t: t);
  }

  // ---------- Furniture ----------

  void _openCatalog() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (_) => FurnitureCatalogSheet(
        onSelected: (item) {
          setState(() {
            _pendingFurniture = item;
            currentTool = EditorTool.furniture;
            _selectedFurniture = null;
          });
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('${item.name} ausgewählt – tippe in den Raum zum Platzieren')),
          );
        },
      ),
    );
  }

  void _placeFurniture(Offset world) {
    if (_pendingFurniture == null) return;
    final item = _pendingFurniture!;
    final placed = PlacedFurniture(
      id: 'f_${DateTime.now().millisecondsSinceEpoch}',
      type: item.type,
      name: item.name,
      position: world,
      width: item.width,
      depth: item.depth,
      height: item.height,
      color: item.color,
    );
    setState(() {
      plan.furniture.add(placed);
      _selectedFurniture = placed;
      _pendingFurniture = null;
    });
  }

  void _trySelectFurniture(Offset world) {
    PlacedFurniture? found;
    double best = 40;

    for (final f in plan.furniture) {
      final wPx = f.width * plan.scale;
      final dPx = f.depth * plan.scale;
      // Simple bounding box hit (ignore rotation for hit-test simplicity)
      final half = Offset(wPx / 2, dPx / 2);
      final local = world - f.position;
      if (local.dx.abs() < half.dx + 10 && local.dy.abs() < half.dy + 10) {
        final dist = local.distance;
        if (dist < best) {
          best = dist;
          found = f;
        }
      }
    }

    setState(() {
      _selectedFurniture = found;
      _selectedOpening = null;
      if (found != null) {
        _dragStartWorld = world;
        _furnitureStartPos = found.position;
      }
    });
  }

  void _rotateSelectedFurniture() {
    if (_selectedFurniture == null) return;
    setState(() {
      _selectedFurniture!.rotation += math.pi / 2;
    });
  }

  void _deleteSelectedFurniture() {
    if (_selectedFurniture == null) return;
    setState(() {
      plan.furniture.remove(_selectedFurniture);
      _selectedFurniture = null;
    });
  }

  // ---------- Actions ----------

  void _clearAll() {
    setState(() {
      plan.walls.clear();
      plan.furniture.clear();
      detectedRooms = [];
      _selectedFurniture = null;
      _selectedOpening = null;
    });
  }

  void _undo() {
    if (plan.furniture.isNotEmpty) {
      setState(() => plan.furniture.removeLast());
    } else if (plan.walls.isNotEmpty) {
      setState(() {
        plan.walls.removeLast();
        _updateRooms();
      });
    }
  }

  void _open3D() {
    Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => Room3DViewer(plan: plan)),
    );
  }

  String get _hintText {
    switch (currentTool) {
      case EditorTool.drawWall:
        return 'Tippe und ziehe für eine Wand. Zwei Finger = Zoom/Pan.';
      case EditorTool.door:
        return 'Tippe auf Wand = Tür setzen. Tippe auf bestehende Tür = bearbeiten.';
      case EditorTool.window:
        return 'Tippe auf Wand = Fenster setzen. Tippe auf bestehendes = bearbeiten.';
      case EditorTool.furniture:
        return _pendingFurniture != null
            ? 'Tippe in den Raum, um ${_pendingFurniture!.name} zu platzieren.'
            : 'Möbel aus dem Katalog wählen oder vorhandenes antippen.';
      case EditorTool.select:
        return 'Möbel oder Öffnung antippen zum Auswählen / Bearbeiten.';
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
              padding: const EdgeInsets.only(right: 6),
              child: Center(
                child: Text(
                  '${detectedRooms.length} Raum${detectedRooms.length == 1 ? '' : 'e'}',
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
              ),
            ),
          IconButton(icon: const Icon(Icons.undo), onPressed: _undo, tooltip: 'Rückgängig'),
          IconButton(icon: const Icon(Icons.delete_outline), onPressed: _clearAll, tooltip: 'Alles löschen'),
          IconButton(icon: const Icon(Icons.view_in_ar), onPressed: _open3D, tooltip: 'In 3D ansehen'),
        ],
      ),
      body: Column(
        children: [
          // Toolbar
          Container(
            color: Theme.of(context).colorScheme.surfaceContainerHighest,
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  _ToolButton(icon: Icons.edit, label: 'Wand', selected: currentTool == EditorTool.drawWall,
                      onTap: () => setState(() => currentTool = EditorTool.drawWall)),
                  _ToolButton(icon: Icons.door_front_door, label: 'Tür', selected: currentTool == EditorTool.door,
                      onTap: () => setState(() => currentTool = EditorTool.door)),
                  _ToolButton(icon: Icons.window, label: 'Fenster', selected: currentTool == EditorTool.window,
                      onTap: () => setState(() => currentTool = EditorTool.window)),
                  _ToolButton(icon: Icons.chair, label: 'Möbel', selected: currentTool == EditorTool.furniture,
                      onTap: () {
                    setState(() => currentTool = EditorTool.furniture);
                    _openCatalog();
                  }),
                  _ToolButton(icon: Icons.near_me, label: 'Auswahl', selected: currentTool == EditorTool.select,
                      onTap: () => setState(() => currentTool = EditorTool.select)),
                  _ToolButton(icon: Icons.pan_tool_alt, label: 'Pan', selected: currentTool == EditorTool.pan,
                      onTap: () => setState(() => currentTool = EditorTool.pan)),
                ],
              ),
            ),
          ),

          // Selected furniture actions
          if (_selectedFurniture != null)
            Container(
              color: Colors.blue.shade50,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              child: Row(
                children: [
                  Expanded(child: Text(_selectedFurniture!.name, style: const TextStyle(fontWeight: FontWeight.w600))),
                  IconButton(
                    icon: const Icon(Icons.rotate_right),
                    tooltip: 'Drehen',
                    onPressed: _rotateSelectedFurniture,
                  ),
                  IconButton(
                    icon: const Icon(Icons.delete, color: Colors.red),
                    tooltip: 'Löschen',
                    onPressed: _deleteSelectedFurniture,
                  ),
                ],
              ),
            ),

          // Canvas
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
                        furniture: plan.furniture,
                        selectedFurniture: _selectedFurniture,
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

          // Hint + rooms
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(10),
            color: Theme.of(context).colorScheme.primaryContainer.withValues(alpha: 0.3),
            child: Column(
              children: [
                Text(_hintText, textAlign: TextAlign.center, style: Theme.of(context).textTheme.bodySmall),
                if (detectedRooms.isNotEmpty) ...[
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 6,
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
      floatingActionButton: currentTool == EditorTool.furniture
          ? FloatingActionButton.extended(
              onPressed: _openCatalog,
              icon: const Icon(Icons.chair),
              label: const Text('Katalog'),
            )
          : null,
    );
  }
}

class _ToolButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _ToolButton({required this.icon, required this.label, required this.selected, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 2),
      child: Material(
        color: selected ? Theme.of(context).colorScheme.primary : Colors.transparent,
        borderRadius: BorderRadius.circular(8),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(8),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
            child: Row(
              children: [
                Icon(icon, size: 17, color: selected ? Theme.of(context).colorScheme.onPrimary : Theme.of(context).colorScheme.onSurface),
                const SizedBox(width: 3),
                Text(label, style: TextStyle(fontSize: 12, color: selected ? Theme.of(context).colorScheme.onPrimary : Theme.of(context).colorScheme.onSurface, fontWeight: selected ? FontWeight.w600 : FontWeight.normal)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _FloorPlanPainter extends CustomPainter {
  final List<Wall> walls;
  final List<Room> rooms;
  final List<PlacedFurniture> furniture;
  final PlacedFurniture? selectedFurniture;
  final Offset? drawStart;
  final Offset? drawCurrent;
  final Offset offset;
  final double scale;
  final double gridSize;
  final double planScale;

  _FloorPlanPainter({
    required this.walls,
    required this.rooms,
    required this.furniture,
    this.selectedFurniture,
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
    final gridPaint = Paint()..color = Colors.grey.withValues(alpha: 0.25)..strokeWidth = 1;
    final worldTopLeft = (Offset.zero - offset) / scale;
    final worldBottomRight = (Offset(size.width, size.height) - offset) / scale;
    final startX = (worldTopLeft.dx / gridSize).floor() * gridSize;
    final startY = (worldTopLeft.dy / gridSize).floor() * gridSize;

    for (double x = startX; x < worldBottomRight.dx; x += gridSize) {
      canvas.drawLine(Offset(x, worldTopLeft.dy) * scale + offset, Offset(x, worldBottomRight.dy) * scale + offset, gridPaint);
    }
    for (double y = startY; y < worldBottomRight.dy; y += gridSize) {
      canvas.drawLine(Offset(worldTopLeft.dx, y) * scale + offset, Offset(worldBottomRight.dx, y) * scale + offset, gridPaint);
    }

    // Rooms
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

      final center = room.centroid * scale + offset;
      final area = room.areaInSquareMeters(planScale);
      final tp = TextPainter(
        text: TextSpan(text: '${room.name}\n${area.toStringAsFixed(1)} m²', style: const TextStyle(color: Colors.black87, fontSize: 11, fontWeight: FontWeight.w600, height: 1.2)),
        textAlign: TextAlign.center,
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(canvas, center - Offset(tp.width / 2, tp.height / 2));
    }

    // Walls + openings
    final wallPaint = Paint()..color = const Color(0xFF37474F)..strokeWidth = 6 * scale..strokeCap = StrokeCap.round..style = PaintingStyle.stroke;
    final wallFill = Paint()..color = const Color(0xFF546E7A);

    for (final wall in walls) {
      if (wall.openings.isEmpty) {
        canvas.drawLine(wall.start * scale + offset, wall.end * scale + offset, wallPaint);
      } else {
        _drawWallWithOpenings(canvas, wall, scale, offset, wallPaint);
      }
      canvas.drawCircle(wall.start * scale + offset, 4 * scale, wallFill);
      canvas.drawCircle(wall.end * scale + offset, 4 * scale, wallFill);

      for (final opening in wall.openings) {
        _drawOpeningSymbol(canvas, wall, opening, scale, offset);
      }
    }

    // Furniture
    for (final f in furniture) {
      _drawFurniture(canvas, f, scale, offset, f == selectedFurniture);
    }

    // Preview wall
    if (drawStart != null && drawCurrent != null) {
      final p1 = drawStart! * scale + offset;
      final p2 = drawCurrent! * scale + offset;
      canvas.drawLine(p1, p2, Paint()..color = Colors.blueAccent..strokeWidth = 5 * scale..strokeCap = StrokeCap.round);
      canvas.drawCircle(p1, 5 * scale, Paint()..color = Colors.blue);
      canvas.drawCircle(p2, 5 * scale, Paint()..color = Colors.blue);
    }
  }

  void _drawFurniture(Canvas canvas, PlacedFurniture f, double scale, Offset offset, bool selected) {
    final center = f.position * scale + offset;
    final w = f.width * planScale * scale;
    final d = f.depth * planScale * scale;

    canvas.save();
    canvas.translate(center.dx, center.dy);
    canvas.rotate(f.rotation);

    final rect = Rect.fromCenter(center: Offset.zero, width: w, height: d);
    canvas.drawRRect(
      RRect.fromRectAndRadius(rect, const Radius.circular(4)),
      Paint()..color = f.color.withValues(alpha: 0.9),
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(rect, const Radius.circular(4)),
      Paint()
        ..color = selected ? Colors.blue : Colors.black54
        ..style = PaintingStyle.stroke
        ..strokeWidth = selected ? 2.5 : 1.2,
    );

    // Label
    final tp = TextPainter(
      text: TextSpan(text: f.name, style: TextStyle(color: Colors.white, fontSize: 9 * scale.clamp(0.7, 1.2), fontWeight: FontWeight.w600)),
      textDirection: TextDirection.ltr,
      maxLines: 1,
    )..layout(maxWidth: w - 4);
    tp.paint(canvas, Offset(-tp.width / 2, -tp.height / 2));

    canvas.restore();
  }

  void _drawWallWithOpenings(Canvas canvas, Wall wall, double scale, Offset offset, Paint paint) {
    final sorted = List<Opening>.from(wall.openings)..sort((a, b) => a.position.compareTo(b.position));
    final wallLen = wall.length;
    double cursor = 0.0;

    for (final op in sorted) {
      final halfRel = (op.width * planScale / 2) / wallLen;
      final startT = (op.position - halfRel).clamp(0.0, 1.0);
      final endT = (op.position + halfRel).clamp(0.0, 1.0);

      if (startT > cursor) {
        canvas.drawLine(wall.pointAt(cursor) * scale + offset, wall.pointAt(startT) * scale + offset, paint);
      }
      cursor = endT;
    }
    if (cursor < 1.0) {
      canvas.drawLine(wall.pointAt(cursor) * scale + offset, wall.pointAt(1.0) * scale + offset, paint);
    }
  }

  void _drawOpeningSymbol(Canvas canvas, Wall wall, Opening opening, double scale, Offset offset) {
    final center = wall.pointAt(opening.position) * scale + offset;
    final dir = wall.direction;
    final normal = Offset(-dir.dy, dir.dx);
    final isDoor = opening.type == OpeningType.door;
    final color = isDoor ? Colors.brown.shade600 : Colors.lightBlue.shade600;

    final halfW = 7.0 * scale;
    final halfH = 3.5 * scale;
    final path = Path()
      ..moveTo((center + dir * halfW + normal * halfH).dx, (center + dir * halfW + normal * halfH).dy)
      ..lineTo((center - dir * halfW + normal * halfH).dx, (center - dir * halfW + normal * halfH).dy)
      ..lineTo((center - dir * halfW - normal * halfH).dx, (center - dir * halfW - normal * halfH).dy)
      ..lineTo((center + dir * halfW - normal * halfH).dx, (center + dir * halfW - normal * halfH).dy)
      ..close();

    canvas.drawPath(path, Paint()..color = color.withValues(alpha: 0.9));
    canvas.drawPath(path, Paint()..color = color..style = PaintingStyle.stroke..strokeWidth = 1.2);

    final icon = isDoor ? 'T' : 'F';
    final tp = TextPainter(
      text: TextSpan(text: icon, style: TextStyle(color: Colors.white, fontSize: 9 * scale.clamp(0.8, 1.3), fontWeight: FontWeight.bold)),
      textDirection: TextDirection.ltr,
    )..layout();
    tp.paint(canvas, center - Offset(tp.width / 2, tp.height / 2));
  }

  @override
  bool shouldRepaint(covariant _FloorPlanPainter oldDelegate) => true;
}
