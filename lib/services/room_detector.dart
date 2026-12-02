import 'dart:math' as math;
import 'dart:ui';
import '../models/wall.dart';
import '../models/room.dart';

/// Erkennt geschlossene Räume aus einer Liste von Wänden.
///
/// Algorithmus (vereinfacht):
/// 1. Endpunkte snappen (Toleranz)
/// 2. Graph aufbauen (Kanten = Wände)
/// 3. An jedem Knoten die ausgehenden Kanten nach Winkel sortieren
/// 4. „Immer links abbiegen“ → minimale Zyklen finden (= Räume)
class RoomDetector {
  static const double snapTolerance = 12.0; // Pixel

  static List<Room> detect(List<Wall> walls) {
    if (walls.length < 3) return [];

    // 1. Alle Punkte sammeln und snappen
    final rawPoints = <Offset>[];
    for (final w in walls) {
      rawPoints.add(w.start);
      rawPoints.add(w.end);
    }

    final uniquePoints = _snapPoints(rawPoints, snapTolerance);

    // 2. Graph: Index → Liste von Nachbar-Indizes
    final graph = <int, List<int>>{};
    for (int i = 0; i < uniquePoints.length; i++) {
      graph[i] = [];
    }

    for (final wall in walls) {
      final i1 = _findClosest(uniquePoints, wall.start, snapTolerance * 1.5);
      final i2 = _findClosest(uniquePoints, wall.end, snapTolerance * 1.5);
      if (i1 != null && i2 != null && i1 != i2) {
        if (!graph[i1]!.contains(i2)) graph[i1]!.add(i2);
        if (!graph[i2]!.contains(i1)) graph[i2]!.add(i1);
      }
    }

    // 3. Für jeden Knoten die Nachbarn nach Winkel sortieren
    final sortedNeighbors = <int, List<int>>{};
    for (final entry in graph.entries) {
      final from = entry.key;
      final neighbors = List<int>.from(entry.value);
      neighbors.sort((a, b) {
        final angleA = _angle(uniquePoints[from], uniquePoints[a]);
        final angleB = _angle(uniquePoints[from], uniquePoints[b]);
        return angleA.compareTo(angleB);
      });
      sortedNeighbors[from] = neighbors;
    }

    // 4. Zyklen finden (links abbiegen)
    final cycles = <List<int>>[];
    final visitedEdges = <String>{};

    for (final start in graph.keys) {
      for (final next in sortedNeighbors[start] ?? []) {
        final edgeKey = _edgeKey(start, next);
        if (visitedEdges.contains(edgeKey)) continue;

        final cycle = _walkCycle(
          start,
          next,
          uniquePoints,
          sortedNeighbors,
          visitedEdges,
        );
        if (cycle != null && cycle.length >= 3) {
          // Nur gegen den Uhrzeigersinn (positive Fläche) behalten,
          // damit wir keine doppelten (innen/außen) bekommen.
          if (_signedArea(cycle, uniquePoints) > 0) {
            cycles.add(cycle);
          }
        }
      }
    }

    // 5. In Room-Objekte umwandeln
    final rooms = <Room>[];
    final colors = [
      const Color(0x334CAF50),
      const Color(0x332196F3),
      const Color(0x33FF9800),
      const Color(0x33E91E63),
      const Color(0x339C27B0),
      const Color(0x3300BCD4),
    ];

    for (int i = 0; i < cycles.length; i++) {
      final poly = cycles[i].map((idx) => uniquePoints[idx]).toList();
      rooms.add(Room(
        name: 'Raum ${i + 1}',
        polygon: poly,
        color: colors[i % colors.length],
      ));
    }

    return rooms;
  }

  // ---------- Hilfsfunktionen ----------

  static List<Offset> _snapPoints(List<Offset> points, double tol) {
    final result = <Offset>[];
    for (final p in points) {
      bool found = false;
      for (int i = 0; i < result.length; i++) {
        if ((result[i] - p).distance <= tol) {
          // Durchschnitt für Stabilität
          result[i] = Offset(
            (result[i].dx + p.dx) / 2,
            (result[i].dy + p.dy) / 2,
          );
          found = true;
          break;
        }
      }
      if (!found) result.add(p);
    }
    return result;
  }

  static int? _findClosest(List<Offset> points, Offset target, double maxDist) {
    int? best;
    double bestDist = maxDist;
    for (int i = 0; i < points.length; i++) {
      final d = (points[i] - target).distance;
      if (d < bestDist) {
        bestDist = d;
        best = i;
      }
    }
    return best;
  }

  static double _angle(Offset from, Offset to) {
    return math.atan2(to.dy - from.dy, to.dx - from.dx);
  }

  static String _edgeKey(int a, int b) {
    // Gerichtete Kante, damit wir beide Richtungen tracken können
    return '$a->$b';
  }

  static List<int>? _walkCycle(
    int start,
    int firstNext,
    List<Offset> points,
    Map<int, List<int>> sortedNeighbors,
    Set<String> visitedEdges,
  ) {
    final path = <int>[start, firstNext];
    visitedEdges.add(_edgeKey(start, firstNext));

    int prev = start;
    int current = firstNext;

    // Sicherheitslimit gegen Endlosschleifen
    for (int step = 0; step < 100; step++) {
      final neighbors = sortedNeighbors[current] ?? [];
      if (neighbors.isEmpty) return null;

      // Index des prev in der sortierten Liste finden
      final prevIdx = neighbors.indexOf(prev);
      if (prevIdx == -1) return null;

      // Nächster Nachbar im Uhrzeigersinn (= links abbiegen bei gegen-Uhrzeigersinn-Orientierung)
      // Wir nehmen den vorherigen in der Winkel-sortierten Liste (mod).
      final nextIdx = (prevIdx - 1 + neighbors.length) % neighbors.length;
      final next = neighbors[nextIdx];

      visitedEdges.add(_edgeKey(current, next));

      if (next == start) {
        // Zyklus geschlossen
        return path;
      }

      if (path.contains(next)) {
        // Kreuzung / kein einfacher Zyklus
        return null;
      }

      path.add(next);
      prev = current;
      current = next;
    }
    return null;
  }

  static double _signedArea(List<int> cycle, List<Offset> points) {
    double sum = 0;
    for (int i = 0; i < cycle.length; i++) {
      final j = (i + 1) % cycle.length;
      final a = points[cycle[i]];
      final b = points[cycle[j]];
      sum += a.dx * b.dy - b.dx * a.dy;
    }
    return sum / 2.0;
  }
}
