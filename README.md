# KI-Raumplaner & 3D-Wohnungsplaner

Intelligenter Raumplaner (ähnlich Planner 5D) – Open Source, Flutter, Android first.

## Aktueller Stand

### ✅ Fertig
- **2D-Grundriss-Editor**: Wände, Türen, Fenster, Raum-Erkennung
- **Möbel platzieren**: Katalog + verschieben / drehen / löschen
- **3D-Viewer**: Wände mit Öffnungen + Möbel-Boxen
- **Vorbereitung für echte GLB-Modelle** (Kenney Furniture Kit)

### Open-Source 3D-Modelle (GLB)

Siehe ausführlich: **[ASSETS.md](ASSETS.md)**

**Empfohlen: Kenney Furniture Kit (140 Modelle, CC0)**
- https://kenney.nl/assets/furniture-kit
- Fertiges GLB-Pack: https://eclair-assets.itch.io/furniture-kit-glb-pack-140-free-cc0-3d-models

Nach dem Download die `.glb`-Dateien nach `assets/furniture/kenney/` legen und in `pubspec.yaml` freischalten.

Der Katalog ist bereits mit `modelAsset`-Pfaden vorbereitet. `model_viewer_plus` ist im `pubspec.yaml` eingetragen.

## Schnellstart
```bash
git clone https://github.com/paulibaer68210968/KI-Raumplaner.git
cd KI-Raumplaner
flutter pub get
flutter run
```

## Lizenz
MIT
