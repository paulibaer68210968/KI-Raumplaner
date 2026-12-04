import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../models/floor_plan.dart';
import '../../models/furniture.dart';
import '../../models/opening.dart';
import '../../models/room.dart';
import '../../models/wall.dart';
import '../../services/project_storage.dart';
import '../../services/room_detector.dart';
import '../room3d/room_3d_viewer.dart';
import 'furniture_catalog_sheet.dart';

enum EditorTool { drawWall, door, window, furniture, select, pan }

class FloorPlanEditor extends StatefulWidget {
  final FloorPlan? initialPlan;
  final String? projectId;

  const FloorPlanEditor({
    super.key,
    this.initialPlan,
    this.projectId,
  });

  @override
  State<FloorPlanEditor> createState() => _FloorPlanEditorState();
}

class _FloorPlanEditorState extends State<FloorPlanEditor> {
  late FloorPlan plan;
  String? _projectId;

  EditorTool currentTool = EditorTool.drawWall;
  List<Room> detectedRooms = [];

  Offset? _drawStart;
  Offset? _drawCurrent;

  PlacedFurniture? _selectedFurniture;
  Opening? _selectedOpening;
  Wall? _selectedOpeningWall;

  FurnitureItem? _pendingFurniture;

  Offset _offset = Offset.zero;
  double _scale = 1.0;
  Offset _lastFocalPoint = Offset.zero;
  double _lastScale = 1.0;

  Offset? _dragStartWorld;
  Offset? _furnitureStartPos;

  /// Raster: 10 px = 20 cm bei plan.scale = 50 (1 m = 50 px) → 1 Rasterzelle = 40 cm
  static const double gridSize = 20.0;

  @override
  void initState() {
    super.initState();
    plan = widget.initialPlan ?? FloorPlan(name: 'Mein Grundriss');
    _projectId = widget.projectId;
    _updateRooms();
  }

  Offset _snap(Offset point) {
    final dx = (point.dx / gridSize).round() * gridSize;
    final dy = (point.dy / gridSize).round() * gridSize;
    return Offset(dx, dy);
  }

  Offset _screenToWorld(Offset screen) => (screen - _offset) / _scale;

  void _updateRooms() {
    detectedRooms = RoomDetector.detect(plan.walls);
  }

  /// Wandlänge in cm (plan.scale = Pixel pro Meter).
  int _wallLengthCm(Wall wall) {
    final meters = wall.length / plan.scale;
    return (meters * 100).round();
  }

