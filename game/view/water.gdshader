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
	// Rivers (green) carry their ripples downstream.
	float flow = clamp(COLOR.g, 0.0, 1.0);
	vec2 q = wpos.xz - vec2(0.0, t * 1.3) * flow;
	float w1 = sin(q.x * 1.7 + t * 1.2 * (1.0 - flow)) * sin(q.y * 1.3 - t * 0.9);
	float w2 = sin((q.x + q.y) * 2.9 + t * 1.8);
	vec3 col = mix(shallow, deep, clamp(COLOR.r, 0.0, 1.0));
	col *= 0.94 + 0.06 * w1;
	float spark = smoothstep(0.78, 0.98, w1 * 0.6 + w2 * 0.4) * (1.0 - ice * 0.7);
	col += vec3(0.9, 0.95, 1.0) * spark * 0.35;
	// Current: short broken streaks drifting downstream, busier in the shallows.
	float streak = smoothstep(0.9, 1.0, sin(q.y * 4.0 + sin(q.x * 2.3 + q.y * 0.7) * 1.6));
	streak *= smoothstep(0.45, 0.8, ifx_noise(q * vec2(1.6, 0.7)));
	float shallows = 1.0 - smoothstep(0.15, 0.6, COLOR.r);
	col += vec3(0.85, 0.93, 1.0) * streak * flow * (0.1 + 0.25 * shallows);
	// Foam line where the water meets the shore.
	col = mix(col, vec3(0.92, 0.96, 0.98), smoothstep(0.35, 0.0, COLOR.r) * (0.55 + 0.2 * w2));
	col = mix(col, vec3(0.84, 0.92, 0.97), ice * 0.65);
	float f = fog_at(wpos.xz);
	col *= cloud_shade(wpos.xz, TIME);
	ALBEDO = apply_fog(col, f);
	// Shallows (shores and fords) let the bed show through.
	ALPHA = mix(mix(0.55, 0.86, smoothstep(0.1, 0.7, COLOR.r)), 0.95, ice);
	ROUGHNESS = 0.3;
}
