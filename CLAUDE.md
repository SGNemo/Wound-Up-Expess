# Wound-Up Express

Idle-Spiel in Godot 4.8 (GDScript, Windows): ein Blechzug fährt durch ein Haus. Läuft nebenbei, darum geht Sparsamkeit vor Effekten.

## Befehle
- Start unter Windows: Doppelklick auf `SPIELEN.cmd`, von vorn mit `NEU-ANFANGEN.cmd` (holt Godot selbst, Logik in `tools/starten.ps1`)
- Start: `godot --path .`
- Start mit Vorgaben: `godot --path . --rendering-method gl_compatibility -- --zustand=klein` (alle Parameter: `app/launch_options.gd`)
- Test (gut 1 Minute): `godot --headless --script res://tests/run_tests.gd`, nur einzelne mit `-- --nur=winder,boni`
- Wandertest der Gäste (kein Fenster, unter einer halben Minute): `godot --headless --script res://tests/roam_test.gd`
- Balance-Zahlen (Zeit bis zur ersten Abfahrt, bis zum Vollausbau, Ertrag pro Fahrt): `godot --headless --script res://tools/bilanz.gd`, nur der Weg durch die Raten mit `-- --nur-schulden`
- Spieltest (öffnet ein Fenster, klickt sich von der Geschichte bis zum Ende der ersten Fahrt): `godot --script res://tests/play_test.gd`, Bilder dazu mit `-- --bilder=ORDNER`, nur ein Teil mit `--nur-waggon`, `--nur-kurt` oder `--nur-koffer`
- Bilder aller Tafeln, in etwa einer Minute: `godot --script res://tools/tafeln.gd -- --bilder=ORDNER --nur=bar,menue`
- Fenstertest (öffnet ein Fenster): `godot --script res://tests/window_test.gd`
- Export: `godot --headless --export-release "Windows" build/windows/wound-up-express.exe` (Ordner muss existieren)
- Messen (Windows, nur Release-Export): `.\tools\messen.ps1 -Ablauf vergleich` / `-Ablauf zustaende`
- Nach frischem Klon oder neuem `class_name` einmal: `godot --headless --import`

Tasten: WASD oder Klick laufen, 1 bis 9 zum Platz, Esc Menü, Leertaste Hauptaktion am Platz, Mausrad Zoom, Tab groß/klein, T Vordergrund an/aus, M minimieren, kleines Fenster mit der Maus ziehen.

