# KI-Raumplaner & 3D-Wohnungsplaner

Intelligenter Raumplaner (ähnlich Planner 5D) – Open Source, Flutter, Android first.

## Aktueller Stand

### ✅ Fertig
- **2D-Grundriss-Editor**: Wände, Türen, Fenster, Raum-Erkennung
- **Möbel platzieren**: Katalog + verschieben / drehen / löschen
- **3D Multi-GLB-Szene** (Three.js im WebView):
  - Alle platzierten Kenney-Modelle gleichzeitig
  - Wände mit Türen/Fenstern
  - Kamera startet in der **Raummitte**
  - Orbit-Steuerung (drehen / zoomen)
  - Fallback-Ansicht mit Boxen, falls WebView scheitert
- **140 Kenney-GLBs** (CC0) unter `assets/furniture/kenney/`

### Open-Source 3D-Modelle

Siehe **[ASSETS.md](ASSETS.md)** – Kenney Furniture Kit (CC0).

## Schnellstart
```bash
git clone https://github.com/paulibaer68210968/KI-Raumplaner.git
cd KI-Raumplaner
flutter pub get
flutter run
```

1. Raum in 2D zeichnen, Möbel platzieren  
2. „In 3D ansehen“ → Multi-GLB-Szene, zentriert auf den Raum  

## Lizenz
MIT
