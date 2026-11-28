// Fog of war sampling shared by the world shaders. The fog texture has one
// texel per tile. It's sampled with smoothstep-weighted bilinear filtering
// and a small blur, so fog edges are soft and round instead of blocky.
global uniform sampler2D fog_tex : filter_nearest, repeat_disable;
global uniform vec2 fog_size;

float fog_texel(ivec2 p) {
	ivec2 sz = textureSize(fog_tex, 0);
	return texelFetch(fog_tex, clamp(p, ivec2(0), sz - ivec2(1)), 0).r;
}

float fog_smooth(vec2 xz) {
	vec2 p = xz - 0.5;
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	ivec2 ii = ivec2(i);
	float a = fog_texel(ii);
	float b = fog_texel(ii + ivec2(1, 0));
	float c = fog_texel(ii + ivec2(0, 1));
	float d = fog_texel(ii + ivec2(1, 1));
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

// 0 = unexplored, ~0.46 = explored but out of sight, 1 = visible.
float fog_at(vec2 xz) {
	if (textureSize(fog_tex, 0).x < 4) {
		return 1.0;
	}
	float s = fog_smooth(xz + vec2(0.45, 0.45)) + fog_smooth(xz - vec2(0.45, 0.45))
		+ fog_smooth(xz + vec2(0.45, -0.45)) + fog_smooth(xz + vec2(-0.45, 0.45));
	return smoothstep(0.08, 0.98, s * 0.25);
}

// Fogged areas fade to a cool, desaturated dusk instead of flat black.
vec3 apply_fog(vec3 col, float f) {
	float lum = dot(col, vec3(0.3, 0.55, 0.15));
	vec3 dusk = mix(vec3(lum), col, 0.35) * vec3(0.42, 0.46, 0.6);
	vec3 dark = vec3(0.05, 0.06, 0.09) + col * 0.05;
	vec3 fogged = mix(dark, dusk, smoothstep(0.0, 0.5, f));
	return mix(fogged, col, smoothstep(0.45, 1.0, f));
}

// --- Drifting cloud shadows and small-scale ground variation -----------------
global uniform float cloud_amt;
global uniform float ink_amt;

// Inked edges: darkens faces seen almost edge-on (silhouettes).
vec3 ink_edges(vec3 col, vec3 n, vec3 v) {
	if (ink_amt <= 0.0) {
		return col;
	}
	float facing = clamp(dot(n, v), 0.0, 1.0);
	return col * (1.0 - ink_amt * (1.0 - smoothstep(0.1, 0.42, facing)) * 0.8);
}

float ifx_hash(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float ifx_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = ifx_hash(i);
	float b = ifx_hash(i + vec2(1.0, 0.0));
	float c = ifx_hash(i + vec2(0.0, 1.0));
	float d = ifx_hash(i + vec2(1.0, 1.0));
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

// 1.0 in sunlight, a little darker under a passing cloud.
float cloud_shade(vec2 xz, float t) {
	if (cloud_amt <= 0.0) {
		return 1.0;
	}
	vec2 p = xz * 0.035 + t * vec2(0.018, 0.007);
	float n = ifx_noise(p) * 0.65 + ifx_noise(p * 2.3 + 7.1) * 0.35;
	return 1.0 - cloud_amt * 0.2 * smoothstep(0.5, 0.72, n);
}
