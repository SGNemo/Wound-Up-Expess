extends SceneTree
## Spielt Millionen Runden an Automat, Kurvenroulette und Koffern und sagt, was dabei
## herauskommt. Headless:
## godot --headless --script res://tools/dauerlauf.gd [-- --nur=automat,roulette,koffer --millionen=1 --seed=1]
## Die Werte für SlotOdds.MEASURED und FREE_SPIN, fertig zum Einsetzen: --messwerte
##
## Je Kern rechnet ein eigenes Godot (Threads bremsen sich in GDScript gegenseitig aus).
## Gleicher Seed, gleiches Ergebnis, egal wie viele Kerne: Jedes Päckchen würfelt für sich. Aus dem Streuen der Päckchen folgt das ±, darin liegt der wahre Wert zu 95 %.

const PACKS := 100
const GAMES: Array[String] = ["automat", "roulette", "koffer"]
## [Name, Kasten klemmt, Stufe von Kessel und Fahrscheinen]
const SLOTS: Array[Array] = [["Kasten klemmt", true, 0], ["normal", false, 0], ["voll ausgebaut", false, 99]]
const LEANS: Array[float] = [0.0, 0.5, 1.0]

var _rounds := 1_000_000
var _seed := 1
var _packs: Dictionary[String, Array] = {}  ## je Zeile die Zahlenreihen aller Päckchen


func _init() -> void:
	var wanted: PackedStringArray = GAMES
	var share := Vector2i.ZERO  # dieser Lauf rechnet Teil x von y ...
	var target := ""  # ... und schreibt ihn hierhin
	for argument in OS.get_cmdline_user_args():
		var value := argument.get_slice("=", 1)
		if argument.begins_with("--nur="):
			wanted = value.split(",")
		elif argument.begins_with("--millionen=") and value.to_float() > 0.0:
			_rounds = maxi(PACKS, roundi(value.to_float() * 1e6))
		elif argument.begins_with("--seed=") and value.is_valid_int():
			_seed = value.to_int()
		elif argument == "--messwerte":
			wanted = ["messwerte"]
		elif argument.begins_with("--teil="):
			share = Vector2i(value.get_slice("/", 0).to_int(), value.get_slice("/", 1).to_int())
		elif argument.begins_with("--ziel="):
			target = argument.trim_prefix("--ziel=")
		else:
			_refuse("Unbekannt: %s" % argument)
			return
	for game in wanted:
		if not GAMES.has(game) and game != "messwerte":
			_refuse("Unbekanntes Spiel: %s, es gibt %s" % [game, ", ".join(GAMES)])
			return
	var jobs := _jobs(wanted)
	if target:
		var done := {}
		for job in jobs:
			done[job] = _play_share(job, jobs[job], share)
		FileAccess.open(target, FileAccess.WRITE).store_string(JSON.stringify(done))
		quit()
		return
	var started := Time.get_ticks_msec()
	print("%s Runden je Zeile, Seed %d" % [_thousands(_rounds), _seed])
	if not _share_out(jobs.keys()):
		_refuse("Ein Teil der Rechnung ist abgebrochen")
		return
	if wanted.has("automat"):
		_report_slot()
	if wanted.has("roulette"):
		_report_roulette()
	if wanted.has("koffer"):
		_report_luggage()
	if wanted.has("messwerte"):
		_report_board()
	print("\nFertig nach %.0f Sekunden" % ((Time.get_ticks_msec() - started) / 1000.0))
	quit()


func _refuse(why: String) -> void:
	printerr(why)
	quit(1)


## Je Zeile, was ein Päckchen dafür tut: play(rng, Runden) gibt eine Zahlenreihe zurück.
func _jobs(wanted: PackedStringArray) -> Dictionary[String, Callable]:
	var jobs: Dictionary[String, Callable] = {}
	if wanted.has("automat"):
		for setup in SLOTS:
			jobs[setup[0]] = _spin.bind(setup[1], setup[2])
	if wanted.has("roulette"):
		for lean in LEANS:
			jobs["Schräglage %.0f %%" % (lean * 100.0)] = _throw.bind(lean)
	if wanted.has("koffer"):
		jobs["koffer"] = _bid
	if wanted.has("messwerte"):
		for lucky: bool in [false, true]:
			jobs[str(lucky)] = _look.bind(lucky)
	return jobs


