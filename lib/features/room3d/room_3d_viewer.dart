import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:vector_math/vector_math_64.dart' as vm;
import 'package:webview_flutter/webview_flutter.dart';

import '../../models/floor_plan.dart';
import '../../models/furniture.dart';
import '../../models/opening.dart';
import '../../models/wall.dart';

/// 3D-Ansicht mit echter Multi-GLB-Szene (Three.js) + Fallback-CustomPainter.
class Room3DViewer extends StatefulWidget {
  final FloorPlan plan;

  const Room3DViewer({super.key, required this.plan});

  @override
  State<Room3DViewer> createState() => _Room3DViewerState();
}

class _Room3DViewerState extends State<Room3DViewer> {
  /// true = Three.js Multi-GLB-Szene, false = einfacher CustomPainter
  bool _useWebScene = true;
  bool _webReady = false;
  bool _webFailed = false;
  String? _status;

  late final WebViewController _webController;

  // Fallback-Painter-State
  double _rotationY = 0.55;
  double _rotationX = 0.55;
  double _zoom = 1.0;
  Offset _lastFocal = Offset.zero;
  double _lastScale = 1.0;

  late vm.Vector3 _roomCenter;
  late double _roomSize;

  @override
  void initState() {
    super.initState();
    _computeRoomCenter();
    _initWebView();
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

    _roomCenter = vm.Vector3((minX + maxX) / 2, 0, (minZ + maxZ) / 2);
    _roomSize = math.max(maxX - minX, maxZ - minZ).clamp(3.0, 30.0);
    _zoom = (8.0 / _roomSize).clamp(0.4, 2.0);
  }

  void _initWebView() {
    _webController = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setBackgroundColor(const Color(0xFFE8EEF2))
      ..addJavaScriptChannel(
        'Room3DChannel',
        onMessageReceived: (msg) {
          if (msg.message == 'ready') {
            setState(() {
              _webReady = true;
              _status = 'Szene wird geladen…';
            });
            _pushSceneToWeb();
          }
        },
      )
      ..setNavigationDelegate(
        NavigationDelegate(
          onPageFinished: (_) {
            // Falls Channel schon vorher feuerte
            Future.delayed(const Duration(milliseconds: 400), () {
              if (mounted && !_webFailed) _pushSceneToWeb();
            });
          },
          onWebResourceError: (err) {
            setState(() {
              _webFailed = true;
              _useWebScene = false;
              _status = 'WebView-Fehler – Fallback aktiv';
            });
          },
        ),
      );

    _loadHtmlAsset();
  }

  Future<void> _loadHtmlAsset() async {
    try {
      final html = await rootBundle.loadString('assets/web/room_scene.html');
      await _webController.loadHtmlString(
        html,
        baseUrl: 'https://unpkg.com/', // erlaubt Three.js-CDN + relative GLB-Pfade später
      );
    } catch (e) {
      setState(() {
        _webFailed = true;
        _useWebScene = false;
        _status = 'HTML konnte nicht geladen werden';
      });
    }
  }

