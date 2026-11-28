// Shared material for terrain, scenery and buildings: vertex-colored toon
// shading, softly darkened by the fog of war.
shader_type spatial;
render_mode diffuse_toon, specular_disabled;

#include "res://view/fog.gdshaderinc"

instance uniform float glow = 0.0;

varying vec3 wpos;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float f = fog_at(wpos.xz);
	vec3 col = apply_fog(COLOR.rgb, f);
	ALBEDO = col;
	ROUGHNESS = 1.0;
	EMISSION = col * glow;
}
