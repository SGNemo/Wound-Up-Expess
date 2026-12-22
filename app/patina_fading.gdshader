shader_type spatial;
// Vorderwand und Dach des Waggons, die beim Hineinzoomen verschwinden.
#define FADING
uniform float fade : hint_range(0.0, 1.0) = 0.0;
#include "res://app/patina.gdshaderinc"
