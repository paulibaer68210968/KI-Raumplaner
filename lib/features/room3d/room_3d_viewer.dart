import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:vector_math/vector_math_64.dart' as vm;
import 'package:model_viewer_plus/model_viewer_plus.dart';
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
  double _rotationY = 0.55;
  double _rotationX = 0.55;
  double _zoom = 1.0;

  Offset _lastFocal = Offset.zero;
  double _lastScale = 1.0;

  /// Raummitte in Metern (wird beim Öffnen berechnet → Kamera startet zentriert)
  late vm.Vector3 _roomCenter;
  late double _roomSize; // ungefähre Ausdehnung für Zoom-Anpassung

  PlacedFurniture? _previewFurniture;

  @override
  void initState() {
    super.initState();
    _computeRoomCenter();
  }

  void _computeRoomCenter() {
    final walls = widget.plan.walls;
    final furniture = widget.plan.furniture;
    final scale = widget.plan.scale;

    if (walls.isEmpty && furniture.isEmpty) {
      _roomCenter = vm.Vector3.zero();
      _roomSize = 5.0;
      return;
    }

    double minX = double.infinity, maxX = -double.infinity;
    double minZ = double.infinity, maxZ = -double.infinity;

    void include(double x, double z) {
      minX = math.min(minX, x);
      maxX = math.max(maxX, x);
      minZ = math.min(minZ, z);
      maxZ = math.max(maxZ, z);
    }

    for (final w in walls) {
      include(w.start.dx / scale, w.start.dy / scale);
      include(w.end.dx / scale, w.end.dy / scale);
    }
    for (final f in furniture) {
      include(f.position.dx / scale, f.position.dy / scale);
    }

    if (minX == double.infinity) {
      _roomCenter = vm.Vector3.zero();
      _roomSize = 5.0;
      return;
    }

    _roomCenter = vm.Vector3(
      (minX + maxX) / 2,
      0,
      (minZ + maxZ) / 2,
    );
    _roomSize = math.max(maxX - minX, maxZ - minZ).clamp(3.0, 30.0);

    // Zoom so anpassen, dass der Raum gut sichtbar ist
    _zoom = (8.0 / _roomSize).clamp(0.4, 2.0);
  }

  void _onScaleStart(ScaleStartDetails details) {
    _lastFocal = details.focalPoint;
    _lastScale = _zoom;
  }

  void _onScaleUpdate(ScaleUpdateDetails details) {
    setState(() {
      if (details.pointerCount >= 2) {
        _zoom = (_lastScale * details.scale).clamp(0.25, 4.0);
      } else {
        final delta = details.focalPoint - _lastFocal;
        _rotationY += delta.dx * 0.008;
        _rotationX = (_rotationX + delta.dy * 0.006).clamp(-0.15, 1.5);
        _lastFocal = details.focalPoint;
      }
    });
  }

  void _resetView() {
    setState(() {
      _rotationY = 0.55;
      _rotationX = 0.55;
      _computeRoomCenter();
      _previewFurniture = null;
    });
  }

  void _openGlbPreview(PlacedFurniture f) {
    if (f.modelAsset == null) return;
    setState(() => _previewFurniture = f);
  }

  @override
  Widget build(BuildContext context) {
    final hasGlbFurniture =
        widget.plan.furniture.any((f) => f.modelAsset != null && f.modelAsset!.isNotEmpty);

    return Scaffold(
      appBar: AppBar(
        title: const Text('3D Ansicht'),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            tooltip: 'Ansicht zurücksetzen (Raummitte)',
            onPressed: _resetView,
          ),
        ],
      ),
      body: Column(
        children: [
          // Haupt-3D-Ansicht (Wände + Box-Möbel, zentriert auf Raummitte)
          Expanded(
            flex: 3,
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
                    roomCenter: _roomCenter,
                    rotationY: _rotationY,
                    rotationX: _rotationX,
                    zoom: _zoom,
                    selectedId: _previewFurniture?.id,
                  ),
                  child: const SizedBox.expand(),
                ),
              ),
            ),
          ),

          // Echte GLB-Vorschau (model_viewer_plus)
          if (_previewFurniture != null && _previewFurniture!.modelAsset != null)
            SizedBox(
              height: 220,
              child: _GlbPreviewPanel(
                furniture: _previewFurniture!,
                onClose: () => setState(() => _previewFurniture = null),
              ),
            )
          else if (hasGlbFurniture)
            _FurnitureGlbStrip(
              furniture: widget.plan.furniture
                  .where((f) => f.modelAsset != null && f.modelAsset!.isNotEmpty)
                  .toList(),
              onTap: _openGlbPreview,
            )
          else
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              color: Theme.of(context).colorScheme.surfaceContainerHighest,
              child: const Text(
                'Ein Finger = Drehen  •  Zwei Finger = Zoomen\n'
                'Ansicht startet in der Raummitte.\n'
                'Tipp: Lege Kenney-GLBs nach assets/furniture/kenney/ für echte Modelle.',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 12),
              ),
            ),
        ],
      ),
    );
  }
}

