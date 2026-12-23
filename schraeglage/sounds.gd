extends Node
## Was in der Schräglage wie klingt. Die Klänge rechnet tools/sounds.py aus, abgespielt werden sie
## von Sound, mit der Lautstärke aus dem Spiel. Die Fahrt nennt nur, was passiert (world.gd).

## Ereignis: Klänge (einer davon wird gezogen), Lautstärke, Tonhöhe
const HEARD: Dictionary[StringName, Array] = {
	&"chip": [[&"scrap"], -13.0, 1.0],
	&"tick": [[&"knock"], -13.0, 1.0],
	&"throw": [[&"swish"], -9.0, 1.0],
	&"win": [[&"swell"], -4.0, 1.0],
	&"jackpot": [[&"swell_big"], -3.0, 1.0],
	&"lose": [[&"swallow_1", &"swallow_2", &"swallow_3"], -5.0, 1.0],
	&"till": [[&"bolt"], -7.0, 0.9],
	&"thud": [[&"hammer"], -9.0, 1.0],
	&"glass": [[&"glass_1", &"glass_2", &"glass_3"], -10.0, 1.0],
	&"glass_clink": [[&"knock"], -10.0, 1.5],
	&"ouch": [[&"grunt_1", &"grunt_2", &"grunt_3"], -8.0, 1.0],
	&"fox": [[&"snarl"], -6.0, 1.0],
	&"whistle": [[&"whistle"], -9.0, 1.0],
	&"sneeze": [[&"sneeze"], -4.0, 1.0],
	&"splash": [[&"splash"], -5.0, 1.0],
	&"fire": [[&"flare"], -4.0, 1.0],
	&"piano": [[&"piano_crash"], -7.0, 1.0],
	&"lever": [[&"slot_pull"], -8.0, 1.0],
}


func play(what: StringName, loud := 0.0, pitch := 1.0) -> void:
	if HEARD.has(what):
		var heard: Array = HEARD[what]
		Sound.play(heard[0].pick_random(), heard[1] + loud, clampf(heard[2] * pitch, 0.5, 2.0))


## Was dauernd klingt, in jedem Bild: Rollen im Takt des Tempos, Walzen, Klavier und Feuer.
func hold(values: Dictionary[StringName, float], fires: int) -> void:
	var pace := values[&"speed"]
	var fast := smoothstep(0.9, 1.5, pace)
	Sound.keep(&"rail_slow", _part(-19.0, sqrt(1.0 - fast) * smoothstep(0.05, 0.5, pace)), clampf(0.7 + pace * 0.35, 0.7, 1.1))
	Sound.keep(&"rail_quick", _part(-19.0, sqrt(fast)), clampf(0.6 + pace * 0.25, 0.8, 1.2))
	Sound.keep(&"chuff", _part(-24.0, smoothstep(0.05, 0.5, pace)), clampf(0.6 + pace * 0.4, 0.7, 1.5))
	if values[&"reels"] > 0.0:
		Sound.keep(&"reels", -13.0)
	if values[&"piano"] > 0.0:
		Sound.keep(&"ball", _part(-9.0, smoothstep(0.3, 4.0, absf(values[&"piano_v"]))), 0.7)
	if fires > 0:
		Sound.keep(&"fire", -15.0 + minf(fires, 5.0) * 1.5)


func _part(db: float, share: float) -> float:
	return db + linear_to_db(share + 0.0001)
