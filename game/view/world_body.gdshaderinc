// Body of the world shader (included by world.gdshader).
#include "res://view/fog.gdshaderinc"

instance uniform float glow = 0.0;
instance uniform float ground = 0.0;

varying vec3 wpos;
varying vec3 v_wn;
// Cloud shadow, worked out per vertex: clouds are tens of meters across, so
// it looks the same as per pixel at a fraction of the cost.
varying float v_cloud;

uniform float sway = 0.0;
// How hard the wind blows (flags, trees, crops), 0..1; set per biome and
// weather through MapView.set_wind.
uniform float wind = 0.5;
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
	// Flags (part 30) fly out from their pole and ripple; banners (31) sway
	// below their rod. The pole's x and the hoist's y ride in the UVs.
	int wpart = int(UV.x + 0.5);
	if (wpart == 30 || wpart == 31) {
		vec3 wp0 = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
		bool flag = wpart == 30;
		float d = flag ? max(VERTEX.x - UV2.x, 0.0) : max(UV.y - VERTEX.y, 0.0);
		float ph = TIME * (flag ? 5.5 : 2.3) - d * (flag ? 9.0 : 5.0) + wp0.x * 0.7 + wp0.z * 0.5;
		float k = d * (flag ? 0.26 : 0.16) * (0.6 + wind);
		VERTEX.z += sin(ph) * k;
		if (flag) {
			VERTEX.y += sin(ph * 0.7 + 1.3) * k * 0.25 - d * 0.04 * (1.2 - wind);
		}
	}
	if (VERTEX.y > cut_y) {
		// Keep a sliver of the original order so flattened faces never z-fight.
		VERTEX.y = cut_y + (VERTEX.y - cut_y) * 0.015;
		v_cap = 1.0;
	}
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_cloud = cloud_shade(wpos.xz, TIME);
	v_wn = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	if (sway > 0.0) {
		// Trees and crops lean with the wind and bend in passing gusts that
		// roll across the map.
		float k = max(VERTEX.y - 0.3, 0.0) * sway * (0.7 + wind * 0.9);
		float gust = 0.55 + 0.45 * sin(TIME * 0.6 - wpos.x * 0.11 - wpos.z * 0.07);
		VERTEX.x += (sin(TIME * 1.3 + wpos.x * 0.37 + wpos.z * 0.21) * 0.8 + gust * wind * 0.9) * k;
		VERTEX.z += (sin(TIME * 1.1 + wpos.z * 0.33) * 0.6 + gust * wind * 0.4) * k;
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
	base *= v_cloud;
	base = ink_edges(base, NORMAL, VIEW);
	vec3 col = apply_fog(base, f);
	ALBEDO = col;
	ROUGHNESS = 1.0;
	// Vertex alpha 0.5 marks glowing Aether parts.
	float glow_part = step(abs(COLOR.a - 0.5), 0.05);
	EMISSION = col * glow + COLOR.rgb * glow_part * f * (1.0 + 0.35 * sin(TIME * 3.0 + wpos.x));
}
