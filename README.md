# KI-Raumplaner & 3D-Wohnungsplaner

Intelligenter Raumplaner (ähnlich Planner 5D) – Open Source, Flutter, Android first.

## Aktueller Stand

### ✅ Fertig
- **2D-Grundriss-Editor**: Wände zeichnen, Grid-Snap, Pan/Zoom
- **Türen & Fenster**: platzieren + nachträglich bearbeiten (Breite, Fensterbank, löschen)
- **Raum-Erkennung**: geschlossene Räume automatisch finden + m² anzeigen
- **Möbel platzieren**:
  - Eigener **stilisierter Katalog** (Sofa, Bett, Tisch, Schrank, Stuhl, Regal, Pflanze …)
  - **Keine echten IKEA-/Markenmodelle** (Copyright) – freie geometrische Formen mit realistischen Maßen
  - Platzieren, verschieben, drehen, löschen
- **3D-Viewer**: Wände mit Öffnungen + Möbel als Boxen

### Nächste Ideen
- Bessere 3D-Modelle / Materialien
- KI-Layout-Vorschläge
- AR
- Projekte speichern

## Möbelkatalog – Hinweis
Es gibt **keinen offiziellen IKEA-Katalog**. Echte Marken-3D-Modelle sind urheberrechtlich geschützt.  
Deshalb enthält die App einen **eigenen, freien Katalog** mit stilisierten Formen und typischen Maßen (z. B. 3-Sitzer 2,2 m, Doppelbett 1,8 × 2,0 m). Später können echte Open-Source-GLB-Modelle ergänzt werden.

## Schnellstart
```bash
git clone https://github.com/paulibaer68210968/KI-Raumplaner.git
cd KI-Raumplaner
flutter pub get
flutter run
```

1. Wände zu einem Raum zeichnen  
2. Tür/Fenster-Werkzeug → auf Wand tippen (nochmal tippen = bearbeiten)  
3. „Möbel“ → Katalog öffnen → Möbel wählen → in den Raum tippen  
4. Ausgewähltes Möbel verschieben / drehen / löschen  
5. „In 3D ansehen“

## Lizenz
MIT
