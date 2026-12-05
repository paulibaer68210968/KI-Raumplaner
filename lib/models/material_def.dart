import 'dart:ui';

/// Eintrag in der Materialbibliothek (Wände, Boden, Decke).
enum MaterialCategory { wall, floor, ceiling, furniture }

class MaterialDef {
  final String id;
  final String name;
  final MaterialCategory category;
  final Color color;
  /// Optional: Hex für 3D (ohne Alpha)
  final int colorHex;
  final String description;

  const MaterialDef({
    required this.id,
    required this.name,
    required this.category,
    required this.color,
    required this.colorHex,
    this.description = '',
  });
}

/// Vorgefertigte Materialbibliothek.
class MaterialLibrary {
  static const List<MaterialDef> all = [
    // —— Wände ——
    MaterialDef(
      id: 'wall_white',
      name: 'Weiß (Putz)',
      category: MaterialCategory.wall,
      color: Color(0xFFF5F5F5),
      colorHex: 0xF5F5F5,
      description: 'Klassischer Innenputz',
    ),
    MaterialDef(
      id: 'wall_offwhite',
      name: 'Off-White',
      category: MaterialCategory.wall,
      color: Color(0xFFFAF8F5),
      colorHex: 0xFAF8F5,
    ),
    MaterialDef(
      id: 'wall_light_grey',
      name: 'Hellgrau',
      category: MaterialCategory.wall,
      color: Color(0xFFECEFF1),
      colorHex: 0xECEFF1,
    ),
    MaterialDef(
      id: 'wall_concrete',
      name: 'Beton',
      category: MaterialCategory.wall,
      color: Color(0xFF90A4AE),
      colorHex: 0x90A4AE,
      description: 'Sichtbeton',
    ),
    MaterialDef(
      id: 'wall_brick',
      name: 'Ziegel',
      category: MaterialCategory.wall,
      color: Color(0xFFA1887F),
      colorHex: 0xA1887F,
    ),
    MaterialDef(
      id: 'wall_sand',
      name: 'Sandbeige',
      category: MaterialCategory.wall,
      color: Color(0xFFE8DCC8),
      colorHex: 0xE8DCC8,
    ),
    MaterialDef(
      id: 'wall_sage',
      name: 'Salbeigrün',
      category: MaterialCategory.wall,
      color: Color(0xFFC5D5C5),
      colorHex: 0xC5D5C5,
    ),
    MaterialDef(
      id: 'wall_blue_grey',
      name: 'Blaugrau',
      category: MaterialCategory.wall,
      color: Color(0xFFB0BEC5),
      colorHex: 0xB0BEC5,
    ),
    MaterialDef(
      id: 'wall_anthracite',
      name: 'Anthrazit',
      category: MaterialCategory.wall,
      color: Color(0xFF455A64),
      colorHex: 0x455A64,
    ),
    MaterialDef(
      id: 'wall_warm_grey',
      name: 'Warmgrau',
      category: MaterialCategory.wall,
      color: Color(0xFFD7CCC8),
      colorHex: 0xD7CCC8,
    ),

    // —— Boden ——
    MaterialDef(
      id: 'floor_oak',
      name: 'Eiche hell',
      category: MaterialCategory.floor,
      color: Color(0xFFD7CCC8),
      colorHex: 0xD7CCC8,
      description: 'Holzboden',
    ),
    MaterialDef(
      id: 'floor_walnut',
      name: 'Nussbaum',
      category: MaterialCategory.floor,
      color: Color(0xFF6D4C41),
      colorHex: 0x6D4C41,
    ),
    MaterialDef(
      id: 'floor_tile_light',
      name: 'Fliese hell',
      category: MaterialCategory.floor,
      color: Color(0xFFEEEEEE),
      colorHex: 0xEEEEEE,
    ),
    MaterialDef(
      id: 'floor_tile_grey',
      name: 'Fliese grau',
      category: MaterialCategory.floor,
      color: Color(0xFFBDBDBD),
      colorHex: 0xBDBDBD,
    ),
    MaterialDef(
      id: 'floor_concrete',
      name: 'Estrich / Beton',
      category: MaterialCategory.floor,
      color: Color(0xFF9E9E9E),
      colorHex: 0x9E9E9E,
    ),
    MaterialDef(
      id: 'floor_dark',
      name: 'Dunkelholz',
      category: MaterialCategory.floor,
      color: Color(0xFF4E342E),
      colorHex: 0x4E342E,
    ),

    // —— Decke ——
    MaterialDef(
      id: 'ceiling_white',
      name: 'Decke weiß',
      category: MaterialCategory.ceiling,
      color: Color(0xFFFAFAFA),
      colorHex: 0xFAFAFA,
    ),
    MaterialDef(
      id: 'ceiling_warm',
      name: 'Decke warmweiß',
      category: MaterialCategory.ceiling,
      color: Color(0xFFFFF8E1),
      colorHex: 0xFFF8E1,
    ),
  ];

  static List<MaterialDef> byCategory(MaterialCategory cat) =>
      all.where((m) => m.category == cat).toList();

  static MaterialDef? byId(String? id) {
    if (id == null) return null;
    try {
      return all.firstWhere((m) => m.id == id);
    } catch (_) {
      return null;
    }
  }

  static MaterialDef get defaultWall => byId('wall_white')!;
  static MaterialDef get defaultFloor => byId('floor_oak')!;
  static MaterialDef get defaultCeiling => byId('ceiling_white')!;
}
