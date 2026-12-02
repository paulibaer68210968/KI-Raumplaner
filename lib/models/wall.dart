import 'dart:ui';
import 'opening.dart';

/// Eine einzelne Wand im Grundriss.
class Wall {
  Offset start;
  Offset end;
  double height; // in Metern (für 3D)
  double thickness; // in Metern
  List<Opening> openings;

  Wall({
    required this.start,
    required this.end,
    this.height = 2.7,
    this.thickness = 0.2,
    List<Opening>? openings,
  }) : openings = openings ?? [];

  double get length {
    return (end - start).distance;
  }

  /// Richtungseinheitsvektor der Wand.
  Offset get direction {
    final d = end - start;
    final len = d.distance;
    if (len < 1e-6) return Offset.zero;
    return d / len;
  }

  /// Punkt auf der Wand bei relativer Position t (0..1).
  Offset pointAt(double t) {
    return Offset.lerp(start, end, t.clamp(0.0, 1.0))!;
  }

  Wall copyWith({
    Offset? start,
    Offset? end,
    double? height,
    double? thickness,
    List<Opening>? openings,
  }) {
    return Wall(
      start: start ?? this.start,
      end: end ?? this.end,
      height: height ?? this.height,
      thickness: thickness ?? this.thickness,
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
        'openings': openings.map((o) => o.toJson()).toList(),
      };

  factory Wall.fromJson(Map<String, dynamic> json) {
    return Wall(
      start: Offset(json['startX'] as double, json['startY'] as double),
      end: Offset(json['endX'] as double, json['endY'] as double),
      height: (json['height'] as num?)?.toDouble() ?? 2.7,
      thickness: (json['thickness'] as num?)?.toDouble() ?? 0.2,
      openings: (json['openings'] as List<dynamic>?)
              ?.map((e) => Opening.fromJson(e as Map<String, dynamic>))
              .toList() ??
          [],
    );
  }
}