  /// Baut JSON für die Three.js-Szene und übergibt es an loadScene().
  Future<void> _pushSceneToWeb() async {
    final scale = widget.plan.scale;
    final cx = _roomCenter.x;
    final cz = _roomCenter.z;

    final wallsJson = widget.plan.walls.map((w) {
      return {
        'ax': w.start.dx / scale,
        'az': w.start.dy / scale,
        'bx': w.end.dx / scale,
        'bz': w.end.dy / scale,
        'height': w.height,
        'openings': w.openings
            .map((o) => {
                  'position': o.position,
                  'width': o.width,
                  'height': o.height,
                  'sillHeight': o.sillHeight,
                })
            .toList(),
      };
    }).toList();

    final furnitureJson = <Map<String, dynamic>>[];
    for (final f in widget.plan.furniture) {
      String? modelUrl;
      if (f.modelAsset != null && f.modelAsset!.isNotEmpty) {
        // Versuche Asset als Base64-Data-URL zu liefern (zuverlässig im WebView)
        modelUrl = await _assetToDataUrl(f.modelAsset!);
      }
      furnitureJson.add({
        'x': f.position.dx / scale,
        'z': f.position.dy / scale,
        'rotation': f.rotation,
        'width': f.width,
        'depth': f.depth,
        'height': f.height,
        'color': f.color.value & 0xFFFFFF,
        if (modelUrl != null) 'model': modelUrl,
      });
    }

    final payload = {
      'center': {'x': cx, 'z': cz},
      'roomSize': _roomSize,
      'walls': wallsJson,
      'furniture': furnitureJson,
    };

    final jsonStr = jsonEncode(payload);
    // Als JS-String escapen
    final escaped = jsonStr
        .replaceAll(r'\', r'\\')
        .replaceAll("'", r"\'")
        .replaceAll('\n', r'\n');

    try {
      await _webController.runJavaScript("loadScene('$escaped');");
      if (mounted) {
        setState(() => _status = null);
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _status = 'Szene-Update fehlgeschlagen';
        });
      }
    }
  }

  /// Lädt ein Flutter-Asset und gibt eine data: URL zurück (oder null).
  Future<String?> _assetToDataUrl(String assetPath) async {
    try {
      final data = await rootBundle.load(assetPath);
      final bytes = data.buffer.asUint8List();
      final b64 = base64Encode(bytes);
      return 'data:model/gltf-binary;base64,$b64';
    } catch (_) {
      return null; // Asset fehlt → Placeholder-Box in Three.js
    }
  }

  void _resetView() {
    _computeRoomCenter();
    if (_useWebScene && !_webFailed) {
      _webController.runJavaScript('resetView();');
      _pushSceneToWeb();
    } else {
      setState(() {
        _rotationY = 0.55;
        _rotationX = 0.55;
      });
    }
  }

  void _onScaleStart(ScaleStartDetails d) {
    _lastFocal = d.focalPoint;
    _lastScale = _zoom;
  }

  void _onScaleUpdate(ScaleUpdateDetails d) {
    setState(() {
      if (d.pointerCount >= 2) {
        _zoom = (_lastScale * d.scale).clamp(0.25, 4.0);
      } else {
        final delta = d.focalPoint - _lastFocal;
        _rotationY += delta.dx * 0.008;
        _rotationX = (_rotationX + delta.dy * 0.006).clamp(-0.15, 1.5);
        _lastFocal = d.focalPoint;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final glbCount = widget.plan.furniture
        .where((f) => f.modelAsset != null && f.modelAsset!.isNotEmpty)
        .length;

    return Scaffold(
      appBar: AppBar(
        title: const Text('3D Ansicht'),
        actions: [
          // Umschalter Web-Szene / Fallback
          IconButton(
            icon: Icon(_useWebScene ? Icons.view_in_ar : Icons.view_in_ar_outlined),
            tooltip: _useWebScene ? 'Einfache Ansicht' : 'Multi-GLB-Szene',
            onPressed: () {
              setState(() {
                _useWebScene = !_useWebScene && !_webFailed;
                if (!_useWebScene) _useWebScene = false;
                else if (!_webFailed) _useWebScene = true;
              });
              if (_useWebScene) _pushSceneToWeb();
            },
          ),
          IconButton(
            icon: const Icon(Icons.refresh),
            tooltip: 'Ansicht zurücksetzen (Raummitte)',
            onPressed: _resetView,
          ),
        ],
      ),
      body: Column(
        children: [
          if (_status != null)
            MaterialBanner(
              content: Text(_status!),
              actions: [
                TextButton(
                  onPressed: () => setState(() => _status = null),
                  child: const Text('OK'),
                ),
              ],
            ),
          Expanded(
            child: _useWebScene && !_webFailed
                ? Stack(
                    children: [
                      WebViewWidget(controller: _webController),
                      if (!_webReady)
                        const Center(child: CircularProgressIndicator()),
                    ],
                  )
                : GestureDetector(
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
                        ),
                        child: const SizedBox.expand(),
                      ),
                    ),
                  ),
          ),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(12),
            color: Theme.of(context).colorScheme.surfaceContainerHighest,
            child: Text(
              _useWebScene && !_webFailed
                  ? 'Multi-GLB-Szene · $glbCount Modelle · Raummitte\n'
                      'Ein Finger = Drehen · Pinch = Zoomen'
                  : 'Fallback-Ansicht (Boxen) · Raummitte\n'
                      'Ein Finger = Drehen · Zwei Finger = Zoomen',
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 12),
            ),
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Fallback CustomPainter (Wände + Box-Möbel, zentriert)
// ---------------------------------------------------------------------------

class _Room3DPainter extends CustomPainter {
  final List<Wall> walls;
  final List<PlacedFurniture> furniture;
  final double scale;
  final vm.Vector3 roomCenter;
  final double rotationY;
  final double rotationX;
  final double zoom;

  _Room3DPainter({
    required this.walls,
    required this.furniture,
    required this.scale,
    required this.roomCenter,
    required this.rotationY,
    required this.rotationX,
    required this.zoom,
  });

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
    final ppm = 70.0 * zoom;

    final matrix = vm.Matrix4.identity()
      ..translateByVector3(vm.Vector3(center.dx, center.dy, 0))
      ..scaleByDouble(ppm, ppm, ppm, 1.0)
      ..rotateX(rotationX)
      ..rotateY(rotationY);

    if (walls.isNotEmpty) _drawFloor(canvas, matrix);
    for (final wall in walls) {
      _drawWallWithOpenings(canvas, matrix, wall);
    }
    for (final f in furniture) {
      _drawFurnitureBox(canvas, matrix, f);
    }
  }

  void _drawFurnitureBox(Canvas canvas, vm.Matrix4 matrix, PlacedFurniture f) {
    final pos = _toLocalMeters(f.position);
    final cosR = math.cos(f.rotation);
    final sinR = math.sin(f.rotation);
    final hw = f.width / 2;
    final hd = f.depth / 2;
    final h = f.height;

    vm.Vector3 local(double lx, double ly, double lz) {
      final rx = lx * cosR - lz * sinR;
      final rz = lx * sinR + lz * cosR;
      return vm.Vector3(pos.x + rx, ly, pos.z + rz);
    }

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
      canvas.drawPath(path, Paint()..color = f.color.withValues(alpha: 0.88));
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
    final t = matrix.transform3(point);
    final p = 1.0 / (1.0 + t.z * 0.12);
    return Offset(t.x * p, -t.y * p);
  }

  @override
  bool shouldRepaint(covariant _Room3DPainter oldDelegate) => true;
}
