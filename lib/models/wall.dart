import 'dart:ui';

/// Eine einzelne Wand im Grundriss.
class Wall {
  Offset start;
  Offset end;
  double height; // in Metern (für 3D)
  double thickness; // in Metern

  Wall({
    required this.start,
    required this.end,
    this.height = 2.7,
    this.thickness = 0.2,
  });

  double get length {
    return (end - start).distance;
  }

  Wall copyWith({
    Offset? start,
    Offset? end,
    double? height,
    double? thickness,
  }) {
    return Wall(
      start: start ?? this.start,
      end: end ?? this.end,
      height: height ?? this.height,
      thickness: thickness ?? this.thickness,
    );
  }

  Map<String, dynamic> toJson() => {
        'startX': start.dx,
        'startY': start.dy,
        'endX': end.dx,
        'endY': end.dy,
        'height': height,
        'thickness': thickness,
      };

  factory Wall.fromJson(Map<String, dynamic> json) {
    return Wall(
      start: Offset(json['startX'] as double, json['startY'] as double),
      end: Offset(json['endX'] as double, json['endY'] as double),
      height: (json['height'] as num?)?.toDouble() ?? 2.7,
      thickness: (json['thickness'] as num?)?.toDouble() ?? 0.2,
    );
  }
}
