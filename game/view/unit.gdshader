// Stylized unit shader: toon lighting, team colors, rim light, fog of war,
// and procedural limb animation (no skeletons needed).
//
// Per-instance custom data:
//   r = team palette index
//   g = animation phase offset (fractional part) + hit flash 0..7 (integer part)
//   b = state: 0 idle, 1 walking, 2 working (chop/build), 3..4 attacking
//       (3 + time since the last shot, 0..1)
//   a = selected (1), or -1 to ignore the fog (portraits)
//
// Mesh UV.x holds a part id (see MeshKit.P_*); UV.y and UV2.x hold the pivot
// the part rotates around (about the model's X axis).
shader_type spatial;
render_mode diffuse_toon, specular_disabled;

#include "res://view/fog.gdshaderinc"

uniform vec3 team_colors[6];

varying vec3 v_team;
varying float v_sel;
varying float v_flash;
varying vec3 wpos;

vec3 rot_x(vec3 v, float a) {
	float c = cos(a);
	float s = sin(a);
	return vec3(v.x, v.y * c - v.z * s, v.y * s + v.z * c);
}

void vertex() {
	vec4 cd = INSTANCE_CUSTOM;
	v_team = team_colors[clamp(int(cd.r + 0.5), 0, 5)];
	v_sel = cd.a;
	v_flash = floor(cd.g) / 7.0;
	float st = cd.b;
	float walk = (st > 0.5 && st < 1.5) ? 1.0 : 0.0;
	float work = (st > 1.5 && st < 2.5) ? 1.0 : 0.0;
	float atk_t = st >= 2.5 ? clamp(st - 3.0, 0.0, 1.0) : 1.0;
	float recoil = 1.0 - smoothstep(0.0, 0.5, atk_t);
	float seed = fract(cd.g) * 6.2831;
	float ph = TIME * 10.0 + seed;
	int part = int(UV.x + 0.5);
	float ang = 0.0;
	if (part == 1) {
		ang = sin(ph) * 0.65 * walk;
	} else if (part == 2) {
		ang = -sin(ph) * 0.65 * walk;
	} else if (part == 3) {
		ang = -sin(ph) * 0.45 * walk;
	} else if (part == 4) {
		ang = sin(ph) * 0.3 * walk;
		ang += (sin(TIME * 8.0 + seed) * 0.75 - 0.55) * work;
		ang += recoil * 0.6;
	} else if (part == 6) {
		ang = sin(ph * 1.3) * 0.8 * walk;
	} else if (part == 7) {
		ang = -sin(ph * 1.3) * 0.8 * walk;
	} else if (part == 9) {
		ang = -TIME * 7.0 * walk;
	}
	if (ang != 0.0) {
		vec3 pivot = vec3(0.0, UV.y, UV2.x);
		VERTEX = pivot + rot_x(VERTEX - pivot, ang);
		NORMAL = rot_x(NORMAL, ang);
	}
	if (part == 10) {
		VERTEX.z -= recoil * 0.18;
	}
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	// Vertex alpha 0 marks team-colored regions of the mesh.
	// Vertex alpha 0.5 marks glowing Aether parts (not team-colored).
	float glow_part = step(abs(COLOR.a - 0.5), 0.05);
	vec3 base = mix(v_team, COLOR.rgb, max(COLOR.a, glow_part));
	float f = v_sel < -0.5 ? 1.0 : fog_at(wpos.xz);
	if (v_sel > -0.5) {
		base *= cloud_shade(wpos.xz, TIME);
	}
	base = ink_edges(base, NORMAL, VIEW);
	base = apply_fog(base, f);
	ALBEDO = base;
	ROUGHNESS = 1.0;
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	EMISSION = base * rim * 0.3 + base * max(v_sel, 0.0) * 0.35 + vec3(1.0, 0.95, 0.85) * v_flash * 0.9
		+ COLOR.rgb * glow_part * (1.1 + 0.35 * sin(TIME * 4.0 + wpos.x));
}
