// Lakes and rivers: animated toon water with sparkles, wind ripples, waves
// lapping at the shore and rain rings, darkened by the fog of war. Vertex
// color red = depth (0 at the shore, 1 in open water), green = river current.
shader_type spatial;
render_mode diffuse_toon, specular_disabled, cull_disabled, depth_draw_opaque;

#include "res://view/fog.gdshaderinc"

uniform vec3 deep : source_color = vec3(0.2, 0.47, 0.66);
uniform vec3 shallow : source_color = vec3(0.47, 0.78, 0.82);
uniform float ice = 0.0;
// Wind ruffles open water; rain dots it with spreading rings (both 0..1).
uniform float wind = 0.5;
uniform float rain = 0.0;

varying vec3 wpos;
varying float v_cloud; // cloud shadow, per vertex (clouds are large)

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_cloud = cloud_shade(wpos.xz, TIME);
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
	// Wind ripples: fine crests running downwind, stronger in a breeze.
	float nz = ifx_noise(wpos.xz * 0.9 + vec2(t * 0.07, -t * 0.05));
	float rip = sin(q.x * 5.0 + q.y * 3.2 - t * (2.0 + wind * 2.5) + nz * 5.0);
	// Only in scattered cat's-paws where a gust touches the water.
	float paws = smoothstep(0.62, 0.85, ifx_noise(q * 1.9 + vec2(t * 0.25, t * 0.11)));
	col += vec3(0.85, 0.92, 1.0) * smoothstep(0.9, 1.0, rip) * paws * (0.05 + 0.12 * wind) * (1.0 - ice)
		* smoothstep(0.2, 0.6, COLOR.r);
	// Waves lap at the shore: foam crests roll in toward the bank and fade.
	float shore = 1.0 - smoothstep(0.05, 0.55, COLOR.r);
	float band = fract(COLOR.r * 2.4 + t * 0.2 + nz * 0.5);
	float lap = smoothstep(0.78, 0.92, band) * (1.0 - smoothstep(0.92, 1.0, band));
	float foam_edge = smoothstep(0.3 + 0.07 * sin(t * 1.1 + nz * 5.0), 0.0, COLOR.r);
	float foam = max(foam_edge * (0.55 + 0.2 * w2), lap * shore * smoothstep(0.25, 0.65, nz + 0.15) * 0.7);
	col = mix(col, vec3(0.92, 0.96, 0.98), foam * (1.0 - ice));
	// Rain: each cell gets a drop now and then, its ring spreading and fading.
	if (rain > 0.0 && ice < 0.5) {
		vec2 g = wpos.xz * 2.2;
		vec2 cc = floor(g);
		float h1 = fract(sin(dot(cc, vec2(12.9898, 78.233))) * 43758.5453);
		float h2 = fract(sin(dot(cc, vec2(39.346, 11.135))) * 24634.6345);
		float life = fract(TIME * (0.7 + h1 * 0.6) + h2);
		vec2 ctr = cc + vec2(0.35 + h1 * 0.3, 0.35 + h2 * 0.3);
		float d = abs(length(g - ctr) - life * 0.33);
		float rings = smoothstep(0.05, 0.0, d) * (1.0 - life);
		col += vec3(0.85, 0.92, 1.0) * rings * rain * 0.4;
	}
	col = mix(col, vec3(0.84, 0.92, 0.97), ice * 0.65);
	float f = fog_at(wpos.xz);
	col *= v_cloud;
	ALBEDO = apply_fog(col, f);
	// Shallows (shores and fords) let the bed show through.
	ALPHA = mix(mix(0.55, 0.86, smoothstep(0.1, 0.7, COLOR.r)), 0.95, ice);
	ROUGHNESS = 0.3;
}
