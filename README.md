# KI-Raumplaner & 3D-Wohnungsplaner für dein Zuhause

**Intelligenter Raumplaner für alle, die ihr Zuhause neu planen möchten.**  
Ob Zimmer einrichten, Haus bauen, Haus einrichten oder moderne KI-Raumgestaltung nutzen – mit dem KI-Raumplaner planst du dein Zuhause einfach, kreativ und realistisch.

## Aktueller Stand (MVP – funktionsfähig!)

### ✅ Fertig

**2D-Grundriss-Editor**
- Wände per Drag & Drop zeichnen + Grid-Snap
- **Türen & Fenster** – Werkzeug wählen und auf eine Wand tippen
- Pan & Zoom
- Rückgängig / Alles löschen

**Raum-Erkennung**
- Automatische Erkennung geschlossener Räume aus den Wänden
- Farbige Flächen + Name + Fläche in m²
- Live-Update beim Zeichnen

**3D-Viewer**
- Extrusion der 2D-Wände in 3D
- **Öffnungen** (Türen/Fenster) werden als echte Aussparungen dargestellt
- Interaktive Rotation + Zoom

**Weitere Grundlagen**
- Modelle: `Wall`, `Opening`, `Room`, `FloorPlan`
- `RoomDetector`-Service (Graph + Cycle Detection)

### Nächste Schritte
1. Möbelkatalog + Drag-&-Drop
2. Bessere 3D-Engine / Materialien
3. KI-Vorschläge
4. AR-Modus
5. Projekte speichern (Hive / JSON)
6. Türen/Fenster nachträglich bearbeiten (Größe, Position)

### Technologie
- Flutter + CustomPainter
- vector_math für 3D
- Reine Dart-Raum-Erkennung

### Projektstruktur
```
lib/
  main.dart
  models/
    wall.dart
    opening.dart
    room.dart
    floor_plan.dart
  services/
    room_detector.dart
  features/
    floorplan/
      floor_plan_editor.dart
    room3d/
      room_3d_viewer.dart
```

## Schnellstart

```bash
git clone https://github.com/paulibaer68210968/KI-Raumplaner.git
cd KI-Raumplaner
flutter pub get
flutter run
```

1. „Grundriss zeichnen“ oder „Neues Projekt“
2. Wände zu einem **geschlossenen Raum** zeichnen → Räume werden automatisch erkannt und eingefärbt
3. Werkzeug **„Tür“** oder **„Fenster“** wählen und auf eine Wand tippen
4. „In 3D ansehen“ → Öffnungen sind als Lücken sichtbar

## Mitmachen
Pull Requests und Issues willkommen!

## Lizenz
MIT

---

**Lass uns gemeinsam den intelligenten Raumplaner bauen!** 🏠✨