func _play_share(job: String, play: Callable, share: Vector2i) -> Array:
	var results := []
	for pack in range(share.x, PACKS, share.y):
		var rng := RandomNumberGenerator.new()
		rng.seed = hash([_seed, job, pack])
		@warning_ignore("integer_division")
		var rounds := _rounds * (pack + 1) / PACKS - _rounds * pack / PACKS
		results.append(Array(play.call(rng, rounds)))
	return results


## Verteilt die Päckchen reihum auf ein Godot je Kern und sammelt sie wieder ein.
func _share_out(jobs: Array[String]) -> bool:
	var helpers := clampi(OS.get_processor_count(), 1, PACKS)
	var running: Dictionary[int, String] = {}
	for i in helpers:
		var target := OS.get_temp_dir().path_join("dauerlauf-%d-%d.json" % [OS.get_process_id(), i])
		var arguments: PackedStringArray = ["--headless", "--no-header", "--path", ProjectSettings.globalize_path("res://"), "--script", "res://tools/dauerlauf.gd", "--"]
		arguments.append_array(OS.get_cmdline_user_args())
		arguments.append_array(["--teil=%d/%d" % [i, helpers], "--ziel=" + target])
		running[OS.create_process(OS.get_executable_path(), arguments)] = target
	for job in jobs:
		_packs[job] = []
	var complete := running.size() == helpers
	for process in running:
		while process > 0 and OS.is_process_running(process):
			OS.delay_msec(50)
		var done: Variant = JSON.parse_string(FileAccess.get_file_as_string(running[process])) if FileAccess.file_exists(running[process]) else null
		if done is Dictionary:
			DirAccess.remove_absolute(running[process])
			for job in jobs:
				_packs[job].append_array(done[job])
		else:
			complete = false
	return complete


## Verhältnis zweier Spalten über alle Päckchen und wie weit es danebenliegen kann.
func _ratio(packs: Array, over: int, under: int) -> Vector2:
	var top := 0.0
	var bottom := 0.0
	for pack in packs:
		top += pack[over]
		bottom += pack[under]
	var rate := top / bottom
	var spread := 0.0
	for pack in packs:
		spread += (pack[over] - rate * pack[under]) ** 2
	return Vector2(rate, 1.96 * sqrt(spread * PACKS / (PACKS - 1.0)) / bottom)


func _report_slot() -> void:
	print("\nAutomat: so viel vom Einsatz kommt zurück")
	for setup in SLOTS:
		var packs := _packs[setup[0]]
		var simulation := _slot_train(setup[2])
		var told := SlotOdds.payback(setup[1], SlotSim.EXTRA_FREE_SPINS * UpgradeSim.level_of(simulation, &"tickets"), (simulation.get_module(&"slot") as SlotSim).pressure_full(simulation))
		_print_rate(setup[0], _ratio(packs, 0, 1), told)
		var paid := 0.0
		var biggest := 0.0
		for pack in packs:
			paid += pack[1]
			biggest = maxf(biggest, pack[5])
		print("    Gewinn bei %.1f %% der Drehs, mindestens der Einsatz bei %.1f %%, Freispiele alle %.0f Drehs, größter Gewinn %s-fach" % [
			_ratio(packs, 2, 1).x * 100.0, _ratio(packs, 3, 1).x * 100.0, 1.0 / _ratio(packs, 4, 1).x, _thousands(roundi(biggest))])


func _slot_train(level: int) -> Simulation:
	var simulation := ModuleRegistry.create_simulation(1)
	var upgrades: UpgradeSim = simulation.get_module(&"upgrades")
	for id: StringName in [&"pressure", &"tickets"]:
		upgrades.levels[id] = mini(level, UpgradeSim.ALL[id]["levels"])
	return simulation


