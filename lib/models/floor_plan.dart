import 'wall.dart';
import 'furniture.dart';

/// Ein kompletter Grundriss mit Wänden und Möbeln.
class FloorPlan {
  String name;
  List<Wall> walls;
  List<PlacedFurniture> furniture;
  double scale; // Pixel pro Meter

  FloorPlan({
    this.name = 'Neues Projekt',
    List<Wall>? walls,
    List<PlacedFurniture>? furniture,
    this.scale = 50.0,
  })  : walls = walls ?? [],
        furniture = furniture ?? [];

  FloorPlan copyWith({
    String? name,
    List<Wall>? walls,
    List<PlacedFurniture>? furniture,
    double? scale,
  }) {
    return FloorPlan(
      name: name ?? this.name,
      walls: walls ?? List.from(this.walls),
      furniture: furniture ?? List.from(this.furniture),
      scale: scale ?? this.scale,
    );
  }

  Map<String, dynamic> toJson() => {
        'name': name,
        'scale': scale,
        'walls': walls.map((w) => w.toJson()).toList(),
        'furniture': furniture.map((f) => f.toJson()).toList(),
      };

  factory FloorPlan.fromJson(Map<String, dynamic> json) {
    return FloorPlan(
      name: json['name'] as String? ?? 'Projekt',
      scale: (json['scale'] as num?)?.toDouble() ?? 50.0,
      walls: (json['walls'] as List<dynamic>?)
              ?.map((e) => Wall.fromJson(e as Map<String, dynamic>))
              .toList() ??
          [],
      furniture: (json['furniture'] as List<dynamic>?)
              ?.map((e) => PlacedFurniture.fromJson(e as Map<String, dynamic>))
              .toList() ??
          [],
    );
  }
}
