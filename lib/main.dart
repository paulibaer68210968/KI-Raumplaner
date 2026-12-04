import 'package:flutter/material.dart';

import 'features/floorplan/floor_plan_editor.dart';
import 'services/project_storage.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await ProjectStorage.init();
  runApp(const KiRaumplanerApp());
}

class KiRaumplanerApp extends StatelessWidget {
  const KiRaumplanerApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'KI-Raumplaner',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF2E7D32),
          brightness: Brightness.light,
        ),
        useMaterial3: true,
        appBarTheme: const AppBarTheme(
          centerTitle: true,
          elevation: 0,
        ),
      ),
      home: const HomeScreen(),
    );
  }
}

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  List<ProjectMeta> _projects = [];

  @override
  void initState() {
    super.initState();
    _reload();
  }

  void _reload() {
    setState(() => _projects = ProjectStorage.listProjects());
  }

  Future<void> _openNew() async {
    await Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => const FloorPlanEditor()),
    );
    _reload();
  }

  Future<void> _openProject(ProjectMeta meta) async {
    final plan = ProjectStorage.load(meta.id);
    if (plan == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Projekt konnte nicht geladen werden')),
      );
      return;
    }
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => FloorPlanEditor(
          initialPlan: plan,
          projectId: meta.id,
        ),
      ),
    );
    _reload();
  }

  Future<void> _deleteProject(ProjectMeta meta) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Projekt löschen?'),
        content: Text('„${meta.name}“ wirklich löschen?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Abbrechen')),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Löschen'),
          ),
        ],
      ),
    );
    if (ok == true) {
      await ProjectStorage.delete(meta.id);
      _reload();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('KI-Raumplaner'),
        actions: [
          IconButton(
            icon: const Icon(Icons.lightbulb_outline),
            onPressed: () {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('KI-Vorschläge kommen in einem späteren Update…')),
              );
            },
            tooltip: 'KI-Vorschläge',
          ),
        ],
      ),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              'Dein intelligenter 3D-Wohnungsplaner',
              style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 4),
            const Text(
              'Grundriss zeichnen • echte Wände • Maße in cm • speichern',
              textAlign: TextAlign.center,
              style: TextStyle(color: Colors.grey, fontSize: 13),
            ),
            const SizedBox(height: 20),
            FilledButton.icon(
              onPressed: _openNew,
              icon: const Icon(Icons.add),
              label: const Text('Neues Projekt'),
              style: FilledButton.styleFrom(
                padding: const EdgeInsets.symmetric(vertical: 14),
              ),
            ),
            const SizedBox(height: 20),
            Row(
              children: [
                Text(
                  'Gespeicherte Projekte',
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                ),
                const Spacer(),
                Text(
                  '${_projects.length}',
                  style: TextStyle(color: Colors.grey[600]),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Expanded(
              child: _projects.isEmpty
                  ? Center(
                      child: Text(
                        'Noch keine Projekte.\nTippe auf „Neues Projekt“.',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: Colors.grey[600]),
                      ),
                    )
                  : ListView.separated(
                      itemCount: _projects.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 8),
                      itemBuilder: (context, i) {
                        final p = _projects[i];
                        final date =
                            '${p.updatedAt.day.toString().padLeft(2, '0')}.'
                            '${p.updatedAt.month.toString().padLeft(2, '0')}.'
                            '${p.updatedAt.year} '
                            '${p.updatedAt.hour.toString().padLeft(2, '0')}:'
                            '${p.updatedAt.minute.toString().padLeft(2, '0')}';
                        return Card(
                          child: ListTile(
                            leading: CircleAvatar(
                              backgroundColor: Theme.of(context)
                                  .colorScheme
                                  .primaryContainer,
                              child: const Icon(Icons.home_work_outlined),
                            ),
                            title: Text(p.name),
                            subtitle: Text(
                              '$date · ${p.wallCount} Wände · ${p.furnitureCount} Möbel',
                              style: const TextStyle(fontSize: 12),
                            ),
                            trailing: IconButton(
                              icon: const Icon(Icons.delete_outline, color: Colors.red),
                              onPressed: () => _deleteProject(p),
                            ),
                            onTap: () => _openProject(p),
                          ),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }
}