/// Horizontale Leiste mit platzierten Möbeln, die GLB haben.
class _FurnitureGlbStrip extends StatelessWidget {
  final List<PlacedFurniture> furniture;
  final ValueChanged<PlacedFurniture> onTap;

  const _FurnitureGlbStrip({
    required this.furniture,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 88,
      color: Theme.of(context).colorScheme.surfaceContainerHighest,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Padding(
            padding: EdgeInsets.fromLTRB(12, 6, 12, 2),
            child: Text(
              'Echte 3D-Modelle (tippen zum Anzeigen)',
              style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
            ),
          ),
          Expanded(
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 10),
              itemCount: furniture.length,
              separatorBuilder: (_, __) => const SizedBox(width: 8),
              itemBuilder: (context, i) {
                final f = furniture[i];
                return InkWell(
                  onTap: () => onTap(f),
                  borderRadius: BorderRadius.circular(10),
                  child: Container(
                    width: 100,
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                    decoration: BoxDecoration(
                      color: f.color.withValues(alpha: 0.85),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Icon(Icons.view_in_ar, color: Colors.white, size: 22),
                        const SizedBox(height: 4),
                        Text(
                          f.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

/// Vollständige GLB-Vorschau mit model_viewer_plus.
class _GlbPreviewPanel extends StatelessWidget {
  final PlacedFurniture furniture;
  final VoidCallback onClose;

  const _GlbPreviewPanel({
    required this.furniture,
    required this.onClose,
  });

  @override
  Widget build(BuildContext context) {
    final src = furniture.modelAsset!;

    return Container(
      color: const Color(0xFF1A1A1A),
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            child: Row(
              children: [
                const Icon(Icons.view_in_ar, color: Colors.white70, size: 18),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    '${furniture.name} – echtes GLB-Modell',
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w600,
                      fontSize: 13,
                    ),
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.close, color: Colors.white70),
                  onPressed: onClose,
                  tooltip: 'Schließen',
                ),
              ],
            ),
          ),
          Expanded(
            child: ModelViewer(
              src: src,
              alt: furniture.name,
              ar: false,
              autoRotate: true,
              cameraControls: true,
              backgroundColor: const Color(0xFF2A2A2A),
              // Falls die Asset-Datei noch fehlt, zeigt model_viewer eine Fehlermeldung
              // – das ist erwartetes Verhalten bis die GLBs im assets-Ordner liegen.
            ),
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// CustomPainter: Wände + Möbel-Boxen, Koordinaten relativ zur Raummitte
// ---------------------------------------------------------------------------

class _Room3DPainter extends CustomPainter {
  final List<Wall> walls;
  final List<PlacedFurniture> furniture;
  final double scale;
  final vm.Vector3 roomCenter;
  final double rotationY;
  final double rotationX;
  final double zoom;
  final String? selectedId;

  _Room3DPainter({
    required this.walls,
    required this.furniture,
    required this.scale,
    required this.roomCenter,
    required this.rotationY,
    required this.rotationX,
    required this.zoom,
    this.selectedId,
  });

  /// Pixel → Meter, dann Raummitte als Ursprung (Raum erscheint in der Bildmitte)
  vm.Vector3 _toLocalMeters(Offset p) {
    return vm.Vector3(
      p.dx / scale - roomCenter.x,
      0,
      p.dy / scale - roomCenter.z,
    );
  }

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);

    // Skalierung: ~70 Pixel pro Meter bei zoom=1, angepasst an Raumgröße
    final pixelsPerMeter = 70.0 * zoom;

    final matrix = vm.Matrix4.identity()
      ..translateByVector3(vm.Vector3(center.dx, center.dy, 0))
      ..scaleByDouble(pixelsPerMeter, pixelsPerMeter, pixelsPerMeter, 1.0)
      ..rotateX(rotationX)
      ..rotateY(rotationY);

    if (walls.isNotEmpty) {
      _drawFloor(canvas, matrix);
    }

    for (final wall in walls) {
      _drawWallWithOpenings(canvas, matrix, wall);
    }

    for (final f in furniture) {
      _drawFurnitureBox(canvas, matrix, f, f.id == selectedId);
    }
  }

  void _drawFurnitureBox(
    Canvas canvas,
    vm.Matrix4 matrix,
    PlacedFurniture f,
    bool selected,
  ) {
    final pos = _toLocalMeters(f.position);
    final w = f.width;
    final d = f.depth;
    final h = f.height;

    // Einfache Rotation um Y (Möbel-Rotation aus dem 2D-Editor)
    final cosR = math.cos(f.rotation);
    final sinR = math.sin(f.rotation);

    vm.Vector3 local(double lx, double ly, double lz) {
      final rx = lx * cosR - lz * sinR;
      final rz = lx * sinR + lz * cosR;
      return vm.Vector3(pos.x + rx, ly, pos.z + rz);
    }

    final hw = w / 2;
    final hd = d / 2;

    final corners = [
      local(-hw, 0, -hd),
      local(hw, 0, -hd),
      local(hw, 0, hd),
      local(-hw, 0, hd),
      local(-hw, h, -hd),
      local(hw, h, -hd),
      local(hw, h, hd),
      local(-hw, h, hd),
    ];

    final projected = corners.map((c) => _project(matrix, c)).toList();

    final faces = [
      [0, 1, 2, 3],
      [4, 5, 6, 7],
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

      canvas.drawPath(
        path,
        Paint()..color = f.color.withValues(alpha: selected ? 1.0 : 0.88),
      );
      canvas.drawPath(
        path,
        Paint()
          ..color = selected ? Colors.blueAccent : Colors.black54
          ..style = PaintingStyle.stroke
          ..strokeWidth = selected ? 2.2 : 1.0,
      );
    }
  }

  void _drawFloor(Canvas canvas, vm.Matrix4 matrix) {
    double minX = double.infinity, maxX = -double.infinity;
    double minZ = double.infinity, maxZ = -double.infinity;

    for (final w in walls) {
      final a = _toLocalMeters(w.start);
      final b = _toLocalMeters(w.end);
      minX = math.min(minX, math.min(a.x, b.x));
      maxX = math.max(maxX, math.max(a.x, b.x));
      minZ = math.min(minZ, math.min(a.z, b.z));
      maxZ = math.max(maxZ, math.max(a.z, b.z));
    }

    minX -= 0.5;
    maxX += 0.5;
    minZ -= 0.5;
    maxZ += 0.5;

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
      Paint()..color = const Color(0xFFB0BEC5).withValues(alpha: 0.45),
    );
    canvas.drawPath(
      path,
      Paint()
        ..color = const Color(0xFF78909C)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5,
    );
  }

  void _drawWallWithOpenings(Canvas canvas, vm.Matrix4 matrix, Wall wall) {
    final startM = _toLocalMeters(wall.start);
    final endM = _toLocalMeters(wall.end);
    final dir = endM - startM;
    final wallLen = dir.length;
    if (wallLen < 1e-6) return;

    final dirN = dir / wallLen;
    final h = wall.height;

    if (wall.openings.isEmpty) {
      _drawWallSegment(canvas, matrix, startM, endM, 0, h);
      return;
    }

    final sorted = List<Opening>.from(wall.openings)
      ..sort((a, b) => a.position.compareTo(b.position));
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

  void _drawWallSegment(
    Canvas canvas,
    vm.Matrix4 matrix,
    vm.Vector3 start,
    vm.Vector3 end,
    double y0,
    double y1,
  ) {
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
    canvas.drawPath(
      path,
      Paint()
        ..color = const Color(0xFF263238)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.8,
    );
  }

  Offset _project(vm.Matrix4 matrix, vm.Vector3 point) {
    final transformed = matrix.transform3(point);
    final perspective = 1.0 / (1.0 + transformed.z * 0.12);
    return Offset(transformed.x * perspective, -transformed.y * perspective);
  }

  @override
  bool shouldRepaint(covariant _Room3DPainter oldDelegate) => true;
}
