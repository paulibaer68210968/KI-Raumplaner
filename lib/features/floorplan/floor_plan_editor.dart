import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../models/floor_plan.dart';
import '../../models/furniture.dart';
import '../../models/material_def.dart';
import '../../models/opening.dart';
import '../../models/room.dart';
import '../../models/wall.dart';
import '../../services/project_storage.dart';
import '../../services/room_detector.dart';
import '../room3d/room_3d_viewer.dart';
import 'floor_plan_painter.dart';
import 'furniture_catalog_sheet.dart';
import 'material_library_sheet.dart';

enum EditorTool { drawWall, door, window, furniture, select, pan }

class FloorPlanEditor extends StatefulWidget {
  final FloorPlan? initialPlan;
  final String? projectId;
  const FloorPlanEditor({super.key, this.initialPlan, this.projectId});
  @override
  State<FloorPlanEditor> createState() => _FloorPlanEditorState();
}

class _FloorPlanEditorState extends State<FloorPlanEditor> {
  late FloorPlan plan;
  String? _projectId;
  EditorTool currentTool = EditorTool.drawWall;
  List<Room> detectedRooms = [];
  Offset? _drawStart, _drawCurrent;
  PlacedFurniture? _selectedFurniture;
  Opening? _selectedOpening;
  Wall? _selectedOpeningWall;
  Wall? _selectedWall;
  FurnitureItem? _pendingFurniture;
  Offset _offset = Offset.zero;
  double _scale = 1.0;
  Offset _lastFocalPoint = Offset.zero;
  double _lastScale = 1.0;
  Offset? _dragStartWorld, _furnitureStartPos;
  double _defaultThickness = 0.20;
  String _defaultWallMaterialId = 'wall_white';
  static const double gridSize = 20.0;

  @override
  void initState() {
    super.initState();
    plan = widget.initialPlan ?? FloorPlan(name: 'Mein Grundriss');
    _projectId = widget.projectId;
    _updateRooms();
  }

  Offset _snap(Offset p) => Offset(
        (p.dx / gridSize).round() * gridSize,
        (p.dy / gridSize).round() * gridSize,
      );
  Offset _screenToWorld(Offset s) => (s - _offset) / _scale;
  void _updateRooms() => detectedRooms = RoomDetector.detect(plan.walls);

