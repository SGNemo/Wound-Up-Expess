class_name Patina
extends RefCounted
## Die gemeinsamen Materialien. Weil sich alles wenige Materialien teilt, bleibt es bei
## wenigen Zeichenaufrufen, und ein einziger Wert macht aus der Rostlaube den Luxuszug.

const SURFACES := preload("res://app/textures/skin.webp")
const BUMPS := preload("res://app/textures/skin_normal.webp")

## Zug außen, die Teile davon, die ausblenden (je Waggon), Innenraum, das Haus,
## Figuren im Zug, Figuren im Haus.
enum Use { TRAIN, SHELL, SHELL_BACK, INSIDE, HOUSE, FIGURE, FIGURE_HOUSE }

## Innenraum und Haus haben getrennte Lampen, sonst rechnet jede Fläche mit allen.
const INSIDE_LAYER := 2

const CHIPS := preload("res://app/textures/chips.webp")
const TILES: Array[float] = [0.55, 0.55, 0.55, 0.3, 0.3, 0.3, 0.3]
const UNITS: Array[float] = [1.0, 1.0, 1.0, 1.5, 1.0, 1.5, 1.0]

static var wear := 1.0  ## 1 = Bruchbude, 0 = Luxuszug
static var _materials: Array[ShaderMaterial] = []


static func material(use: Use) -> ShaderMaterial:
	if _materials.is_empty():
		for i in Use.size():
			var made := ShaderMaterial.new()
			made.shader = preload("res://app/patina.gdshader")
			if i in [Use.SHELL, Use.SHELL_BACK]:
				made.shader = preload("res://app/patina_fading.gdshader")
			elif i in [Use.FIGURE, Use.FIGURE_HOUSE]:
				made.shader = preload("res://app/patina_figure.gdshader")
			made.set_shader_parameter("surfaces", SURFACES)
			made.set_shader_parameter("bumps", BUMPS)
			made.set_shader_parameter("tiles", TILES[i])
			made.set_shader_parameter("chips", CHIPS)
			made.set_shader_parameter("unit", UNITS[i])
			_materials.append(made)
	return _materials[use]


## 1 = Bruchbude, 0 = Luxuszug. Das Haus bleibt, wie es ist.
static func set_wear(value: float) -> void:
	wear = value
	for use: Use in [Use.TRAIN, Use.SHELL, Use.SHELL_BACK, Use.INSIDE, Use.FIGURE]:
		material(use).set_shader_parameter("wear", value)


static func set_fade(shell: Use, value: float) -> void:
	material(shell).set_shader_parameter("fade", value)


## Unebenheiten im Licht. Im kleinen Fenster sieht man sie nicht, also werden sie gespart.
static func set_relief(value: float) -> void:
	for use: Use in Use.values():
		material(use).set_shader_parameter("relief", value)