  Future<void> _saveProject({bool showSnack = true}) async {
    final nameController = TextEditingController(text: plan.name);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Projekt speichern'),
        content: TextField(
          controller: nameController,
          decoration: const InputDecoration(
            labelText: 'Name',
            border: OutlineInputBorder(),
          ),
          autofocus: true,
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Abbrechen')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Speichern')),
        ],
      ),
    );
    if (confirmed != true) return;

    plan.name = nameController.text.trim().isEmpty ? 'Mein Grundriss' : nameController.text.trim();
    await ProjectStorage.save(plan, id: _projectId);
    // ID nach erstem Speichern merken
    if (_projectId == null) {
      final list = ProjectStorage.listProjects();
      if (list.isNotEmpty) _projectId = list.first.id;
    }
    if (mounted && showSnack) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('„${plan.name}“ gespeichert')),
      );
      setState(() {});
    }
  }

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
          plan.walls.add(Wall(
            start: _drawStart!,
            end: _drawCurrent!,
            thickness: 0.2, // 20 cm Standardwand
          ));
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

  void _tryPlaceOrSelectOpening(Offset world) {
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
    opening.position =
        opening.position.clamp(halfRel + 0.02, 1.0 - halfRel - 0.02);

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
        return StatefulBuilder(
          builder: (ctx, setModal) {
            return Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    op.type == OpeningType.door
                        ? 'Tür bearbeiten'
                        : 'Fenster bearbeiten',
                    style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 16),
                  Text('Breite: ${(op.width * 100).round()} cm'),
                  Slider(
                    value: op.width,
                    min: 0.5,
                    max: 2.5,
                    divisions: 40,
                    label: '${(op.width * 100).round()} cm',
                    onChanged: (v) {
                      setModal(() => op.width = v);
                      setState(() {});
                    },
                  ),
                  if (op.type == OpeningType.window) ...[
                    Text('Fensterbank: ${(op.sillHeight * 100).round()} cm'),
                    Slider(
                      value: op.sillHeight,
                      min: 0.0,
                      max: 1.5,
                      divisions: 30,
                      label: '${(op.sillHeight * 100).round()} cm',
                      onChanged: (v) {
                        setModal(() => op.sillHeight = v);
                        setState(() {});
                      },
                    ),
                  ],
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          icon: const Icon(Icons.delete, color: Colors.red),
                          label: const Text('Löschen',
                              style: TextStyle(color: Colors.red)),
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
        );
      },
    ).whenComplete(() => setState(() {}));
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
            SnackBar(
              content: Text(
                  '${item.name} – tippe in den Raum (${(item.width * 100).round()}×${(item.depth * 100).round()} cm)'),
            ),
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
      modelAsset: item.modelAsset,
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
    setState(() => _selectedFurniture!.rotation += math.pi / 2);
  }

  void _deleteSelectedFurniture() {
    if (_selectedFurniture == null) return;
    setState(() {
      plan.furniture.remove(_selectedFurniture);
      _selectedFurniture = null;
    });
  }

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
        return 'Wand ziehen · Maße in cm · Dicke 20 cm · Zwei Finger = Zoom';
      case EditorTool.door:
        return 'Tippe auf Wand = Tür. Bestehende Tür antippen = bearbeiten (cm).';
      case EditorTool.window:
        return 'Tippe auf Wand = Fenster. Bestehendes antippen = bearbeiten (cm).';
      case EditorTool.furniture:
        return _pendingFurniture != null
            ? 'Tippe in den Raum: ${_pendingFurniture!.name}'
            : 'Möbel aus dem Katalog wählen.';
      case EditorTool.select:
        return 'Möbel oder Öffnung antippen.';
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
              padding: const EdgeInsets.only(right: 4),
              child: Center(
                child: Text(
                  '${detectedRooms.length} Raum${detectedRooms.length == 1 ? '' : 'e'}',
                  style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
                ),
              ),
            ),
          IconButton(
            icon: const Icon(Icons.save_outlined),
            onPressed: () => _saveProject(),
            tooltip: 'Speichern',
          ),
          IconButton(icon: const Icon(Icons.undo), onPressed: _undo, tooltip: 'Rückgängig'),
          IconButton(
            icon: const Icon(Icons.delete_outline),
            onPressed: _clearAll,
            tooltip: 'Alles löschen',
          ),
          IconButton(
            icon: const Icon(Icons.view_in_ar),
            onPressed: _open3D,
            tooltip: 'In 3D ansehen',
          ),
        ],
      ),
      body: Column(
        children: [
          Container(
            color: Theme.of(context).colorScheme.surfaceContainerHighest,
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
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
                  _ToolButton(
                    icon: Icons.door_front_door,
                    label: 'Tür',
                    selected: currentTool == EditorTool.door,
                    onTap: () => setState(() => currentTool = EditorTool.door),
                  ),
                  _ToolButton(
                    icon: Icons.window,
                    label: 'Fenster',
                    selected: currentTool == EditorTool.window,
                    onTap: () => setState(() => currentTool = EditorTool.window),
                  ),
                  _ToolButton(
                    icon: Icons.chair,
                    label: 'Möbel',
                    selected: currentTool == EditorTool.furniture,
                    onTap: () {
                      setState(() => currentTool = EditorTool.furniture);
                      _openCatalog();
                    },
                  ),
                  _ToolButton(
                    icon: Icons.near_me,
                    label: 'Auswahl',
                    selected: currentTool == EditorTool.select,
                    onTap: () => setState(() => currentTool = EditorTool.select),
                  ),
                  _ToolButton(
                    icon: Icons.pan_tool_alt,
                    label: 'Pan',
                    selected: currentTool == EditorTool.pan,
                    onTap: () => setState(() => currentTool = EditorTool.pan),
                  ),
                ],
              ),
            ),
          ),
          if (_selectedFurniture != null)
            Container(
              color: Colors.blue.shade50,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      '${_selectedFurniture!.name} · '
                      '${(_selectedFurniture!.width * 100).round()}×'
                      '${(_selectedFurniture!.depth * 100).round()} cm',
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                  ),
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
          Expanded(
            child: LayoutBuilder(
              builder: (context, constraints) {
                return GestureDetector(
                  onScaleStart: _onScaleStart,
                  onScaleUpdate: _onScaleUpdate,
                  onScaleEnd: _onScaleEnd,
                  child: Container(
                    color: const Color(0xFFF0F2F5),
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
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(10),
            color: Theme.of(context)
                .colorScheme
                .primaryContainer
                .withValues(alpha: 0.3),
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
                    spacing: 6,
                    runSpacing: 4,
                    alignment: WrapAlignment.center,
                    children: detectedRooms.map((r) {
                      final area = r.areaInSquareMeters(plan.scale);
                      return Chip(
                        label: Text(
                            '${r.name}: ${area.toStringAsFixed(1)} m²'),
                        visualDensity: VisualDensity.compact,
                        materialTapTargetSize:
                            MaterialTapTargetSize.shrinkWrap,
                      );
                    }).toList(),
                  ),
                ],
                // Live-Maß während des Zeichnens
                if (_drawStart != null && _drawCurrent != null) ...[
                  const SizedBox(height: 4),
                  Text(
                    'Wand: ${((_drawCurrent! - _drawStart!).distance / plan.scale * 100).round()} cm',
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 14,
                    ),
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
          : FloatingActionButton(
              onPressed: () => _saveProject(),
              tooltip: 'Speichern',
              child: const Icon(Icons.save),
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
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 2),
      child: Material(
        color: selected
            ? Theme.of(context).colorScheme.primary
            : Colors.transparent,
        borderRadius: BorderRadius.circular(8),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(8),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(icon,
                    size: 20,
                    color: selected ? Colors.white : Colors.black87),
                const SizedBox(height: 2),
                Text(
                  label,
                  style: TextStyle(
                    fontSize: 11,
                    color: selected ? Colors.white : Colors.black87,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Painter: echte dicke Wände + cm-Beschriftung
// ---------------------------------------------------------------------------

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

  Offset _toScreen(Offset world) => world * scale + offset;

  @override
  void paint(Canvas canvas, Size size) {
    // Raster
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

    // Räume (Fläche)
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
          text: '${room.name}\n${area.toStringAsFixed(1)} m²',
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

    // Wände als dicke Polygone
    for (final wall in walls) {
      _drawThickWall(canvas, wall);
    }

    // Öffnungs-Symbole
    for (final wall in walls) {
      for (final op in wall.openings) {
        _drawOpeningSymbol(canvas, wall, op);
      }
    }

    // Wandlängen in cm
    for (final wall in walls) {
      _drawWallLengthLabel(canvas, wall);
    }

    // Möbel
    for (final f in furniture) {
      _drawFurniture(canvas, f, f == selectedFurniture);
    }

    // Aktuell gezeichnete Wand (Vorschau)
    if (drawStart != null && drawCurrent != null) {
      final preview = Wall(start: drawStart!, end: drawCurrent!, thickness: 0.2);
      _drawThickWall(canvas, preview, previewColor: const Color(0xFF2E7D32));
      _drawWallLengthLabel(canvas, preview, highlight: true);
    }
  }

  /// Echte Wand: gefülltes Rechteck entlang der Mittellinie mit thickness.
  void _drawThickWall(Canvas canvas, Wall wall, {Color? previewColor}) {
    final thicknessPx = wall.thickness * planScale; // z.B. 0.2 m * 50 = 10 px
    final half = thicknessPx / 2;
    final dir = wall.direction;
    if (dir == Offset.zero) return;
    final normal = Offset(-dir.dy, dir.dx);

    // Öffnungen → Segmente zeichnen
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
        if (t0 > cursor + 0.001) {
          segments.add((t0: cursor, t1: t0));
        }
        cursor = t1;
      }
      if (cursor < 0.999) {
        segments.add((t0: cursor, t1: 1.0));
      }
    }

    final fill = Paint()
      ..color = previewColor ?? const Color(0xFF455A64)
      ..style = PaintingStyle.fill;
    final stroke = Paint()
      ..color = previewColor != null
          ? previewColor.withValues(alpha: 0.9)
          : const Color(0xFF263238)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2;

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

    // Label leicht neben die Wand legen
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
    // Text lesbar halten (nicht auf dem Kopf)
    var rot = angle;
    if (rot > math.pi / 2 || rot < -math.pi / 2) {
      rot += math.pi;
    }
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

    // Breite in cm am Symbol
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
  bool shouldRepaint(covariant _FloorPlanPainter oldDelegate) => true;
}
