import 'dart:ui';

import 'material_def.dart';
import 'opening.dart';

/// Eine einzelne Wand im Grundriss.
class Wall {
  Offset start;
  Offset end;
  double height; // Meter (3D)
  double thickness; // Meter (z.B. 0.2 = 20 cm)
  String materialId;
  Color color;
  List<Opening> openings;

  Wall({
    required this.start,
    required this.end,
    this.height = 2.7,
    this.thickness = 0.2,
    this.materialId = 'wall_white',
    Color? color,
    List<Opening>? openings,
  })  : color = color ?? MaterialLibrary.defaultWall.color,
        openings = openings ?? [];

  double get length => (end - start).distance;

  Offset get direction {
    final d = end - start;
    final len = d.distance;
    if (len < 1e-6) return Offset.zero;
    return d / len;
  }

  Offset pointAt(double t) => Offset.lerp(start, end, t.clamp(0.0, 1.0))!;

  MaterialDef get material =>
      MaterialLibrary.byId(materialId) ?? MaterialLibrary.defaultWall;

  /// Dicke in Zentimetern (Anzeige).
  int get thicknessCm => (thickness * 100).round();

  Wall copyWith({
    Offset? start,
    Offset? end,
    double? height,
    double? thickness,
    String? materialId,
    Color? color,
    List<Opening>? openings,
  }) {
    return Wall(
      start: start ?? this.start,
      end: end ?? this.end,
      height: height ?? this.height,
      thickness: thickness ?? this.thickness,
      materialId: materialId ?? this.materialId,
      color: color ?? this.color,
      openings: openings ?? List.from(this.openings),
    );
  }

  Map<String, dynamic> toJson() => {
        'startX': start.dx,
        'startY': start.dy,
        'endX': end.dx,
        'endY': end.dy,
        'height': height,
        'thickness': thickness,
        'materialId': materialId,
        'color': color.value,
        'openings': openings.map((o) => o.toJson()).toList(),
      };

  factory Wall.fromJson(Map<String, dynamic> json) {
    final matId = json['materialId'] as String? ?? 'wall_white';
    final mat = MaterialLibrary.byId(matId);
    return Wall(
      start: Offset(
        (json['startX'] as num).toDouble(),
        (json['startY'] as num).toDouble(),
      ),
      end: Offset(
        (json['endX'] as num).toDouble(),
        (json['endY'] as num).toDouble(),
      ),
      height: (json['height'] as num?)?.toDouble() ?? 2.7,
      thickness: (json['thickness'] as num?)?.toDouble() ?? 0.2,
      materialId: matId,
      color: json['color'] != null
          ? Color(json['color'] as int)
          : (mat?.color ?? MaterialLibrary.defaultWall.color),
      openings: (json['openings'] as List<dynamic>?)
              ?.map((e) => Opening.fromJson(e as Map<String, dynamic>))
              .toList() ??
          [],
    );
  }
}
