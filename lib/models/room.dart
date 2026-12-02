import 'dart:ui';

/// Ein erkannter Raum (geschlossene Fläche aus Wänden).
class Room {
  String name;
  List<Offset> polygon; // Weltkoordinaten (Pixel im 2D-Plan)
  Color color;

  Room({
    required this.name,
    required this.polygon,
    this.color = const Color(0x334CAF50),
  });

  /// Fläche in Quadratmetern (benötigt scale = px pro Meter).
  double areaInSquareMeters(double scale) {
    if (polygon.length < 3) return 0;
    // Shoelace-Formel
    double sum = 0;
    for (int i = 0; i < polygon.length; i++) {
      final j = (i + 1) % polygon.length;
      sum += polygon[i].dx * polygon[j].dy;
      sum -= polygon[j].dx * polygon[i].dy;
    }
    final areaPx = sum.abs() / 2.0;
    return areaPx / (scale * scale);
  }

  Offset get centroid {
    if (polygon.isEmpty) return Offset.zero;
    double x = 0, y = 0;
    for (final p in polygon) {
      x += p.dx;
      y += p.dy;
    }
    return Offset(x / polygon.length, y / polygon.length);
  }
}