## Dreht wie der Spieler, über Befehle. Gezählt werden bezahlte Drehs, Freispiele gehören dazu.
## Hört erst nach einer Freifahrt auf: Da ist der Kessel leer wie am Anfang, nichts bleibt halb.
func _spin(rng: RandomNumberGenerator, rounds: int, lucky: bool, level: int) -> PackedFloat64Array:
	const STAKE := 10
	var simulation := _slot_train(level)
	var slot: SlotSim = simulation.get_module(&"slot")
	slot.rng.seed = rng.seed
	slot.pressure = 0
	var order := {"stake": STAKE}
	var won := 0
	var paid := 0
	var any := 0
	var even := 0
	var rides := 0
	var biggest := 0
	while paid < rounds or slot.free_left > 0 or not slot.last_free:
		slot.hoard = SlotSim.HOARD if lucky else 0
		simulation.buttons = 1000
		simulation.advance_to(slot.ready_usec)
		simulation.submit(&"slot", &"spin", order)
		won += slot.last_payout
		biggest = maxi(biggest, slot.last_payout)
		if not slot.last_free:
			paid += 1
			any += int(slot.last_payout > 0)
			even += int(slot.last_payout >= STAKE)
			rides += int(slot.last_award > 0)
	return [won / float(STAKE), paid, any, even, rides, biggest / float(STAKE)]


func _report_roulette() -> void:
	print("\nKurvenroulette: so viel vom Einsatz kommt zurück")
	for lean in LEANS:
		var where := "Schräglage %.0f %%" % (lean * 100.0)
		var packs := _packs[where]
		var extra := RouletteGame.PULL * lean
		var pull := (1.0 + extra) / (RouletteGame.POCKETS + RouletteGame.SECTOR * extra)
		_print_rate(where + ", glühende Fächer", _ratio(packs, 0, 2), pull * RouletteGame.pays(1))
		_print_rate(where + ", Rot", _ratio(packs, 1, 3), 9.0 / RouletteGame.POCKETS * RouletteGame.pays(RouletteGame.RED) if lean == 0.0 else NAN)


## Je Wurf ein Chip auf jedes glühende Fach und einer auf Rot. Die Fächer glühen jedes Mal woanders.
## Die Null zahlt 18-fach wie jede Zahl.
func _throw(rng: RandomNumberGenerator, rounds: int, lean: float) -> PackedFloat64Array:
	var glowing := 0
	var red := 0
	for i in rounds:
		var sector := rng.randi_range(0, RouletteGame.POCKETS - 1)
		var number := RouletteGame.WHEEL[RouletteGame.draw(rng, sector, lean)]
		for offset in RouletteGame.SECTOR:
			var field := RouletteGame.WHEEL[(sector + offset) % RouletteGame.POCKETS]
			if RouletteGame.covers(field, number):
				glowing += RouletteGame.pays(field)
		if RouletteGame.covers(RouletteGame.RED, number):
			red += RouletteGame.pays(RouletteGame.RED)
	return [glowing, red, rounds * RouletteGame.SECTOR, rounds]


func _report_luggage() -> void:
	var packs := _packs["koffer"]
	var levels := LuggageGame.BIDS.size()
	var totals: Array = packs[0].duplicate()
	for pack in packs.slice(1):
		for i in totals.size():
			totals[i] += pack[i]
	var base: float = LuggageGame.SIZES[0]["base"]
	print("\nKoffer: Gewinn je Auktion in Knöpfen, beim %s (Grundwert %d)" % [LuggageGame.SIZES[0]["name"], base])
	print("  %-30s %s" % ["Hinweise (wie oft)", "".join(LuggageGame.BID_NAMES.map(func(title: String) -> String: return title.lpad(12)))])
	var blind := PackedFloat64Array()
	blind.resize(levels)
	var clever := 0.0
	for weight in LuggageGame.WEIGHTS.size():
		for sound in LuggageGame.SOUNDS.size():
			var at := (weight * LuggageGame.SOUNDS.size() + sound) * (levels + 1)
			var seen := maxf(totals[at + levels], 1.0)
			var line := "  %-30s " % ("%s, %s (%.0f %%)" % [LuggageGame.WEIGHTS[weight], LuggageGame.SOUNDS[sound], 100.0 * seen / _rounds])
			var gains := totals.slice(at, at + levels)
			var best: float = gains.max()
			for level in levels:
				blind[level] += gains[level] / _rounds
				line += (("*" if gains[level] == best else "") + "%+.0f" % (gains[level] / seen)).lpad(12)
			clever += maxf(best, 0.0) / _rounds
			print(line)
	print("  %-30s %s" % ["immer dasselbe Gebot", "".join(Array(blind).map(func(gain: float) -> String: return ("%+.0f" % gain).lpad(12)))])
	print("  Wer nach den Hinweisen bietet (*): %+.0f je Auktion" % clever)


