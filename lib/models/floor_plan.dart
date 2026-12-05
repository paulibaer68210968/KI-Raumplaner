import 'furniture.dart';
import 'wall.dart';

/// Ein kompletter Grundriss mit Wänden und Möbeln.
class FloorPlan {
  String name;
  List<Wall> walls;
  List<PlacedFurniture> furniture;
  double scale; // Pixel pro Meter
  String floorMaterialId;
  String ceilingMaterialId;

  FloorPlan({
    this.name = 'Neues Projekt',
    List<Wall>? walls,
    List<PlacedFurniture>? furniture,
    this.scale = 50.0,
    this.floorMaterialId = 'floor_oak',
    this.ceilingMaterialId = 'ceiling_white',
  })  : walls = walls ?? [],
        furniture = furniture ?? [];

  FloorPlan copyWith({
    String? name,
    List<Wall>? walls,
    List<PlacedFurniture>? furniture,
    double? scale,
    String? floorMaterialId,
    String? ceilingMaterialId,
  }) {
    return FloorPlan(
      name: name ?? this.name,
      walls: walls ?? List.from(this.walls),
      furniture: furniture ?? List.from(this.furniture),
      scale: scale ?? this.scale,
      floorMaterialId: floorMaterialId ?? this.floorMaterialId,
      ceilingMaterialId: ceilingMaterialId ?? this.ceilingMaterialId,
    );
  }

  Map<String, dynamic> toJson() => {
        'name': name,
        'scale': scale,
        'floorMaterialId': floorMaterialId,
        'ceilingMaterialId': ceilingMaterialId,
        'walls': walls.map((w) => w.toJson()).toList(),
        'furniture': furniture.map((f) => f.toJson()).toList(),
      };

  factory FloorPlan.fromJson(Map<String, dynamic> json) {
    return FloorPlan(
      name: json['name'] as String? ?? 'Projekt',
      scale: (json['scale'] as num?)?.toDouble() ?? 50.0,
      floorMaterialId: json['floorMaterialId'] as String? ?? 'floor_oak',
      ceilingMaterialId:
          json['ceilingMaterialId'] as String? ?? 'ceiling_white',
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
