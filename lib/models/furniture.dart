import 'dart:ui';

enum FurnitureType {
  sofa,
  armchair,
  table,
  diningTable,
  chair,
  bed,
  wardrobe,
  shelf,
  desk,
  tv,
  plant,
  lamp,
}

class FurnitureItem {
  final String id;
  final FurnitureType type;
  final String name;
  final String category; // Wohnzimmer, Schlafzimmer, etc.
  final double width;  // Meter
  final double depth;  // Meter
  final double height; // Meter (für 3D)
  final Color color;

  const FurnitureItem({
    required this.id,
    required this.type,
    required this.name,
    required this.category,
    required this.width,
    required this.depth,
    required this.height,
    required this.color,
  });
}

/// Platzierte Instanz eines Möbelstücks im Grundriss.
class PlacedFurniture {
  String id;
  FurnitureType type;
  String name;
  Offset position; // Mittelpunkt in Welt-Pixeln
  double rotation; // Radiant
  double width;    // Meter
  double depth;    // Meter
  double height;   // Meter
  Color color;

  PlacedFurniture({
    required this.id,
    required this.type,
    required this.name,
    required this.position,
    this.rotation = 0.0,
    required this.width,
    required this.depth,
    required this.height,
    required this.color,
  });

  PlacedFurniture copyWith({
    Offset? position,
    double? rotation,
    double? width,
    double? depth,
    double? height,
    Color? color,
  }) {
    return PlacedFurniture(
      id: id,
      type: type,
      name: name,
      position: position ?? this.position,
      rotation: rotation ?? this.rotation,
      width: width ?? this.width,
      depth: depth ?? this.depth,
      height: height ?? this.height,
      color: color ?? this.color,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'type': type.name,
        'name': name,
        'x': position.dx,
        'y': position.dy,
        'rotation': rotation,
        'width': width,
        'depth': depth,
        'height': height,
        'color': color.value,
      };

  factory PlacedFurniture.fromJson(Map<String, dynamic> json) {
    return PlacedFurniture(
      id: json['id'] as String,
      type: FurnitureType.values.firstWhere(
        (e) => e.name == json['type'],
        orElse: () => FurnitureType.sofa,
      ),
      name: json['name'] as String,
      position: Offset(
        (json['x'] as num).toDouble(),
        (json['y'] as num).toDouble(),
      ),
      rotation: (json['rotation'] as num?)?.toDouble() ?? 0.0,
      width: (json['width'] as num).toDouble(),
      depth: (json['depth'] as num).toDouble(),
      height: (json['height'] as num).toDouble(),
      color: Color(json['color'] as int),
    );
  }
}

/// Einfacher, lizenzfreier Katalog (stilisierte Formen, keine echten Markenmodelle).
class FurnitureCatalog {
  static const List<FurnitureItem> items = [
    // Wohnzimmer
    FurnitureItem(
      id: 'sofa_3s',
      type: FurnitureType.sofa,
      name: '3-Sitzer Sofa',
      category: 'Wohnzimmer',
      width: 2.2,
      depth: 0.9,
      height: 0.85,
      color: Color(0xFF5D4037),
    ),
    FurnitureItem(
      id: 'sofa_2s',
      type: FurnitureType.sofa,
      name: '2-Sitzer Sofa',
      category: 'Wohnzimmer',
      width: 1.6,
      depth: 0.9,
      height: 0.85,
      color: Color(0xFF6D4C41),
    ),
    FurnitureItem(
      id: 'armchair',
      type: FurnitureType.armchair,
      name: 'Sessel',
      category: 'Wohnzimmer',
      width: 0.9,
      depth: 0.9,
      height: 0.9,
      color: Color(0xFF8D6E63),
    ),
    FurnitureItem(
      id: 'coffee_table',
      type: FurnitureType.table,
      name: 'Couchtisch',
      category: 'Wohnzimmer',
      width: 1.1,
      depth: 0.6,
      height: 0.45,
      color: Color(0xFFA1887F),
    ),
    FurnitureItem(
      id: 'tv',
      type: FurnitureType.tv,
      name: 'TV-Board',
      category: 'Wohnzimmer',
      width: 1.6,
      depth: 0.4,
      height: 0.5,
      color: Color(0xFF37474F),
    ),

    // Esszimmer
    FurnitureItem(
      id: 'dining_table',
      type: FurnitureType.diningTable,
      name: 'Esstisch',
      category: 'Esszimmer',
      width: 1.8,
      depth: 0.9,
      height: 0.75,
      color: Color(0xFF795548),
    ),
    FurnitureItem(
      id: 'chair',
      type: FurnitureType.chair,
      name: 'Stuhl',
      category: 'Esszimmer',
      width: 0.45,
      depth: 0.5,
      height: 0.9,
      color: Color(0xFF6D4C41),
    ),

    // Schlafzimmer
    FurnitureItem(
      id: 'bed_double',
      type: FurnitureType.bed,
      name: 'Doppelbett',
      category: 'Schlafzimmer',
      width: 1.8,
      depth: 2.0,
      height: 0.6,
      color: Color(0xFF455A64),
    ),
    FurnitureItem(
      id: 'bed_single',
      type: FurnitureType.bed,
      name: 'Einzelbett',
      category: 'Schlafzimmer',
      width: 1.0,
      depth: 2.0,
      height: 0.55,
      color: Color(0xFF546E7A),
    ),
    FurnitureItem(
      id: 'wardrobe',
      type: FurnitureType.wardrobe,
      name: 'Kleiderschrank',
      category: 'Schlafzimmer',
      width: 1.5,
      depth: 0.6,
      height: 2.2,
      color: Color(0xFF5D4037),
    ),

    // Arbeitszimmer
    FurnitureItem(
      id: 'desk',
      type: FurnitureType.desk,
      name: 'Schreibtisch',
      category: 'Arbeitszimmer',
      width: 1.4,
      depth: 0.7,
      height: 0.75,
      color: Color(0xFF6D4C41),
    ),
    FurnitureItem(
      id: 'office_chair',
      type: FurnitureType.chair,
      name: 'Bürostuhl',
      category: 'Arbeitszimmer',
      width: 0.6,
      depth: 0.6,
      height: 1.1,
      color: Color(0xFF37474F),
    ),
    FurnitureItem(
      id: 'shelf',
      type: FurnitureType.shelf,
      name: 'Regal',
      category: 'Arbeitszimmer',
      width: 0.9,
      depth: 0.35,
      height: 1.8,
      color: Color(0xFF8D6E63),
    ),

    // Deko
    FurnitureItem(
      id: 'plant',
      type: FurnitureType.plant,
      name: 'Pflanze',
      category: 'Deko',
      width: 0.4,
      depth: 0.4,
      height: 1.2,
      color: Color(0xFF2E7D32),
    ),
    FurnitureItem(
      id: 'lamp',
      type: FurnitureType.lamp,
      name: 'Stehlampe',
      category: 'Deko',
      width: 0.35,
      depth: 0.35,
      height: 1.6,
      color: Color(0xFFFFF8E1),
    ),
  ];

  static List<String> get categories {
    return items.map((e) => e.category).toSet().toList();
  }

  static List<FurnitureItem> byCategory(String category) {
    return items.where((e) => e.category == category).toList();
  }
}