## Regeln
- Nach jedem `git pull` muss `SPIELEN.cmd` das Spiel ohne weiteren Handgriff starten. Das gilt für jedes Paket und wird im Workflow `windows.yml` geprüft. Vor dem Mergen muss er grün sein. Neue Hauptordner mit Spieldateien in `tools/starten.ps1` (`Lies-Stand`) eintragen, neue Godot-Version samt Prüfsumme ebenda.
- Die Simulation (`core/`, `*_sim.gd`) kennt keine Nodes. Zustand folgt aus der vergangenen Zeit, nie aus Frames.
- Jede Spieleraktion läuft als Befehl durch die Simulation: `Simulation.submit()`. Fenstersteuerung ist keine Spieleraktion.
- Simulationsmodule melden ihr nächstes Ereignis über `next_event_usec` und rechnen dazwischen nichts. Zufall nur aus dem eigenen `rng`.
- Neue Zustandswerte eines Moduls gehören in `save_state()`/`load_state()`. Ändert sich das Format, `Simulation.SAVE_VERSION` erhöhen und alte Stände umrechnen.
- Neue Inhalte kommen als eigener Ordner unter `modules/` dazu, plus eine Zeile in `modules/registry.gd`.
- Ansichten (`*_view.gd`) lesen die Simulation nur. Was der Spieler tut, melden sie über `submitted`. `app/stage.gd` führt Kamera, Heizer und Plätze (`Station`), `app/hud.gd` alles Flache.
- Kern des Zugs: Der Platz ist knapp. `TripSim.tables` nennt das Spiel je Stellplatz (2 vorn, 3 hinten), `Region.routes` die Strecken, jeder Halt hat eigene Gästegewichte. Die Strecke muss die beste Tischwahl ändern (Test prüft das). Umgebaut und gewählt wird nur im Stand (mit Aufzieher vormerken).
- Ein neues Spiel braucht in `registry.gd` `game` (Quoten, Titel) und `table` (Möbel für Gäste, erbt von `GuestTable`). Eigenes Spielen kommt über `sim` und `view` dazu.
- Kurvenroulette: Ob die Kugel in der Kurve fällt, folgt aus dem Fahrplan (`TrainSim.lean_at`). `wheel.svg` und `RouletteGame.WHEEL` haben dieselbe Reihenfolge.
- Gewinne, die noch nicht gezeigt sind, versteckt jede Ansicht unter ihrem Namen: `Hud.hide_buttons`.
- Beide Waggons haben einen eigenen Innenraum (`Stage.interior`, `back_interior`), offen ist immer nur einer. Plätze hinten brauchen `Station.back`.
- Herumlaufen und Zoomen sind reine Darstellung, solange sie im Spiel nichts bewirken.
- Es gibt immer nur eine große Meldung (`Hud.announce`). Figuren und Möbel als `TinMesh` bauen, das spart Zeichenaufrufe. Was hinter geschlossenem Dach liegt, wird weder gezeichnet noch bewegt.
- Messwerte nie schätzen. Nicht Gemessenes heißt „offen“.
- Spielzahlen stehen als Konstanten im jeweiligen Modul: `attic_region.gd`, `slot_game.gd`, `slot_sim.gd`, `roulette_game.gd`, `roulette_sim.gd`, `trip_sim.gd`, `boni.gd`, `debt_sim.gd`, `luggage_game.gd`, `luggage_sim.gd`, `mouse_sim.gd`, `upgrade_sim.gd`.
- Es muss immer auch ohne Glück vorangehen: Die Ratte (`mouse_sim.gd`) und der Kessel des Automaten (garantierte Freispiele) sind der Pechschutz. Der Automat behält nach dem Startvorrat auch voll ausgebaut einen Hausvorteil (Test prüft das).
- Look: verrostete Bruchbude voller Qualm, die durch Upgrades zum Luxuszug wird. Der kleine Zug fährt durch ein riesiges Haus. Gäste tragen Mantel und eine Tiermaske aus Blech, je Sorte ein eigenes Tier; nur der Heizer (Spieler) trägt Gasmaske. Nichts Glattes, Buntes, Niedliches. Anzeigen „Glut“: dunkle Tafeln, glimmende Zahlen, Farben aus `hud.gd`.
- Oberfläche: Tafeln, Tasten und Balken nur über die Bausteine in `hud.gd` (`panel`, `button`, `toggle`, `bar`, `rule`, `icon`, `label`) und `TinCard`, nie eigene StyleBoxen. Das Aussehen steckt in `app/textures/plates.webp`, gemalt von `tools/plates.py`, gezeichnet von `Plate`; der Rahmen altert mit dem Zug (`Plate.set_tier`). Neues Zeichen = Gruppe unten in `app/icons.svg` plus Eintrag in `Hud.Icon`.
- Je Tafel glüht nur eine Taste (`big`). Was ruft, bekommt die Lampe am Wegweiser (`Hud.set_calling`). Schrift mindestens 16 (bei 1280 x 720), Tafeln unten höchstens 876 breit, sonst verdecken sie die Wegweiser.
- Geschichte „Schrottgewinn“: Zug beim Kartenspielen gewonnen, Schulden beim Sparschwein, keiner traut dir den Luxuszug zu. Vorbesitzer ist Herr Marder, er schreibt nur Briefe. Kapitel: Bedingung und Reihenfolge in `story_sim.gd`, Texte in `story_view.gd`. Sie kommen von selbst, wenn im Waggon Ruhe ist.
- Schuldschein (`debt_sim.gd`): fünf Raten ohne Frist, jede schaltet etwas frei (Hausvorteil, Fundbüro, größere Koffer, Zugbrief). Neues, das man sich verdienen soll, gehört hier oder in die Bar.
- Hausvorteil je Stellplatz (`TripSim.EDGES`, `edges`, vorgemerkt `planned_edges`): höher bringt mehr je Runde, aber Gäste bleiben kürzer. Keine Stufe darf immer die beste sein (Test prüft das).
- Fundbüro (`modules/luggage`): Gebote sind verdeckt, der Inhalt steht schon beim Hinstellen fest und bleibt bis zum Deckel geheim (`Hud.hide_buttons`). Verlust höchstens das eigene Gebot. Die Hinweise müssen das beste Gebot ändern (Test prüft das). Sammelstücke: Eintrag in `LuggageSim.PIECES`, Bild in `pieces.svg` (gleiche Reihenfolge).
- Oberflächen kommen alle aus `patina.gdshaderinc` (Materialien in `Patina`). `TinMesh` legt Farbe, Sorte und Rostneigung in die Eckpunkte; keine eigenen Materialien je Teil. `UpgradeSim.progress()` steuert Rost und Qualm stufenlos, `train_view.gd` tauscht bei `TIERS` ganze Teile aus (`_add_part`).
- Wo etwas altert, folgt aus der Lage auf dem Blech, nie aus Zufallsflecken: `TinMesh` schreibt je Fläche Maß, Naht und Nietgröße in CUSTOM0/1 (`with_joint`), der Shader macht daraus Nieten, Schweißnähte, Kantenrost und Rostfahnen. `app/textures/skin*.webp` sind 7 Lagen untereinander (Rost, Blech, Holz, Stoff, Leder, Samt, Dielen), `chips.webp` ist die Abplatzmaske. Modelle in `app/props` haben Farben in den Eckpunkten und werden mit `TinMesh.prop` eingefügt.
- Bauart des Zugs: genietet, anfangs voller geschweißter Flicken und vernagelter Fenster. Alles Blech am Zug steht in `works.gd`. Flicken gibt es früh und spät (`*_patches(late)`), beim Ausbau fallen sie nacheinander weg, die Nieten werden Messing.
- Möbel des Dachbodens: `Furniture.new().put(...).build(self)` fasst Modelle in wenige Stücke mit einem Material zusammen (Texturlagen in `modules/attic/furniture/`, Poly Haven, CC0).
- Einrichtung ohne Spielwirkung: `modules/train/decor.gd` (Waggons), `modules/attic/clutter.gd` (Dachboden, Masten und Signale am Gleis), `modules/attic/station_decor.gd` (Halte). Alles je Ecke in ein Mesh, der Test `_test_track_is_clear` prüft, dass die Waggons auch in Kurven nirgends anstoßen. Im Waggon bleibt der Gang frei (z 0,45 bis 1,65), am Bahnsteig der Streifen bis `NEAR` + 1,4 und das Ende bei -x. Papier und Elfenbein dunkel halten, sonst überstrahlen sie den Zug.
- Maße des Waggons: `Works.LENGTH` und `WIDTH`, innen reicht x von -10,9 bis +10,9 und z von -2,05 (Rückwand, fest) bis 2,9. Wer sie ändert, zieht Drehpunkte und Kupplung (`TrainSim`), `COUPLER_OVERHANGS`, `PlatformCrowd.DOORS`, `Stage.WALK_X`/`DOOR_X` und alles am rechten Ende nach.
- Sitz- und Stehplätze der Gäste stehen als Daten in `modules/train/lounge.gd` (`TABLES`, daraus `PLACES`), die Tische dazu gibt es je Ausbaustufe. Wer dort sitzt, entscheidet die Ansicht der Gäste.
- Das kleine Fenster spart über `attic_view.gd` `_save()`: kein Staub, keine Lichtbahnen, kein ferner Kleinkram. Staub ist immer `Dust` (ein Zeichenaufruf), dünne Drähte `TinMesh.wire`.
- Fahrt: `AtticRegion` legt je Strecke 18 Halte an (6 Runden, 3 Bahnsteige, immer genau 20 Minuten). Nur das Ende der Fahrt ist ein Ereignis, die Halte holt `TripSim.catch_up` nach. Wer `TripSim` liest, liest danach den Stand von jetzt. Wer am nächsten Halt wartet, steht schon ab der Abfahrt in `TripSim.waiting`.
- Aufzieher (`&"winder"` in `UpgradeSim`, `"staff": true`: Personal, zählt nicht zum Glanz): Er startet jede Fahrt `WIND_SECONDS` nach der Ankunft, solange `TripSim.auto` an ist. Im Stand ist `phase_end_usec` dann die Abfahrt, sonst `NEVER`. Mit ihm sind Strecke und Tische auch unterwegs wählbar (`planned_*`) und gelten ab der nächsten Fahrt. Ansichten lesen `next_route()`/`next_tables()`.
- Boni (`boni.gd`): An 3 der 18 Halte stehen 3 zur Wahl, bis zur Ankunft am nächsten Halt, danach nimmt `TripSim` den ersten aus `wishes`. Sie gelten bis zum Ziel. Kein Bonus darf falsche Tische ausgleichen (Test prüft das). Neuer Bonus = Eintrag in `Boni.ALL`, Bild in `boni.svg` (gleiche Reihenfolge), Ding auf der Theke in `BonusProps`.
- Bericht (`TripReport`, Ansicht `modules/report`): sammelt Fahrten, bis er gelesen ist. Er kommt nur nach Abwesenheit von selbst. Ein Blatt über allem zeigt `Hud.show_sheet`, solange ist `stage.scripted` an.
- Bahnsteige: `AtticRegion.PLATFORMS` nennt den Haltepunkt der Lok, `station_works.gd` das Bauwerk dazu, auf geradem Gleis. `PlatformCrowd` zeigt Warten, Ein- und Aussteigen, entscheidet aber nichts.
- Ändert sich das Gleis (`TrackPath.CORNERS`): Haltepunkte und Möbel nachziehen. Der Test prüft Fahrzeiten und genug Kurve fürs Roulette.
- Bewegte Figuren sind immer `Figure` (`app/figure.gd`): `position`, `heading`, `seated` setzen und `advance(delta)` rufen, solange man sie sieht. Schritte folgen aus dem Weg. Neue Geste = `_do_name(t)`, das nur Ziele setzt, plus Eintrag in `LENGTHS` und `TRAITS` (Vorlieben und Tempo je Tier). Höchstens `MAX_ACTING` Figuren gestikulieren zugleich.
- Je Tier stehen in `TRAITS` auch Gang (`gait`), Armhaltung beim Gehen und Ruhehaltungen (`sit`/`stand`, Orte der Hände in `_hand`). Der Hals dreht höchstens `NECK`, danach helfen Schultern und Hocker. Wege laufen immer über `Walk` (`app/walk.gd`): Bögen, Ausweichen, eigenes Tempo, kurze Stopps (`pause`).
- Gäste sitzen zum Spiel hin: Ein `GuestTable` füllt je Platz `seats`, `turns`, `focuses` und `ledges` (Test prüft die Richtung). Gespräche regelt `mingle`, höchstens ein Paar je Tisch, `neighbours` nennt die möglichen Paare.
- Aussehen und Gelenke der Figuren baut `Figures.Rig`, ein Mesh und ein Zeichenaufruf je Figur, auch Zigarette und Glas stecken darin. Tische führen ihre Gäste über `GuestTable.refresh(clock, players)`. Rauch der Figuren läuft über `Breath`.
- Leerlauf: Was eine Figur sonst noch bei sich trägt (Zeitung, Karten, Brot, Flasche, Schraubenschlüssel), ist `Figures.Extra` am Knochen `EXTRA`. `Figure.ride` ist, was die Fahrt mit allen im Zug macht (Anfahren, Kurve, Schienenstöße), gesetzt von `trip_view.gd`. Mit `loiters` dreht sich eine stehende Figur nach einer Weile weg.
- Gäste im Waggon führt `WagonGuests` (`modules/trip/wagon_guests.gd`): einsteigen, Platz suchen, weiterziehen, an der Bar etwas holen, aussteigen. Reine Zierde, für die Simulation spielt jeder an seinem Platz weiter. Gelaufen wird nur im offenen Waggon, je Waggon höchstens `MAX_WALKING` zugleich, kurz vor dem Halt keiner mehr. Orte sind `GuestSpot`: Die der Spieltische entstehen selbst, Sitz- und Stehplätze trägt in `Stage.guest_spots` ein, wer die Möbel stellt. Gang und `BAR_STANDS` freihalten.
- Käufe entscheidet die Simulation (`TripSim.Guest.treat`), `WagonGuests` zeigt sie: Der Gast meldet sich über `Stage.ordered`, die Ratte schenkt ein, er trägt das Gekaufte (`Figure.carry`, passende Gesten in `CARRY_ACTS`) an einen freien Platz. Gespräche an jedem Tisch führt `Chatter`.
- Innenraum und Haus haben getrennte Lampen (`Patina.INSIDE_LAYER`). Neue Lampen im Waggon brauchen diese `light_cull_mask`. Qualm immer über `Haze`, im kleinen Fenster steht er still.
- Alle Symbole liegen untereinander in `modules/slot/symbols.svg`, Reihenfolge wie in `slot_game.gd`, danach Knopf (10) und Lok (11).
- Automat: Ketten ab 3 auf Nachbarwalzen zahlen überall. In den Freispielen füllt das gezogene Glutzeichen seine Walzen, sobald es auf 3 davon liegt. Zeiten stehen in `slot_sim.gd`, `slot_view.gd` zeigt sie nur.
- Gästeautomaten (`slot_bank.gd`): drei Umrisse, das Walzenbild sitzt über den Hüten der Gäste. Alles Glas eines Stellplatzes ist ein Mesh mit `slot_bank.gdshader` (Teil und Automat in UV2), ohne Gast nur `STANDBY` hell. Flicken und Schmuck wechseln nach `Patina.wear`. Sie bleiben matter als der Lokkessel. Schmale Teile über `_add_slat`, als `box` wären sie ganz Kante und fleckig.
- Gewinnchancen: `slot_odds.gd` rechnet sie aus den Regeln aus, `slot_board.gd` zeigt sie (rechnet nebenher in einem Thread). Wer Gewichte oder Gewinne des Automaten ändert, erneuert dort `MEASURED` und `FREE_SPIN`; der Test vergleicht die Tafel mit echten Drehs.
- Ein weiterer Automat ist ein eigenes Modul mit eigenem Spiel, eigener Simulation und Ansicht. Das Walzenbild (5x3) dafür ist `app/reel_screen.gd`, es kennt keine Regeln.
- Spielstand: `user://spielstand.json` plus `.bak`. Läufe mit `--dauer` oder `--screenshot` laden und speichern nichts. Sichern und Laden als Datei: `SaveFile.export_to`/`import_from`, Menü `app/game_menu.gd`. Der ersetzte Stand bleibt als `.vorher`.
