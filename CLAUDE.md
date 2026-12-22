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
- Ansichten (`*_view.gd`) lesen die Simulation nur. Was der Spieler tut, melden sie über `submitted`. `app/stage.gd` führt Kamera, Heizer und Plätze (`Station`), `app/hud.gd` alles Flache.
- Kern des Zugs: Der Platz ist knapp. `TripSim.tables` nennt das Spiel je Stellplatz (2 vorn, 3 hinten), `Region.routes` die Strecken, jeder Halt hat eigene Gästegewichte. Die Strecke muss die beste Tischwahl ändern (Test prüft das). Umgebaut und gewählt wird nur im Stand.
- Ein neues Spiel braucht in `registry.gd` `game` (Quoten, Titel) und `table` (Möbel für Gäste, erbt von `GuestTable`). Eigenes Spielen kommt über `sim` und `view` dazu.
- Kurvenroulette: Ob die Kugel in der Kurve fällt, folgt aus dem Fahrplan (`TrainSim.lean_at`). `wheel.svg` und `RouletteGame.WHEEL` haben dieselbe Reihenfolge.
- Gewinne, die noch nicht gezeigt sind, versteckt jede Ansicht unter ihrem Namen: `Hud.hide_buttons`.
- Beide Waggons haben einen eigenen Innenraum (`Stage.interior`, `back_interior`), offen ist immer nur einer. Plätze hinten brauchen `Station.back`.
- Herumlaufen und Zoomen sind reine Darstellung, solange sie im Spiel nichts bewirken.
- Es gibt immer nur eine große Meldung (`Hud.announce`). Figuren und Möbel als `TinMesh` bauen, das spart Zeichenaufrufe. Was hinter geschlossenem Dach liegt, wird weder gezeichnet noch bewegt.
- Messwerte nie schätzen. Nicht Gemessenes heißt „offen“.
- Spielzahlen stehen als Konstanten im jeweiligen Modul: `attic_region.gd`, `slot_game.gd`, `slot_sim.gd`, `roulette_game.gd`, `roulette_sim.gd`, `trip_sim.gd`, `mouse_sim.gd`, `upgrade_sim.gd`.
- Es muss immer auch ohne Glück vorangehen: Die Ratte (`mouse_sim.gd`) und der Kessel des Automaten (garantierte Freispiele) sind der Pechschutz. Der Automat behält nach dem Startvorrat auch voll ausgebaut einen Hausvorteil (Test prüft das).
- Look: verrostete Bruchbude voller Qualm, die durch Upgrades zum Luxuszug wird. Der kleine Zug fährt durch ein riesiges Haus. Gäste tragen Mantel und eine Tiermaske aus Blech, je Sorte ein eigenes Tier; nur der Heizer (Spieler) trägt Gasmaske. Nichts Glattes, Buntes, Niedliches. Anzeigen „Glut“: dunkle Tafeln, glimmende Zahlen, Farben aus `hud.gd`.
- Geschichte „Schrottgewinn“: Zug beim Kartenspielen gewonnen, Schulden beim Sparschwein, keiner traut dir den Luxuszug zu.
- Oberflächen kommen alle aus `patina.gdshaderinc` (Materialien in `Patina`). `TinMesh` legt Farbe, Sorte und Rostneigung in die Eckpunkte; keine eigenen Materialien je Teil. `UpgradeSim.progress()` steuert Rost und Qualm stufenlos, `train_view.gd` tauscht bei `TIERS` ganze Teile aus (`_add_part`).
- `app/textures/patina*.webp` sind je 6 Lagen untereinander (Rost mit Maske im Alpha, Blech, Holz, Stoff, Leder, Samt), Reihenfolge wie in `patina.gdshaderinc`. Modelle in `app/props` haben Farben in den Eckpunkten und werden mit `TinMesh.prop` eingefügt.
- Bewegte Figuren sind immer `Figure` (`app/figure.gd`): `position`, `heading`, `seated` setzen und `advance(delta)` rufen, solange man sie sieht. Schritte folgen aus dem Weg. Neue Geste = `_do_name(t)`, das nur Ziele setzt, plus Eintrag in `LENGTHS` und `TRAITS` (Vorlieben und Tempo je Tier). Höchstens `MAX_ACTING` Figuren gestikulieren zugleich.
- Aussehen und Gelenke der Figuren baut `Figures.Rig`, ein Mesh und ein Zeichenaufruf je Figur, auch Zigarette und Glas stecken darin. Tische führen ihre Gäste über `GuestTable.refresh(clock, players)`. Rauch der Figuren läuft über `Breath`.
- Innenraum und Haus haben getrennte Lampen (`Patina.INSIDE_LAYER`). Neue Lampen im Waggon brauchen diese `light_cull_mask`. Qualm immer über `Haze`, im kleinen Fenster steht er still.
- Alle Symbole liegen untereinander in `modules/slot/symbols.svg`, Reihenfolge wie in `slot_game.gd`, danach Knopf (10) und Lok (11).
- Automat: Ketten ab 3 auf Nachbarwalzen zahlen überall. In den Freispielen füllt das gezogene Glutzeichen seine Walzen, sobald es auf 3 davon liegt. Zeiten stehen in `slot_sim.gd`, `slot_view.gd` zeigt sie nur.
- Ein weiterer Automat ist ein eigenes Modul mit eigenem Spiel, eigener Simulation und Ansicht. Das Walzenbild (5x3) dafür ist `app/reel_screen.gd`, es kennt keine Regeln.
- Spielstand: `user://spielstand.json` plus `.bak`. Läufe mit `--dauer` oder `--screenshot` laden und speichern nichts.
