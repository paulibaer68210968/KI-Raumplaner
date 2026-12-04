import 'dart:convert';

import 'package:hive_flutter/hive_flutter.dart';

import '../models/floor_plan.dart';

/// Lokales Speichern/Laden von Grundriss-Projekten (Hive, JSON).
class ProjectStorage {
  static const _boxName = 'projects';
  static const _metaKey = '__meta__';

  static Box<String>? _box;

  static Future<void> init() async {
    await Hive.initFlutter();
    _box = await Hive.openBox<String>(_boxName);
  }

  static Box<String> get box {
    final b = _box;
    if (b == null) {
      throw StateError('ProjectStorage.init() muss zuerst aufgerufen werden');
    }
    return b;
  }

  /// Alle gespeicherten Projekte (neueste zuerst).
  static List<ProjectMeta> listProjects() {
    final result = <ProjectMeta>[];
    for (final key in box.keys) {
      if (key == _metaKey) continue;
      final raw = box.get(key);
      if (raw == null) continue;
      try {
        final map = jsonDecode(raw) as Map<String, dynamic>;
        result.add(ProjectMeta(
          id: key as String,
          name: map['name'] as String? ?? 'Projekt',
          updatedAt: DateTime.tryParse(map['updatedAt'] as String? ?? '') ??
              DateTime.fromMillisecondsSinceEpoch(0),
          wallCount: (map['walls'] as List?)?.length ?? 0,
          furnitureCount: (map['furniture'] as List?)?.length ?? 0,
        ));
      } catch (_) {
        // defekter Eintrag überspringen
      }
    }
    result.sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
    return result;
  }

  static Future<void> save(FloorPlan plan, {String? id}) async {
    final projectId = id ?? 'p_${DateTime.now().millisecondsSinceEpoch}';
    final data = plan.toJson();
    data['updatedAt'] = DateTime.now().toIso8601String();
    data['id'] = projectId;
    await box.put(projectId, jsonEncode(data));
  }

  static FloorPlan? load(String id) {
    final raw = box.get(id);
    if (raw == null) return null;
    try {
      final map = jsonDecode(raw) as Map<String, dynamic>;
      return FloorPlan.fromJson(map);
    } catch (_) {
      return null;
    }
  }

  static Future<void> delete(String id) async {
    await box.delete(id);
  }

  static Future<void> rename(String id, String newName) async {
    final plan = load(id);
    if (plan == null) return;
    plan.name = newName;
    await save(plan, id: id);
  }
}

class ProjectMeta {
  final String id;
  final String name;
  final DateTime updatedAt;
  final int wallCount;
  final int furnitureCount;

  ProjectMeta({
    required this.id,
    required this.name,
    required this.updatedAt,
    required this.wallCount,
    required this.furnitureCount,
  });
}