  Future<void> _saveProject() async {
    final c = TextEditingController(text: plan.name);
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Projekt speichern'),
        content: TextField(
          controller: c,
          decoration: const InputDecoration(labelText: 'Name', border: OutlineInputBorder()),
          autofocus: true,
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Abbrechen')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Speichern')),
        ],
      ),
    );
    if (ok != true) return;
    plan.name = c.text.trim().isEmpty ? 'Mein Grundriss' : c.text.trim();
    _projectId = await ProjectStorage.save(plan, id: _projectId);
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Gespeichert: ${plan.name}')));
      setState(() {});
    }
  }

  void _onScaleStart(ScaleStartDetails d) {
    _lastFocalPoint = d.focalPoint;
    _lastScale = _scale;
    if (d.pointerCount != 1) return;
    final world = _screenToWorld(d.localFocalPoint);
    switch (currentTool) {
      case EditorTool.drawWall:
        final s = _snap(world);
        setState(() {
          _drawStart = s;
          _drawCurrent = s;
        });
      case EditorTool.door:
      case EditorTool.window:
        _tryPlaceOrSelectOpening(world);
      case EditorTool.furniture:
        if (_pendingFurniture != null) {
          _placeFurniture(world);
        } else {
          _trySelectFurniture(world);
        }
      case EditorTool.select:
        _trySelectFurniture(world);
        if (_selectedFurniture == null) _trySelectOpening(world);
        if (_selectedFurniture == null && _selectedOpening == null) {
          _trySelectWall(world);
        }
      case EditorTool.pan:
        break;
    }
  }

  void _onScaleUpdate(ScaleUpdateDetails d) {
    if (d.pointerCount >= 2 || currentTool == EditorTool.pan) {
      setState(() {
        _scale = (_lastScale * d.scale).clamp(0.3, 5.0);
        _offset += d.focalPoint - _lastFocalPoint;
        _lastFocalPoint = d.focalPoint;
      });
      return;
    }
    final world = _screenToWorld(d.localFocalPoint);
    if (currentTool == EditorTool.drawWall && _drawStart != null) {
      setState(() => _drawCurrent = _snap(world));
    } else if (_selectedFurniture != null && _dragStartWorld != null) {
      setState(() => _selectedFurniture!.position = _furnitureStartPos! + (world - _dragStartWorld!));
    }
  }

  void _onScaleEnd(ScaleEndDetails d) {
    if (currentTool == EditorTool.drawWall &&
        _drawStart != null &&
        _drawCurrent != null &&
        (_drawCurrent! - _drawStart!).distance > 10) {
      setState(() {
        plan.walls.add(Wall(
          start: _drawStart!,
          end: _drawCurrent!,
          thickness: _defaultThickness,
          materialId: _defaultWallMaterialId,
          color: MaterialLibrary.byId(_defaultWallMaterialId)?.color,
        ));
        _updateRooms();
      });
    }
    setState(() {
      _drawStart = null;
      _drawCurrent = null;
      _dragStartWorld = null;
      _furnitureStartPos = null;
    });
  }

  void _trySelectWall(Offset world) {
    Wall? best;
    var bestDist = 28.0;
    for (final wall in plan.walls) {
      final r = _distanceToSegment(world, wall.start, wall.end);
      if (r.distance < bestDist) {
        bestDist = r.distance;
        best = wall;
      }
    }
    setState(() {
      _selectedWall = best;
      if (best != null) {
        _selectedFurniture = null;
        _selectedOpening = null;
      }
    });
    if (best != null) _showWallEditSheet();
  }

  void _showWallEditSheet() {
    final wall = _selectedWall;
    if (wall == null) return;
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModal) => Padding(
          padding: EdgeInsets.only(left: 20, right: 20, top: 20, bottom: MediaQuery.of(ctx).viewInsets.bottom + 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text('Wand bearbeiten', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
              Text('Laenge: ${((wall.length / plan.scale) * 100).round()} cm'),
              Text('Wandstaerke: ${wall.thicknessCm} cm'),
              Slider(
                value: wall.thickness.clamp(0.08, 0.50),
                min: 0.08,
                max: 0.50,
                divisions: 42,
                label: '${wall.thicknessCm} cm',
                onChanged: (v) {
                  setModal(() => wall.thickness = v);
                  setState(() {});
                },
              ),
              Text('Hoehe: ${(wall.height * 100).round()} cm'),
              Slider(
                value: wall.height.clamp(2.0, 4.0),
                min: 2.0,
                max: 4.0,
                divisions: 40,
                label: '${(wall.height * 100).round()} cm',
                onChanged: (v) {
                  setModal(() => wall.height = v);
                  setState(() {});
                },
              ),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: CircleAvatar(backgroundColor: wall.color, radius: 18),
                title: Text(wall.material.name),
                subtitle: const Text('Material tippen zum Aendern'),
                trailing: const Icon(Icons.palette_outlined),
                onTap: () {
                  showModalBottomSheet(
                    context: context,
                    builder: (_) => MaterialLibrarySheet(
                      category: MaterialCategory.wall,
                      selectedId: wall.materialId,
                      onSelected: (m) {
                        setModal(() {
                          wall.materialId = m.id;
                          wall.color = m.color;
                        });
                        setState(() {});
                      },
                    ),
                  );
                },
              ),
              Row(children: [
                Expanded(
                  child: OutlinedButton.icon(
                    icon: const Icon(Icons.delete, color: Colors.red),
                    label: const Text('Loeschen', style: TextStyle(color: Colors.red)),
                    onPressed: () {
                      setState(() {
                        plan.walls.remove(wall);
                        _selectedWall = null;
                        _updateRooms();
                      });
                      Navigator.pop(ctx);
                    },
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(child: FilledButton(onPressed: () => Navigator.pop(ctx), child: const Text('Fertig'))),
              ]),
            ],
          ),
        ),
      ),
    ).whenComplete(() => setState(() {}));
  }

  void _openMaterialSettings() {
    showModalBottomSheet(
      context: context,
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text('Materialien & Standards', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
              ListTile(
                leading: CircleAvatar(backgroundColor: MaterialLibrary.byId(_defaultWallMaterialId)?.color ?? Colors.grey),
                title: const Text('Standard-Wandmaterial'),
                subtitle: Text(MaterialLibrary.byId(_defaultWallMaterialId)?.name ?? ''),
                onTap: () {
                  showModalBottomSheet(
                    context: context,
                    builder: (_) => MaterialLibrarySheet(
                      category: MaterialCategory.wall,
                      selectedId: _defaultWallMaterialId,
                      onSelected: (m) {
                        setState(() => _defaultWallMaterialId = m.id);
                        Navigator.pop(ctx);
                      },
                    ),
                  );
                },
              ),
              ListTile(
                leading: CircleAvatar(backgroundColor: MaterialLibrary.byId(plan.floorMaterialId)?.color ?? Colors.brown),
                title: const Text('Bodenmaterial'),
                subtitle: Text(MaterialLibrary.byId(plan.floorMaterialId)?.name ?? ''),
                onTap: () {
                  showModalBottomSheet(
                    context: context,
                    builder: (_) => MaterialLibrarySheet(
                      category: MaterialCategory.floor,
                      selectedId: plan.floorMaterialId,
                      onSelected: (m) {
                        setState(() => plan.floorMaterialId = m.id);
                        Navigator.pop(ctx);
                      },
                    ),
                  );
                },
              ),
              ListTile(
                leading: CircleAvatar(backgroundColor: MaterialLibrary.byId(plan.ceilingMaterialId)?.color ?? Colors.white),
                title: const Text('Deckenmaterial'),
                subtitle: Text(MaterialLibrary.byId(plan.ceilingMaterialId)?.name ?? ''),
                onTap: () {
                  showModalBottomSheet(
                    context: context,
                    builder: (_) => MaterialLibrarySheet(
                      category: MaterialCategory.ceiling,
                      selectedId: plan.ceilingMaterialId,
                      onSelected: (m) {
                        setState(() => plan.ceilingMaterialId = m.id);
                        Navigator.pop(ctx);
                      },
                    ),
                  );
                },
              ),
              Text('Standard-Wandstaerke: ${(_defaultThickness * 100).round()} cm'),
              Slider(
                value: _defaultThickness,
                min: 0.08,
                max: 0.50,
                divisions: 42,
                label: '${(_defaultThickness * 100).round()} cm',
                onChanged: (v) => setState(() => _defaultThickness = v),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _tryPlaceOrSelectOpening(Offset world) {
    for (final wall in plan.walls) {
      for (final op in wall.openings) {
        if ((wall.pointAt(op.position) - world).distance < 25) {
          setState(() {
            _selectedOpening = op;
            _selectedOpeningWall = wall;
            _selectedFurniture = null;
            _selectedWall = null;
          });
          _showOpeningEditSheet();
          return;
        }
      }
    }
    _tryPlaceOpening(world);
  }

  void _trySelectOpening(Offset world) => _tryPlaceOrSelectOpening(world);

  void _tryPlaceOpening(Offset worldPoint) {
    if (plan.walls.isEmpty) return;
    Wall? closest;
    var closestDist = 40.0;
    var bestT = 0.5;
    for (final wall in plan.walls) {
      final r = _distanceToSegment(worldPoint, wall.start, wall.end);
      if (r.distance < closestDist) {
        closestDist = r.distance;
        closest = wall;
        bestT = r.t;
      }
    }
    if (closest == null) return;
    final isDoor = currentTool == EditorTool.door;
    final opening = Opening(
      type: isDoor ? OpeningType.door : OpeningType.window,
      position: bestT.clamp(0.15, 0.85),
      width: isDoor ? 0.9 : 1.2,
      height: isDoor ? 2.1 : 1.4,
      sillHeight: isDoor ? 0.0 : 0.9,
    );
    final halfRel = (opening.width * plan.scale / 2) / closest.length;
    opening.position = opening.position.clamp(halfRel + 0.02, 1.0 - halfRel - 0.02);
    setState(() => closest!.openings.add(opening));
  }

  void _showOpeningEditSheet() {
    final op = _selectedOpening;
    if (op == null || _selectedOpeningWall == null) return;
    showModalBottomSheet(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModal) => Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(op.type == OpeningType.door ? 'Tuer bearbeiten' : 'Fenster bearbeiten',
                  style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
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
              Row(children: [
                Expanded(
                  child: OutlinedButton.icon(
                    icon: const Icon(Icons.delete, color: Colors.red),
                    label: const Text('Loeschen', style: TextStyle(color: Colors.red)),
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
                Expanded(child: FilledButton(onPressed: () => Navigator.pop(ctx), child: const Text('Fertig'))),
              ]),
            ],
          ),
        ),
      ),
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
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(16))),
      builder: (_) => FurnitureCatalogSheet(
        onSelected: (item) {
          setState(() {
            _pendingFurniture = item;
            currentTool = EditorTool.furniture;
            _selectedFurniture = null;
          });
          ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content: Text('${item.name} – ${(item.width * 100).round()}x${(item.depth * 100).round()} cm'),
          ));
        },
      ),
    );
  }

  void _placeFurniture(Offset world) {
    if (_pendingFurniture == null) return;
    final item = _pendingFurniture!;
    setState(() {
      plan.furniture.add(PlacedFurniture(
        id: 'f_${DateTime.now().millisecondsSinceEpoch}',
        type: item.type,
        name: item.name,
        position: world,
        width: item.width,
        depth: item.depth,
        height: item.height,
        color: item.color,
        modelAsset: item.modelAsset,
      ));
      _selectedFurniture = plan.furniture.last;
      _pendingFurniture = null;
    });
  }

  void _trySelectFurniture(Offset world) {
    PlacedFurniture? found;
    var best = 40.0;
    for (final f in plan.furniture) {
      final local = world - f.position;
      if (local.dx.abs() < f.width * plan.scale / 2 + 10 &&
          local.dy.abs() < f.depth * plan.scale / 2 + 10 &&
          local.distance < best) {
        best = local.distance;
        found = f;
      }
    }
    setState(() {
      _selectedFurniture = found;
      _selectedOpening = null;
      _selectedWall = null;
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
      _selectedWall = null;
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
    Navigator.of(context).push(MaterialPageRoute(builder: (_) => Room3DViewer(plan: plan)));
  }

  String get _hintText {
    switch (currentTool) {
      case EditorTool.drawWall:
        return 'Wand ziehen · ${(_defaultThickness * 100).round()} cm stark · Masse in cm';
      case EditorTool.door:
        return 'Tippe auf Wand = Tuer · Bestehende antippen = bearbeiten';
      case EditorTool.window:
        return 'Tippe auf Wand = Fenster · Bestehende antippen = bearbeiten';
      case EditorTool.furniture:
        return _pendingFurniture != null
            ? 'Tippe in den Raum: ${_pendingFurniture!.name}'
            : 'Moebel aus dem Katalog waehlen';
      case EditorTool.select:
        return 'Wand / Moebel / Oeffnung antippen · Material & Staerke';
      case EditorTool.pan:
        return 'Zwei Finger = Zoom / Verschieben';
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(plan.name),
        actions: [
          if (detectedRooms.isNotEmpty)
            Center(
              child: Padding(
                padding: const EdgeInsets.only(right: 4),
                child: Text('${detectedRooms.length} Raum${detectedRooms.length == 1 ? '' : 'e'}',
                    style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
              ),
            ),
          IconButton(icon: const Icon(Icons.palette_outlined), onPressed: _openMaterialSettings, tooltip: 'Materialien'),
          IconButton(icon: const Icon(Icons.save_outlined), onPressed: _saveProject, tooltip: 'Speichern'),
          IconButton(icon: const Icon(Icons.undo), onPressed: _undo, tooltip: 'Rueckgaengig'),
          IconButton(icon: const Icon(Icons.delete_outline), onPressed: _clearAll, tooltip: 'Alles loeschen'),
          IconButton(icon: const Icon(Icons.view_in_ar), onPressed: _open3D, tooltip: 'In 3D ansehen'),
        ],
      ),
      body: Column(children: [
        Container(
          color: Theme.of(context).colorScheme.surfaceContainerHighest,
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(children: [
              _tool(Icons.edit, 'Wand', EditorTool.drawWall),
              _tool(Icons.door_front_door, 'Tuer', EditorTool.door),
              _tool(Icons.window, 'Fenster', EditorTool.window),
              _tool(Icons.chair, 'Moebel', EditorTool.furniture, onTap: () {
                setState(() => currentTool = EditorTool.furniture);
                _openCatalog();
              }),
              _tool(Icons.near_me, 'Auswahl', EditorTool.select),
              _tool(Icons.pan_tool_alt, 'Pan', EditorTool.pan),
            ]),
          ),
        ),
        if (_selectedFurniture != null)
          Container(
            color: Colors.blue.shade50,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
            child: Row(children: [
              Expanded(
                child: Text(
                  '${_selectedFurniture!.name} · ${(_selectedFurniture!.width * 100).round()}x${(_selectedFurniture!.depth * 100).round()} cm',
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
              ),
              IconButton(icon: const Icon(Icons.rotate_right), onPressed: _rotateSelectedFurniture),
              IconButton(icon: const Icon(Icons.delete, color: Colors.red), onPressed: _deleteSelectedFurniture),
            ]),
          ),
        Expanded(
          child: LayoutBuilder(builder: (context, constraints) {
            return GestureDetector(
              onScaleStart: _onScaleStart,
              onScaleUpdate: _onScaleUpdate,
              onScaleEnd: _onScaleEnd,
              child: Container(
                color: const Color(0xFFF0F2F5),
                child: CustomPaint(
                  painter: FloorPlanPainter(
                    walls: plan.walls,
                    rooms: detectedRooms,
                    furniture: plan.furniture,
                    selectedFurniture: _selectedFurniture,
                    selectedWall: _selectedWall,
                    drawStart: _drawStart,
                    drawCurrent: _drawCurrent,
                    offset: _offset,
                    scale: _scale,
                    gridSize: gridSize,
                    planScale: plan.scale,
                    floorColor: MaterialLibrary.byId(plan.floorMaterialId)?.color,
                    defaultWallThickness: _defaultThickness,
                    defaultWallMaterialId: _defaultWallMaterialId,
                  ),
                  size: Size(constraints.maxWidth, constraints.maxHeight),
                ),
              ),
            );
          }),
        ),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(10),
          color: Theme.of(context).colorScheme.primaryContainer.withValues(alpha: 0.3),
          child: Column(children: [
            Text(_hintText, textAlign: TextAlign.center, style: Theme.of(context).textTheme.bodySmall),
            if (detectedRooms.isNotEmpty) ...[
              const SizedBox(height: 6),
              Wrap(
                spacing: 6,
                alignment: WrapAlignment.center,
                children: detectedRooms.map((r) {
                  final area = r.areaInSquareMeters(plan.scale);
                  return Chip(
                    label: Text('${r.name}: ${area.toStringAsFixed(1)} m2'),
                    visualDensity: VisualDensity.compact,
                    materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  );
                }).toList(),
              ),
            ],
            if (_drawStart != null && _drawCurrent != null)
              Text(
                'Wand: ${((_drawCurrent! - _drawStart!).distance / plan.scale * 100).round()} cm',
                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
              ),
          ]),
        ),
      ]),
      floatingActionButton: currentTool == EditorTool.furniture
          ? FloatingActionButton.extended(onPressed: _openCatalog, icon: const Icon(Icons.chair), label: const Text('Katalog'))
          : FloatingActionButton(onPressed: _saveProject, child: const Icon(Icons.save)),
    );
  }

  Widget _tool(IconData icon, String label, EditorTool tool, {VoidCallback? onTap}) {
    final selected = currentTool == tool;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 2),
      child: Material(
        color: selected ? Theme.of(context).colorScheme.primary : Colors.transparent,
        borderRadius: BorderRadius.circular(8),
        child: InkWell(
          onTap: onTap ?? () => setState(() => currentTool = tool),
          borderRadius: BorderRadius.circular(8),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Icon(icon, size: 20, color: selected ? Colors.white : Colors.black87),
              const SizedBox(height: 2),
              Text(label, style: TextStyle(fontSize: 11, color: selected ? Colors.white : Colors.black87)),
            ]),
          ),
        ),
      ),
    );
  }
}
