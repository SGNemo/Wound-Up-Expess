# Wound-Up Express

Idle-Spiel in Godot 4.8 (GDScript, Windows): ein Blechzug fährt durch ein Haus. Läuft nebenbei, darum geht Sparsamkeit vor Effekten.

## Befehle
- Start unter Windows: Doppelklick auf `SPIELEN.cmd`, von vorn mit `NEU-ANFANGEN.cmd` (holt Godot selbst, Logik in `tools/starten.ps1`)
- Start: `godot --path .`
- Start mit Vorgaben: `godot --path . --rendering-method gl_compatibility -- --zustand=klein` (alle Parameter: `app/launch_options.gd`)
- Test: `godot --headless --script res://tests/run_tests.gd`
- Balance-Zahlen (Zeit bis zur ersten Abfahrt, bis zum Vollausbau, Ertrag pro Fahrt): `godot --headless --script res://tools/bilanz.gd`
- Spieltest (öffnet ein Fenster, klickt sich von der Geschichte bis zum Ende der ersten Fahrt): `godot --script res://tests/play_test.gd`, Bilder dazu mit `-- --bilder=ORDNER`
- Fenstertest (öffnet ein Fenster): `godot --script res://tests/window_test.gd`
- Export: `godot --headless --export-release "Windows" build/windows/wound-up-express.exe` (Ordner muss existieren)
- Messen (Windows, nur Release-Export): `.\tools\messen.ps1 -Ablauf vergleich` / `-Ablauf zustaende`
- Nach frischem Klon oder neuem `class_name` einmal: `godot --headless --import`

Tasten: WASD oder Klick laufen, Leertaste Hauptaktion am Platz, Mausrad Zoom, Tab groß/klein, T Vordergrund an/aus, M minimieren, kleines Fenster mit der Maus ziehen.

## Regeln
- Nach jedem `git pull` muss `SPIELEN.cmd` das Spiel ohne weiteren Handgriff starten. Das gilt für jedes Paket und wird im Workflow `windows.yml` geprüft. Vor dem Mergen muss er grün sein. Neue Hauptordner mit Spieldateien in `tools/starten.ps1` (`Lies-Stand`) eintragen, neue Godot-Version samt Prüfsumme ebenda.
- Die Simulation (`core/`, `*_sim.gd`) kennt keine Nodes. Zustand folgt aus der vergangenen Zeit, nie aus Frames.
- Jede Spieleraktion läuft als Befehl durch die Simulation: `Simulation.submit()`. Fenstersteuerung ist keine Spieleraktion.
- Simulationsmodule melden ihr nächstes Ereignis über `next_event_usec` und rechnen dazwischen nichts. Zufall nur aus dem eigenen `rng`.
- Neue Zustandswerte eines Moduls gehören in `save_state()`/`load_state()`. Ändert sich das Format, `Simulation.SAVE_VERSION` erhöhen und alte Stände umrechnen.
- Neue Inhalte kommen als eigener Ordner unter `modules/` dazu, plus eine Zeile in `modules/registry.gd`.
- Ansichten (`*_view.gd`) lesen die Simulation nur. Was der Spieler tut, melden sie über `submitted`. `app/stage.gd` führt Kamera, Schaffner und Plätze (`Station`), `app/hud.gd` alles Flache.
- Herumlaufen und Zoomen sind reine Darstellung, solange sie im Spiel nichts bewirken.
- Es gibt immer nur eine große Meldung (`Hud.announce`). Figuren und Möbel als `TinMesh` bauen, das spart Zeichenaufrufe. Was hinter geschlossenem Dach liegt, wird weder gezeichnet noch bewegt.
- Messwerte nie schätzen. Nicht Gemessenes heißt „offen“.
- Spielzahlen stehen als Konstanten im jeweiligen Modul: `attic_region.gd`, `slot_game.gd`, `slot_sim.gd`, `trip_sim.gd`, `mouse_sim.gd`, `upgrade_sim.gd`.
- Es muss immer auch ohne Glück vorangehen: Die Staubmaus (`mouse_sim.gd`) und der Kessel des Automaten (garantierte Freispiele) sind der Pechschutz. Der Automat behält nach dem Startvorrat auch voll ausgebaut einen Hausvorteil (Test prüft das).
- Look: Nachtcasino aus Blech. Schwarz, Bordeaux, Messing, Samt, Neon; Figuren schlank in Abendgarderobe. Farben aus `hud.gd` und `figures.gd`, nichts Kinderzimmer-Buntes.
- Alle Symbole liegen untereinander in `modules/slot/symbols.svg`, Reihenfolge wie in `slot_game.gd`, danach Knopf (8) und Lok (9).
- Spielstand: `user://spielstand.json` plus `.bak`. Läufe mit `--dauer` oder `--screenshot` laden und speichern nichts.
