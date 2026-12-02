import 'package:flutter/material.dart';
import '../../models/wall.dart';
import '../../models/floor_plan.dart';
import '../room3d/room_3d_viewer.dart';

enum EditorTool { drawWall, select, pan }

class FloorPlanEditor extends StatefulWidget {
  const FloorPlanEditor({super.key});

  @override
  State<FloorPlanEditor> createState() => _FloorPlanEditorState();
}

class _FloorPlanEditorState extends State<FloorPlanEditor> {
  FloorPlan plan = FloorPlan(name: 'Mein Grundriss');
  EditorTool currentTool = EditorTool.drawWall;

  // Für das Zeichnen einer neuen Wand
  Offset? _drawStart;
  Offset? _drawCurrent;

  // Transformation (Pan & Zoom)
  Offset _offset = Offset.zero;
  double _scale = 1.0;
  Offset _lastFocalPoint = Offset.zero;
  double _lastScale = 1.0;

  // Snap-Grid (in Pixeln)
  static const double gridSize = 20.0;

  Offset _snap(Offset point) {
    final dx = (point.dx / gridSize).round() * gridSize;
    final dy = (point.dy / gridSize).round() * gridSize;
    return Offset(dx, dy);
  }

  Offset _screenToWorld(Offset screen) {
    return (screen - _offset) / _scale;
  }

  void _onScaleStart(ScaleStartDetails details) {
    _lastFocalPoint = details.focalPoint;
    _lastScale = _scale;

    if (currentTool == EditorTool.drawWall && details.pointerCount == 1) {
      final world = _snap(_screenToWorld(details.localFocalPoint));
      setState(() {
        _drawStart = world;
        _drawCurrent = world;
      });
    }
  }

  void _onScaleUpdate(ScaleUpdateDetails details) {
    if (details.pointerCount >= 2 || currentTool == EditorTool.pan) {
      // Pan & Zoom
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

      // Nur hinzufügen, wenn die Wand eine Mindestlänge hat
      if ((end - start).distance > 10) {
        setState(() {
          plan.walls.add(Wall(start: start, end: end));
        });
      }
    }
    setState(() {
      _drawStart = null;
      _drawCurrent = null;
    });
  }

  void _clearAll() {
    setState(() {
      plan.walls.clear();
    });
  }

  void _undo() {
    if (plan.walls.isNotEmpty) {
      setState(() {
        plan.walls.removeLast();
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

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(plan.name),
        actions: [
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
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
            child: Row(
              children: [
                _ToolButton(
                  icon: Icons.edit,
                  label: 'Wand',
                  selected: currentTool == EditorTool.drawWall,
                  onTap: () => setState(() => currentTool = EditorTool.drawWall),
                ),
                const SizedBox(width: 8),
                _ToolButton(
                  icon: Icons.pan_tool_alt,
                  label: 'Verschieben',
                  selected: currentTool == EditorTool.pan,
                  onTap: () => setState(() => currentTool = EditorTool.pan),
                ),
                const Spacer(),
                Text(
                  '${plan.walls.length} Wände',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ],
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
                        drawStart: _drawStart,
                        drawCurrent: _drawCurrent,
                        offset: _offset,
                        scale: _scale,
                        gridSize: gridSize,
                      ),
                      size: Size(constraints.maxWidth, constraints.maxHeight),
                    ),
                  ),
                );
              },
            ),
          ),

          // Hinweis
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(12),
            color: Theme.of(context).colorScheme.primaryContainer.withValues(alpha: 0.3),
            child: Text(
              currentTool == EditorTool.drawWall
                  ? 'Tipp: Tippe und ziehe, um eine Wand zu zeichnen. Zwei Finger = Zoom/Pan.'
                  : 'Zwei Finger zum Zoomen und Verschieben.',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodySmall,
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
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          child: Row(
            children: [
              Icon(
                icon,
                size: 20,
                color: selected
                    ? Theme.of(context).colorScheme.onPrimary
                    : Theme.of(context).colorScheme.onSurface,
              ),
              const SizedBox(width: 6),
              Text(
                label,
                style: TextStyle(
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
  final Offset? drawStart;
  final Offset? drawCurrent;
  final Offset offset;
  final double scale;
  final double gridSize;

  _FloorPlanPainter({
    required this.walls,
    this.drawStart,
    this.drawCurrent,
    required this.offset,
    required this.scale,
    required this.gridSize,
  });

  @override
  void paint(Canvas canvas, Size size) {
    // Hintergrund-Grid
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

    // Wände zeichnen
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

      // Dicke Wand (einfach als Linie mit Breite)
      canvas.drawLine(p1, p2, wallPaint);

      // Endpunkte als kleine Kreise
      canvas.drawCircle(p1, 5 * scale, wallFill);
      canvas.drawCircle(p2, 5 * scale, wallFill);
    }

    // Aktuell gezeichnete Wand (Preview)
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

  @override
  bool shouldRepaint(covariant _FloorPlanPainter oldDelegate) {
    return oldDelegate.walls != walls ||
        oldDelegate.drawStart != drawStart ||
        oldDelegate.drawCurrent != drawCurrent ||
        oldDelegate.offset != offset ||
        oldDelegate.scale != scale;
  }
}
