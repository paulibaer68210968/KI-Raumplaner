# 3D-Assets & Möbelkatalog – Open Source GLB Modelle

Dieses Dokument beschreibt die empfohlenen **freien** 3D-Möbelquellen und wie du sie in den KI-Raumplaner integrierst.

## Empfohlene Quelle Nr. 1: Kenney Furniture Kit (CC0)

- **140 Low-Poly-Möbel** (Tische, Stühle, Betten, Sofas, Schränke, Küche, Bad …)
- **Lizenz: CC0** (Public Domain) → kommerzielle Nutzung erlaubt, keine Attribution nötig
- Offizielle Seite: https://kenney.nl/assets/furniture-kit
- Fertiges **GLB-Pack** (empfohlen):  
  https://eclair-assets.itch.io/furniture-kit-glb-pack-140-free-cc0-3d-models  
  → Datei `furniture-kit-glb-pack-140-free-cc0-3d-models-glb.zip` (ca. 2.7 MB)

### Installation der Kenney-Modelle

1. Lade das GLB-Pack von itch.io herunter.
2. Entpacke die `.glb`-Dateien.
3. Lege sie in deinem Flutter-Projekt ab:

```
assets/
  furniture/
    kenney/
      table.glb
      chair.glb
      sofa.glb
      bed.glb
      ...
```

4. In `pubspec.yaml` unter `flutter: assets:` eintragen:

```yaml
flutter:
  assets:
    - assets/furniture/kenney/
```

5. Die Modelle werden dann über den Katalog referenziert (siehe `lib/models/furniture.dart`).

## Weitere gute Quellen

| Quelle | Modelle | Lizenz | Stil | Link |
|--------|---------|--------|------|------|
| **Kenney Furniture Kit** | 140 | **CC0** | Low-Poly | https://kenney.nl/assets/furniture-kit |
| Poly Haven Furniture | ~80+ | **CC0** | Photoreal / PBR | https://polyhaven.com/models?c=furniture |
| Quaternius Furniture | 20–100+ | CC0 | Low-Poly stylized | https://quaternius.com |
| Vinish.dev Sets | mehrere | CC BY 4.0 | Realistisch | https://vinish.dev/free-3d-models/furniture |
| Grab3D / Mixos | viele | CC0 | Gemischt | https://grab3d.com / https://www.mixos.io |

**Hinweis zu Poly Haven:** Sehr hohe Qualität, aber weniger „Katalog-Volumen“ als Kenney. Ideal für einzelne hochwertige Stücke.

## Aktueller Stand in der App

- Der Katalog in `lib/models/furniture.dart` enthält bereits stilisierte Platzhalter mit realistischen Maßen.
- Es gibt optionale Felder für `modelAsset` (Pfad zur `.glb`).
- Der 3D-Viewer unterstützt aktuell noch **Fallback-Boxen**. Echte GLB-Ladung ist vorbereitet und kann schrittweise aktiviert werden.

## Nächste technische Schritte für echte GLB-Modelle

1. `model_viewer_plus` (oder Three.js im WebView) einbinden.
2. Pro platziertem Möbel ein `ModelViewer` oder eine gemeinsame Three.js-Szene rendern.
3. Position, Rotation und Scale aus dem 2D-Editor an die 3D-Modelle übergeben.
4. Optional: Draco-Kompression für kleinere Dateien.

## Lizenz-Zusammenfassung

- **Kenney + Poly Haven** → CC0 → am einfachsten und rechtssichersten für Open-Source-Apps.
- Bei CC BY 4.0 (z. B. Vinish) muss in der App / README Attribution stehen.

---

Viel Erfolg beim Einrichten der Räume! 🏠
