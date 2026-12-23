extends RefCounted
## Was die Mannschaft zwischen zwei Etappen dazunimmt. Jedes gibt es einmal.

enum { SHOES, BASKET, SANDBAGS, SILLS, LOADED, FARE, BELL, BRAKE, BUCKETS, MAGNET, TIPS, WALTZ }

const ALL: Array[Dictionary] = [
	{"title": "Nagelschuhe", "text": "Ihr rutscht erst in viel schärferen Kurven aus."},
	{"title": "Großer Korb", "text": "Jeder trägt doppelt so viele Chips."},
	{"title": "Sandsäcke", "text": "Der Waggon kippt ein Fünftel weniger."},
	{"title": "Hohe Schwellen", "text": "Chips prallen an den Türen meistens ab."},
	{"title": "Gezinkte Kugel", "text": "Sie rollt viel williger mit der Kurve."},
	{"title": "Fahrkarten", "text": "Jeder Halt bringt doppeltes Fahrgeld."},
	{"title": "Fuchsglocke", "text": "Diebe schleichen nur noch halb so schnell."},
	{"title": "Bremsklotz", "text": "Das Klavier rollt erst in den schlimmsten Kurven."},
	{"title": "Nasse Säcke", "text": "Feuer breitet sich kaum noch aus."},
	{"title": "Magnethandschuhe", "text": "Chips springen euch aus zwei Schritten zu."},
	{"title": "Gute Tropfen", "text": "Durstige Gäste zahlen dreimal so viel Trinkgeld."},
	{"title": "Tanzmusik", "text": "Rollt das Klavier, steigt die Laune."},
]


static func has(mask: int, perk: int) -> bool:
	return mask & (1 << perk) != 0


static func offer(mask: int, random: RandomNumberGenerator, leg: int) -> Array[int]:
	var free: Array[int] = []
	for i in ALL.size():
		if not has(mask, i) and not (leg < 2 and i in [BRAKE, WALTZ, BUCKETS]):
			free.append(i)
	var chosen: Array[int] = []
	while chosen.size() < 3 and not free.is_empty():
		chosen.append(free.pop_at(random.randi() % free.size()))
	return chosen
