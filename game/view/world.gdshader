// Shared material for terrain, scenery and buildings: vertex-colored toon
// shading, softly darkened by the fog of war.
shader_type spatial;
render_mode diffuse_toon, specular_disabled;

#include "res://view/fog.gdshaderinc"

instance uniform float glow = 0.0;
instance uniform float ground = 0.0;

varying vec3 wpos;

uniform float sway = 0.0;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	if (sway > 0.0) {
		float k = max(VERTEX.y - 0.3, 0.0) * sway;
		VERTEX.x += sin(TIME * 1.3 + wpos.x * 0.37 + wpos.z * 0.21) * k;
		VERTEX.z += sin(TIME * 1.1 + wpos.z * 0.33) * k * 0.6;
	}
}

void fragment() {
	float f = fog_at(wpos.xz);
	vec3 base = COLOR.rgb;
	if (ground > 0.0) {
		// Painterly variation so open grass isn't a flat color.
		base *= 1.0 + (ifx_noise(wpos.xz * 1.7) - 0.5) * 0.09 + (ifx_noise(wpos.xz * 6.0) - 0.5) * 0.06;
	}
	base *= cloud_shade(wpos.xz, TIME);
	base = ink_edges(base, NORMAL, VIEW);
	vec3 col = apply_fog(base, f);
	ALBEDO = col;
	ROUGHNESS = 1.0;
	// Vertex alpha 0.5 marks glowing Aether parts.
	float glow_part = step(abs(COLOR.a - 0.5), 0.05);
	EMISSION = col * glow + COLOR.rgb * glow_part * f * (1.0 + 0.35 * sin(TIME * 3.0 + wpos.x));
}
