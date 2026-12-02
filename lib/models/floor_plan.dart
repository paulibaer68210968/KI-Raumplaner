import 'wall.dart';

/// Ein kompletter Grundriss mit Wänden.
class FloorPlan {
  String name;
  List<Wall> walls;
  double scale; // Pixel pro Meter (für korrekte Maße)

  FloorPlan({
    this.name = 'Neues Projekt',
    List<Wall>? walls,
    this.scale = 50.0, // 50 px = 1 Meter
  }) : walls = walls ?? [];

  FloorPlan copyWith({
    String? name,
    List<Wall>? walls,
    double? scale,
  }) {
    return FloorPlan(
      name: name ?? this.name,
      walls: walls ?? List.from(this.walls),
      scale: scale ?? this.scale,
    );
  }

  Map<String, dynamic> toJson() => {
        'name': name,
        'scale': scale,
        'walls': walls.map((w) => w.toJson()).toList(),
      };

  factory FloorPlan.fromJson(Map<String, dynamic> json) {
    return FloorPlan(
      name: json['name'] as String? ?? 'Projekt',
      scale: (json['scale'] as num?)?.toDouble() ?? 50.0,
      walls: (json['walls'] as List<dynamic>?)
              ?.map((e) => Wall.fromJson(e as Map<String, dynamic>))
              .toList() ??
          [],
    );
  }
}
