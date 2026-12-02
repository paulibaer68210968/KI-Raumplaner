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

## Aktueller Stand (MVP – funktionsfähig!)

### ✅ Fertig
- **2D-Grundriss-Editor**
  - Wände per Drag & Drop zeichnen
  - Grid-Snap (magnetisches Raster)
  - Pan & Zoom mit zwei Fingern
  - Rückgängig & Alles löschen
- **3D-Viewer**
  - Automatische Extrusion der 2D-Wände in 3D
  - Interaktive Rotation (ein Finger) und Zoom (zwei Finger)
  - Bodenfläche + Achsen-Hilfe
- Schöne Material-3 Home-UI
- Modelle: `Wall` + `FloorPlan`

### Nächste Schritte
1. Türen & Fenster in den Wänden
2. Raum-Erkennung (geschlossene Flächen)
3. Möbelkatalog + Drag-&-Drop in 2D/3D
4. Bessere 3D-Engine (z. B. Three.js via WebView oder flutter_gl)
5. KI-Vorschläge (Layout / Stil)
6. AR-Modus
7. Projekte speichern (Hive / JSON)

### Technologie-Stack
- **Flutter** (Cross-Platform)
- CustomPainter für 2D & einfache 3D-Projektion
- `vector_math` für 3D-Transformationen
- Riverpod + Hive (vorbereitet)

### Projektstruktur
```
lib/
  main.dart
  models/
    wall.dart
    floor_plan.dart
  features/
    floorplan/
      floor_plan_editor.dart   ← 2D-Editor
    room3d/
      room_3d_viewer.dart      ← 3D-Viewer
```

## Schnellstart

```bash
git clone https://github.com/paulibaer68210968/KI-Raumplaner.git
cd KI-Raumplaner
flutter pub get
flutter run
```

Dann: **„Grundriss zeichnen“** oder **„Neues Projekt“** → Wände ziehen → Button **„In 3D ansehen“**.

## Android-APK mit GitHub Actions

Der Workflow **Build Android APK** erstellt automatisch eine Release-APK bei Pushes und Pull Requests gegen `main`. Du kannst ihn auch manuell starten: Im Repository **Actions → Build Android APK → Run workflow** auswählen. Nach erfolgreichem Lauf findest du unter **Artifacts** das ZIP `ki-raumplaner-apk`; darin liegt `app-release.apk` (14 Tage verfügbar).

Da das Repository noch keine Android-Plattformdateien enthält, erzeugt der Workflow diese vor dem Build automatisch. Für eine Veröffentlichung im Play Store muss zusätzlich ein eigener Release-Schlüssel sicher als GitHub Secret eingerichtet werden.

## Mitmachen
Pull Requests, Issues und Ideen sind willkommen!  
Ziel: Eine leistungsstarke, kostenlose / Open-Source-Alternative für Raumplanung auf Android (und darüber hinaus).

## Lizenz
MIT – freie Nutzung und Weiterentwicklung.

---

**Lass uns gemeinsam den intelligenten Raumplaner bauen!** 🏠✨