## Für jeden Hinweis und jedes Gebot der Gewinn, dahinter wie oft der Hinweis kam.
func _bid(rng: RandomNumberGenerator, rounds: int) -> PackedFloat64Array:
	var levels := LuggageGame.BIDS.size()
	var sums := PackedFloat64Array()
	sums.resize(LuggageGame.WEIGHTS.size() * LuggageGame.SOUNDS.size() * (levels + 1))
	for i in rounds:
		var inside := LuggageGame.draw_load(rng)
		var weight := LuggageGame.draw_hint(inside, "weights", rng)
		var sound := LuggageGame.draw_hint(inside, "sounds", rng)
		var rival := 0
		for other in LuggageGame.RIVALS:
			rival = maxi(rival, LuggageGame.rival_bid(0, weight, sound, rng))
		var at := (weight * LuggageGame.SOUNDS.size() + sound) * (levels + 1)
		sums[at + levels] += 1.0
		for level in levels:
			var bid := LuggageGame.bid(0, level)
			if bid >= rival:
				sums[at + level] += LuggageGame.value(0, inside) - bid
	return sums


func _report_board() -> void:
	print("\nFür modules/slot/slot_odds.gd, MEASURED:")
	var worst := 0.0
	for lucky: bool in [false, true]:
		var packs := _packs[str(lucky)]
		var values: Array[Vector2] = [_ratio(packs, 0, 3), _ratio(packs, 1, 3), _ratio(packs, 2, 3)]
		for value in values:
			worst = maxf(worst, value.y)
		print("\t%s: {\"any\": %.5f, \"even\": %.5f, \"dry\": %.5f}," % [lucky, values[0].x, values[1].x, values[2].x])
	print("alle Werte ± %.5f" % worst)
	print("\nFREE_SPIN, ausgerechnet:")
	for lucky: bool in [false, true]:
		var averages := range(1, SlotSim.MAX_GLOW + 1).map(func(glowing: int) -> String: return "%.5f" % SlotOdds.free_spin_average(lucky, glowing))
		print("\t%s: [%s]," % [lucky, ", ".join(averages)])


## Nur Bilder ziehen und zählen, ohne Knöpfe, Freispiele und Kessel.
func _look(rng: RandomNumberGenerator, rounds: int, lucky: bool) -> PackedFloat64Array:
	var game := SlotGame.new()
	var any := 0
	var even := 0
	var dry := 0
	for i in rounds:
		var grid := game.draw_grid(rng, lucky)
		var tenths := 0
		for hit in SlotGame.hits(grid):
			tenths += hit[1]
		any += int(tenths > 0)
		even += int(tenths >= 10)
		dry += int(tenths == 0 and grid.count(SlotGame.TICKET) < SlotGame.TICKETS_NEEDED)
	return [any, even, dry, rounds]


func _print_rate(label: String, rate: Vector2, told: float) -> void:
	print("  %-34s %6.2f %% ± %.2f%s" % [label, rate.x * 100.0, rate.y * 100.0, "" if is_nan(told) else "   ausgerechnet %.2f %%" % (told * 100.0)])


static func _thousands(number: int) -> String:
	var text := str(number)
	for at in range(text.length() - 3, 0, -3):
		text = text.insert(at, ".")
	return text
