# KI-Raumplaner & 3D-Wohnungsplaner für dein Zuhause

**Intelligenter Raumplaner für alle, die ihr Zuhause neu planen möchten.**  
Ob Zimmer einrichten, Haus bauen, Haus einrichten oder moderne KI-Raumgestaltung nutzen – mit dem KI-Raumplaner planst du dein Zuhause einfach, kreativ und realistisch.

Von der ersten Idee bis zur Umsetzung unterstützt dich unser KI-Wohnungsplaner bei jedem Schritt. Wohnung einrichten wird damit effizient, inspirierend und professionell.

## Features (Zielbild – ähnlich Planner 5D)

### Grundriss zeichnen & Haus bauen – einfach & präzise
- 2D-Grundrisse zeichnen und direkt in realistischen 3D-Raumplaner umwandeln
- Perfekt für Neubau, Umbau oder Renovierung
- Haus bauen, planen und visualisieren – alles in einer App

### Zimmer einrichten & Haus einrichten mit KI
- Jedes Zimmer einrichten (Wohnzimmer, Schlafzimmer, Arbeitszimmer …)
- Intelligente KI-Raumgestaltung mit automatischen Vorschlägen für Möbel, Farben und Stile
- Realistisch, übersichtlich und kreativ mit dem 3D-Raumplaner

### Inneneinrichtung & Küchenplaner
- Über 8.400+ Möbel und Deko-Elemente (Ziel)
- Stilvolle und funktionale Küchen entwerfen
- Räume optimal gestalten

### Gartenplaner & Außenbereiche
- Garten, Terrasse und Außenbereiche realistisch planen
- 3D-Visualisierung vor der Umsetzung

### Weitere Funktionen
- **AR Raumplaner** – Plane mit realen Raummaßen und sieh dein Design in Originalgröße
- **3D Hausdesign** – Erstelle und visualisiere dein Zuhause in realistischem 3D
- **Grundriss erstellen** – Zeichne 2D-Grundrisse und wandle sie in 3D um
- **Außen- & Landschaftsdesign**
- **Möbelkatalog** – Großer Katalog für Inneneinrichtung
- **Architektur-Design (CAD)** – Präzise Werkzeuge
- **HD-Renderings** – Realistische Bilder mit hochwertigen Farben und Licht
- **Ideengalerie** – Inspiration aus Community-Projekten
- **Online- & Offline-Modus**
- **Cross-Platform** (Android zuerst, später iOS/Web)

## Aktueller Stand (MVP / Scaffold)

Dieses Repository ist der Startpunkt für eine Open-Source-Alternative / Lernprojekt im Stil von Planner 5D.

### Technologie-Stack (vorgeschlagen)
- **Flutter** (Cross-Platform, schönes UI, gute Performance)
- 2D-Zeichnung: CustomPainter / Interactive Viewer / flutter_drawing_board oder eigene Canvas-Logik
- 3D: `model_viewer_plus`, `flutter_3d_controller` oder WebView + Three.js
- AR: `ar_flutter_plugin` oder Google ARCore über Platform Channels
- State Management: Riverpod oder Bloc
- Lokale Speicherung: Hive / Isar / SQLite
- KI-Vorschläge: Später Integration mit OpenAI / Gemini / lokalen Modellen (Beschreibung → Layout-Vorschläge)

### Geplante Projektstruktur
```
lib/
  main.dart
  core/
  features/
    floorplan/          # 2D Grundriss zeichnen
    room3d/             # 3D Ansicht & Navigation
    furniture/          # Katalog & Platzierung
    ai_suggestions/     # KI-Raumgestaltung
    ar/                 # Augmented Reality
    projects/           # Projekte speichern/laden
    community/          # Galerie (später)
  shared/
    widgets/
    models/
    services/
assets/
  furniture/            # 3D-Modelle (GLB/GLTF)
  textures/
```

## Nächste Schritte
1. Flutter-Projekt initialisieren (`flutter create .`)
2. Einfachen 2D-Grundriss-Editor bauen (Wände, Türen, Fenster ziehen)
3. 3D-Viewer anbinden (Grundriss → 3D-Wände extrudieren)
4. Möbel platzieren (Drag & Drop)
5. Erste KI-Prompts für Layout-Vorschläge
6. AR-Modus

## Mitmachen
Pull Requests, Issues und Ideen sind willkommen!  
Ziel: Eine leistungsstarke, kostenlose / Open-Source-Alternative für Raumplanung auf Android (und darüber hinaus).

## Lizenz
MIT (vorgeschlagen) – freie Nutzung und Weiterentwicklung.

---

**Lass uns gemeinsam den intelligenten Raumplaner bauen!** 🏠✨
