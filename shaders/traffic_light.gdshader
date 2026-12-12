shader_type spatial;
render_mode cull_back;
#include "res://shaders/include/retro.gdshaderinc"
// Lampes des feux tricolores (voir TrafficSignals) : la couleur du sommet dit
// quelle lampe (rouge, orange, verte). Par instance (MultiMesh) :
// INSTANCE_CUSTOM.x = décalage du cycle du carrefour, .y = groupe (2 = en panne,
// orange clignotant).

uniform float signal_time = 0.0;
uniform float green_time = 12.0;
uniform float amber_time = 3.0;
uniform float half_cycle = 16.0;

varying flat vec2 v_signal;

void vertex() {
	v_signal = INSTANCE_CUSTOM.xy;
	RETRO_VERTEX
}

void fragment() {
	vec3 c = COLOR.rgb;
	// 0 : rouge, 1 : orange, 2 : vert (comme TrafficSignals.RED/AMBER/GREEN, dans un autre ordre).
	int lamp = c.g < 0.25 ? 0 : (c.r < 0.5 ? 2 : 1);
	int lit = -1;
	if (v_signal.y > 1.5) {
		lit = fract(signal_time * 0.75) < 0.5 ? 1 : -1;
	} else {
		float t = mod(signal_time + v_signal.x - v_signal.y * half_cycle, half_cycle * 2.0);
		lit = t < green_time ? 2 : (t < green_time + amber_time ? 1 : 0);
	}
	bool on = lit == lamp;
	ALBEDO = c * (on ? 0.7 : 0.1);
	ROUGHNESS = 0.4;
	EMISSION = on ? c * 2.5 : vec3(0.0);
}

#define LIGHT_NO_SPECULAR
#include "res://shaders/include/lighting.gdshaderinc"
