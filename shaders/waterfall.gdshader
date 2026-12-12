// Eau douce (J6) : le rideau de la cascade (rayures d'écume qui descendent le
// long de UV.y) et son bassin (rides qui s'écartent du centre, UV.y = rayon).
// Un peu transparente, sans éclairage (bon marché), assombrie la nuit.
shader_type spatial;
render_mode cull_disabled, unshaded, depth_draw_opaque;
#include "res://shaders/include/retro.gdshaderinc"

uniform vec3 water_color : source_color = vec3(0.5, 0.74, 0.86);
uniform vec3 foam_color : source_color = vec3(0.94, 0.97, 1.0);
// Vitesse de l'écume (rideau), ou des rides (bassin).
uniform float flow = 1.6;
// Nombre de rayures sur la largeur, et de bandes le long du courant.
uniform vec2 streaks = vec2(23.0, 3.0);
uniform float opacity = 0.85;
global uniform float night;

void vertex() {
	RETRO_VERTEX
}

void fragment() {
	float lane = sin(UV.x * streaks.x + sin(UV.x * 7.0) * 2.0) * 0.5 + 0.5;
	float moving = fract(UV.y * streaks.y - TIME * flow + lane * 0.6);
	float foam = smoothstep(0.6, 1.0, moving) * (0.35 + 0.65 * lane);
	vec3 col = mix(water_color, foam_color, foam);
	ALBEDO = col * mix(1.0, 0.16, night);
	ALPHA = opacity;
}
