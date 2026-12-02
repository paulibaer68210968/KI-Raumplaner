import 'package:flutter/material.dart';
import 'features/floorplan/floor_plan_editor.dart';

void main() {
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
          seedColor: const Color(0xFF2E7D32), // Grün wie Planner-Feeling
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

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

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
                const SnackBar(content: Text('KI-Vorschläge kommen in einem späteren Update...')),
              );
            },
            tooltip: 'KI-Vorschläge',
          ),
        ],
      ),
      body: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              'Dein intelligenter 3D-Wohnungsplaner',
              style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 8),
            const Text(
              'Grundriss zeichnen • Zimmer einrichten • Mit KI gestalten',
              textAlign: TextAlign.center,
              style: TextStyle(color: Colors.grey),
            ),
            const SizedBox(height: 32),
            _FeatureCard(
              icon: Icons.edit_road,
              title: 'Grundriss zeichnen',
              subtitle: '2D-Plan erstellen und in 3D umwandeln',
              onTap: () {
                Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => const FloorPlanEditor()),
                );
              },
            ),
            const SizedBox(height: 12),
            _FeatureCard(
              icon: Icons.chair,
              title: 'Zimmer einrichten',
              subtitle: 'Möbel platzieren & Stile wählen',
              onTap: () {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Möbelkatalog kommt bald...')),
                );
              },
            ),
            const SizedBox(height: 12),
            _FeatureCard(
              icon: Icons.view_in_ar,
              title: '3D & AR Ansicht',
              subtitle: 'Realistisch visualisieren und in Originalgröße sehen',
              onTap: () {
                // Gehe zuerst in den Editor, dort gibt es den 3D-Button
                Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => const FloorPlanEditor()),
                );
              },
            ),
            const SizedBox(height: 12),
            _FeatureCard(
              icon: Icons.auto_awesome,
              title: 'KI-Raumgestaltung',
              subtitle: 'Automatische Vorschläge für Layout, Farben & Stil',
              onTap: () {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('KI-Features kommen bald...')),
                );
              },
            ),
            const Spacer(),
            const Text(
              'Open Source • Android first • Community willkommen',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 12, color: Colors.grey),
            ),
          ],
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () {
          Navigator.of(context).push(
            MaterialPageRoute(builder: (_) => const FloorPlanEditor()),
          );
        },
        icon: const Icon(Icons.add),
        label: const Text('Neues Projekt'),
      ),
    );
  }
}

class _FeatureCard extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  const _FeatureCard({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      elevation: 2,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.all(16.0),
          child: Row(
            children: [
              CircleAvatar(
                backgroundColor: Theme.of(context).colorScheme.primaryContainer,
                child: Icon(icon, color: Theme.of(context).colorScheme.onPrimaryContainer),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 16)),
                    const SizedBox(height: 4),
                    Text(subtitle, style: TextStyle(color: Colors.grey[600], fontSize: 13)),
                  ],
                ),
              ),
              const Icon(Icons.chevron_right),
            ],
          ),
        ),
      ),
    );
  }
}
