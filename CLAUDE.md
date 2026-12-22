# Wound-Up Express

Idle-Spiel in Godot 4.8 (GDScript, Windows): ein Blechzug fährt durch ein Haus. Läuft nebenbei, darum geht Sparsamkeit vor Effekten.

## Befehle
- Start unter Windows: Doppelklick auf `SPIELEN.cmd`, von vorn mit `NEU-ANFANGEN.cmd` (holt Godot selbst, Logik in `tools/starten.ps1`)
- Start: `godot --path .`
- Start mit Vorgaben: `godot --path . --rendering-method gl_compatibility -- --zustand=klein` (alle Parameter: `app/launch_options.gd`)
- Test: `godot --headless --script res://tests/run_tests.gd`
- Balance-Zahlen (Zeit bis zur ersten Abfahrt, Ertrag pro Fahrt): `godot --headless --script res://tools/bilanz.gd`
- Fenstertest (öffnet ein Fenster): `godot --script res://tests/window_test.gd`
- Export: `godot --headless --export-release "Windows" build/windows/wound-up-express.exe` (Ordner muss existieren)
- Messen (Windows, nur Release-Export): `.\tools\messen.ps1 -Ablauf vergleich` / `-Ablauf zustaende`
- Nach frischem Klon oder neuem `class_name` einmal: `godot --headless --import`

Tasten: Tab groß/klein, T Vordergrund an/aus, M minimieren, kleines Fenster mit der Maus ziehen.

## Regeln
- Nach jedem `git pull` muss `SPIELEN.cmd` das Spiel ohne weiteren Handgriff starten. Das gilt für jedes Paket und wird im Workflow `windows.yml` geprüft. Vor dem Mergen muss er grün sein. Neue Hauptordner mit Spieldateien in `tools/starten.ps1` (`Lies-Stand`) eintragen, neue Godot-Version samt Prüfsumme ebenda.
- Die Simulation (`core/`, `*_sim.gd`) kennt keine Nodes. Zustand folgt aus der vergangenen Zeit, nie aus Frames.
- Jede Spieleraktion läuft als Befehl durch die Simulation: `Simulation.submit()`. Fenstersteuerung ist keine Spieleraktion.
- Simulationsmodule melden ihr nächstes Ereignis über `next_event_usec` und rechnen dazwischen nichts. Zufall nur aus dem eigenen `rng`.
- Neue Zustandswerte eines Moduls gehören in `save_state()`/`load_state()`. Ändert sich das Format, `Simulation.SAVE_VERSION` erhöhen und alte Stände umrechnen.
- Neue Inhalte kommen als eigener Ordner unter `modules/` dazu, plus eine Zeile in `modules/registry.gd`.
- Ansichten (`*_view.gd`) lesen die Simulation nur.
- Messwerte nie schätzen. Nicht Gemessenes heißt „offen“.
- Spielzahlen stehen als Konstanten im jeweiligen Modul: `attic_region.gd`, `slot_game.gd`, `slot_sim.gd`, `trip_sim.gd`.
- Spielstand: `user://spielstand.json` plus `.bak`. Läufe mit `--dauer` oder `--screenshot` laden und speichern nichts.
