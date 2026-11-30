// Body of the world shader (included by world.gdshader).
#include "res://view/fog.gdshaderinc"

instance uniform float glow = 0.0;
instance uniform float ground = 0.0;

varying vec3 wpos;
varying vec3 v_wn;

uniform float sway = 0.0;
// Ground only: steep faces (cliffs, banks, mountain sides) turn to layered rock.
uniform float slope_rock = 0.0;
uniform vec3 rock_a : source_color = vec3(0.55, 0.5, 0.45);
uniform vec3 rock_b : source_color = vec3(0.38, 0.34, 0.3);
// Toward the sun (matches the scene's directional light), for hill shading.
uniform vec3 sun_dir = vec3(-0.287, 0.819, 0.497);
// Buildings under construction: everything above cut_y (local units) is
// pressed down onto it, so the walls rise in place under a timber cap.
instance uniform float cut_y = 100.0;
varying float v_cap;
// Damaged buildings: 0..1 patches of soot and char spread over the walls.
instance uniform float scorch = 0.0;
#ifdef BEAST_RIG
// Game animals (beast.gdshader): x = gait, y = graze, z = lunge, w = seed.
instance uniform vec4 beast = vec4(0.0);
#endif

void vertex() {
#ifdef BEAST_RIG
	beast_part(VERTEX, NORMAL, int(UV.x + 0.5), vec3(0.0, UV.y, UV2.x), beast.x, beast.y, beast.z, beast.w, TIME);
	beast_body(VERTEX, NORMAL, beast.x, beast.w, TIME);
#endif
	v_cap = 0.0;
	if (VERTEX.y > cut_y) {
		// Keep a sliver of the original order so flattened faces never z-fight.
		VERTEX.y = cut_y + (VERTEX.y - cut_y) * 0.015;
		v_cap = 1.0;
	}
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_wn = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	if (sway > 0.0) {
		float k = max(VERTEX.y - 0.3, 0.0) * sway;
		VERTEX.x += sin(TIME * 1.3 + wpos.x * 0.37 + wpos.z * 0.21) * k;
		VERTEX.z += sin(TIME * 1.1 + wpos.z * 0.33) * k * 0.6;
	}
}

void fragment() {
	float f = fog_at(wpos.xz);
	vec3 base = COLOR.rgb;
	base = mix(base, vec3(0.8, 0.64, 0.42), clamp(v_cap, 0.0, 1.0) * 0.85);
	if (scorch > 0.0) {
		float n = ifx_noise(wpos.xz * 2.1 + vec2(wpos.y * 1.7, -wpos.y * 1.3)) * 0.7 + ifx_noise(wpos.xz * 5.3 + wpos.y * 3.1) * 0.3;
		float burn = smoothstep(1.0 - scorch * 0.85, 1.05 - scorch * 0.6, n);
		base = mix(base, base * 0.28 + vec3(0.04, 0.035, 0.03), burn);
	}
	if (ground > 0.0) {
		// Painterly variation so open grass isn't a flat color.
		base *= 1.0 + (ifx_noise(wpos.xz * 1.7) - 0.5) * 0.09 + (ifx_noise(wpos.xz * 6.0) - 0.5) * 0.06;
	}
	if (slope_rock > 0.0) {
		vec3 wn = normalize(v_wn);
		float steep = 1.0 - smoothstep(0.6, 0.8, wn.y);
		if (steep > 0.0) {
			// Horizontal strata, broken up a little so they don't look ruled.
			float band = sin(wpos.y * 11.0 + ifx_noise(wpos.xz * 1.4) * 4.0);
			vec3 rock = mix(rock_b, rock_a, smoothstep(-0.4, 0.6, band));
			rock *= 0.9 + ifx_noise(wpos.xz * 5.0 + wpos.y * 3.0) * 0.2;
			base = mix(base, rock, steep * slope_rock);
		}
		// Hill shading: slopes facing the sun brighten, the far sides darken.
		float hs = dot(wn, normalize(sun_dir)) - normalize(sun_dir).y;
		base *= 1.0 + clamp(hs, -0.7, 0.35) * 0.85 * slope_rock;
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
