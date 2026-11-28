// Lakes: gently animated toon water with sparkles, darkened by the fog of
// war. Vertex color red = depth (0 at the shore, 1 in open water).
shader_type spatial;
render_mode diffuse_toon, specular_disabled, cull_disabled, depth_draw_opaque;

#include "res://view/fog.gdshaderinc"

uniform vec3 deep : source_color = vec3(0.2, 0.47, 0.66);
uniform vec3 shallow : source_color = vec3(0.47, 0.78, 0.82);
uniform float ice = 0.0;

varying vec3 wpos;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float t = TIME * (1.0 - ice * 0.85);
	float w1 = sin(wpos.x * 1.7 + t * 1.2) * sin(wpos.z * 1.3 - t * 0.9);
	float w2 = sin((wpos.x + wpos.z) * 2.9 + t * 1.8);
	vec3 col = mix(shallow, deep, clamp(COLOR.r, 0.0, 1.0));
	col *= 0.94 + 0.06 * w1;
	float spark = smoothstep(0.78, 0.98, w1 * 0.6 + w2 * 0.4) * (1.0 - ice * 0.7);
	col += vec3(0.9, 0.95, 1.0) * spark * 0.35;
	// Foam line where the water meets the shore.
	col = mix(col, vec3(0.92, 0.96, 0.98), smoothstep(0.35, 0.0, COLOR.r) * (0.55 + 0.2 * w2));
	col = mix(col, vec3(0.84, 0.92, 0.97), ice * 0.65);
	float f = fog_at(wpos.xz);
	col *= cloud_shade(wpos.xz, TIME);
	ALBEDO = apply_fog(col, f);
	ALPHA = mix(0.82, 0.95, ice);
	ROUGHNESS = 0.3;
}
