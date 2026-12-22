# Wound-Up Express

Idle-Spiel in Godot 4.8 (GDScript, Windows): ein Blechzug fährt durch ein Haus. Läuft nebenbei, darum geht Sparsamkeit vor Effekten.

## Befehle
- Start: `godot --path .`
- Start mit Vorgaben: `godot --path . --rendering-method gl_compatibility -- --zustand=klein` (alle Parameter: `app/launch_options.gd`)
- Test: `godot --headless --script res://tests/run_tests.gd`
- Fenstertest (öffnet ein Fenster): `godot --script res://tests/window_test.gd`
- Export: `godot --headless --export-release "Windows" build/windows/wound-up-express.exe` (Ordner muss existieren)
- Messen (Windows, nur Release-Export): `.\tools\messen.ps1 -Ablauf vergleich` / `-Ablauf zustaende`
- Nach frischem Klon oder neuem `class_name` einmal: `godot --headless --import`

Tasten: Tab groß/klein, T Vordergrund an/aus, M minimieren, kleines Fenster mit der Maus ziehen.

## Regeln
- Die Simulation (`core/`, `*_sim.gd`) kennt keine Nodes. Zustand folgt aus der vergangenen Zeit, nie aus Frames.
- Jede Spieleraktion läuft als Befehl durch die Simulation: `Simulation.submit()`. Fenstersteuerung ist keine Spieleraktion.
- Neue Inhalte kommen als eigener Ordner unter `modules/` dazu, plus eine Zeile in `modules/registry.gd`.
- Ansichten (`*_view.gd`) lesen die Simulation nur.
- Messwerte nie schätzen. Nicht Gemessenes heißt „offen“.
