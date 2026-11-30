// Stylized unit shader: toon lighting, team colors, rim light, fog of war,
// and procedural limb animation (no skeletons needed).
//
// Per-instance custom data:
//   r = team palette index + 8 x look (Settlers: which body, hat and clothing
//       colors, 0..63; see BeastKit / MeshKit2.villager)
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
#include "res://view/beast_rig.gdshaderinc"

uniform vec3 team_colors[6];
// Clothing dyes for Settlers: vertex alpha 0.25 takes garment_a (coats,
// bodices), 0.75 takes garment_b (trousers, skirts, scarves), scaled by the
// vertex color's red channel (its shade).
uniform vec3 garment_a[8];
uniform vec3 garment_b[8];

varying vec3 v_team;
varying vec3 v_gar_a;
varying vec3 v_gar_b;
varying float v_sel;
varying float v_flash;
varying vec3 wpos;

vec3 rot_x(vec3 v, float a) {
	float c = cos(a);
	float s = sin(a);
	return vec3(v.x, v.y * c - v.z * s, v.y * s + v.z * c);
}

const float KNEE = 0.21;
const float HIP2 = 0.44; // hip height of the Golden Frontier body

// One tool stroke over a work cycle p (0..1): ease up to the wind-up, snap
// down to the strike at ~0.4, then settle back to rest.
float stroke(float p, float rest, float up, float down) {
	float a = mix(rest, up, smoothstep(0.0, 0.35, p));
	a = mix(a, down, smoothstep(0.35, 0.43, p));
	return mix(a, rest, smoothstep(0.5, 1.0, p));
}

float strike_amt(float p) {
	return smoothstep(0.35, 0.43, p) * (1.0 - smoothstep(0.5, 1.0, p));
}

void vertex() {
	vec4 cd = INSTANCE_CUSTOM;
	int packed_r = int(cd.r + 0.5);
	v_team = team_colors[clamp(packed_r % 8, 0, 5)];
	int look = packed_r / 8;
	int variant = look % 8;
	v_gar_a = garment_a[(look / 8) % 8];
	v_gar_b = garment_b[(look * 3 + look / 8) % 8];
	// a = selected + 2 x active tool, or -1 for portraits.
	float active_tool = cd.a < -0.5 ? 1.0 : floor(cd.a * 0.5 + 0.01);
	v_sel = cd.a < -0.5 ? -1.0 : mod(cd.a, 2.0);
	v_flash = floor(cd.g) / 7.0;
	float st = cd.b;
	// UV2.y packs animation class, tool id, model set and the looks a part
	// belongs to (see MeshKit.combine).
	float u2full = UV2.y + 0.5;
	int vmask = int(floor(u2full / 1000.0));
	float u2 = mod(u2full, 1000.0);
	bool gf = u2 >= 100.0;
	float rem = mod(u2, 100.0);
	int tool = int(floor(rem / 10.0));
	int cls = int(mod(rem, 10.0));
	float y0 = VERTEX.y;
	if (tool > 0 && float(tool) != active_tool) {
		VERTEX = vec3(0.0); // a tool that isn't in use
	}
	if (vmask > 0 && ((vmask >> variant) & 1) == 0) {
		VERTEX = vec3(0.0); // a hat, hairstyle or garment of another look
	}
	// 6 = rigged animal, 7/8 = rider (ranged/melee) on a rigged horse.
	bool rig = cls >= 6;
	bool rider = cls == 2 || cls == 3 || cls == 7 || cls == 8;
	bool melee = (cls == 1 || cls == 3 || cls == 8) && active_tool != 4.0;
	float walk = (st > 0.5 && st < 1.995) ? 1.0 : 0.0;
	float speedf = walk * clamp(st - 1.0, 0.0, 1.0);
	float work = (st > 1.995 && st < 2.995) ? 1.0 : 0.0;
	int job = int((st - 2.0) * 10.0 + 0.5) * int(work);
	float wp = fract(cd.g); // work-cycle phase, driven by the CPU
	float fight = st >= 2.995 ? 1.0 : 0.0;
	float atk_t = clamp(st - 3.0, 0.0, 1.0);
	float shot = fight * (1.0 - smoothstep(0.0, 0.3, atk_t));
	float idle = st < 0.5 ? 1.0 : 0.0;
	float seed = fract(cd.g) * 6.2831;
	float freq = mix(8.5, 13.5, speedf);
	float ph = TIME * freq + seed;
	float amp = mix(0.5, 0.85, speedf);
	int part = int(UV.x + 0.5);
	vec3 pivot = vec3(0.0, UV.y, UV2.x);
	float ang = 0.0;
	float knee = 0.0;
	float waist = 0.0;
	float drop = 0.0;
	// Job poses: (right arm, left arm, waist) per job.
	float jr = 0.0;
	float jl = 0.0;
	if (job == 1) { // chop: two-handed diagonal swing
		jr = stroke(wp, -1.0, -2.0, -0.45);
		jl = stroke(wp, -0.9, -1.8, -0.4);
		waist = 0.1 + 0.25 * strike_amt(wp);
	} else if (job == 2) { // mine: overhead pickaxe
		jr = stroke(wp, -1.3, -2.9, -0.3);
		jl = stroke(wp, -1.2, -2.7, -0.3);
		waist = 0.05 + 0.45 * strike_amt(wp);
	} else if (job == 3) { // berries: alternate hands into the bush
		jr = -1.0 + 0.35 * sin(wp * 6.2831);
		jl = -0.95 + 0.35 * sin(wp * 6.2831 + 3.1416);
		waist = 0.3;
	} else if (job == 4) { // butcher: kneel, short knife strokes
		jr = -0.95 + 0.25 * sin(wp * 6.2831);
		jl = -0.6;
		waist = 0.55;
		drop = 0.17;
	} else if (job == 5) { // farm: hoe
		jr = stroke(wp, -0.8, -1.4, -0.2);
		jl = stroke(wp, -0.7, -1.2, -0.15);
		waist = 0.3 + 0.2 * strike_amt(wp);
	} else if (job == 6) { // build: hammer
		jr = stroke(wp, -1.2, -2.0, -0.85);
		jl = -0.9;
		waist = 0.22;
	}
	if (part == 1 || part == 11) {
		ang = sin(ph) * amp * walk;
		knee = max(0.0, -cos(ph)) * 1.1 * amp * walk;
		if (job == 4) { ang = -1.3; knee = 1.5; }
	} else if (part == 2 || part == 12) {
		ang = -sin(ph) * amp * walk;
		knee = max(0.0, cos(ph)) * 1.1 * amp * walk;
		if (job == 4) { ang = 0.25; knee = 1.9; }
	} else if (part == 3 || part == 4) {
		bool right = part == 4;
		float swing = right ? sin(ph) * 0.3 : -sin(ph) * 0.45;
		ang = swing * walk * (rider ? 0.3 : 1.0);
		ang += sin(TIME * 1.7 + seed + (right ? 0.0 : 1.3)) * 0.05 * idle;
		if (job > 0) {
			ang = right ? jr : jl;
		} else if (work > 0.5) {
			ang += (right ? (sin(TIME * 8.0 + seed) * 0.75 - 0.55) : (sin(TIME * 8.0 + seed) * 0.4 - 0.5)) * work;
		}
		if (fight > 0.5) {
			if (melee) {
				float wind = smoothstep(0.0, 0.08, atk_t);
				float strike = smoothstep(0.08, 0.22, atk_t);
				float recover = smoothstep(0.3, 1.0, atk_t);
				float a = mix(-1.9, -2.6, wind);
				a = mix(a, -0.35, strike);
				a = mix(a, -1.9, recover);
				ang = right ? a : -0.5 + 0.2 * strike;
			} else {
				ang = (right ? -1.3 : -1.1) + shot * (right ? 0.4 : 0.3);
			}
		}
	} else if (part == 6) {
		ang = sin(ph * 1.15) * 0.8 * walk;
	} else if (part == 7) {
		ang = -sin(ph * 1.15) * 0.8 * walk;
	} else if (part == 9) {
		ang = -TIME * 7.0 * walk;
	}
	float bgait = 0.0;
	if (rig) {
		// Walk, trot or gallop with speed; animals sniff the ground while
		// idle and lunge to bite.
		bgait = walk * (rider ? mix(1.3, 2.6, speedf) : mix(0.8, 2.6, speedf));
		float bgraze = cls == 6 ? idle * smoothstep(0.55, 0.95, sin(TIME * 0.31 + seed)) * 0.75 : 0.0;
		float bite = smoothstep(0.04, 0.14, atk_t) * (1.0 - smoothstep(0.2, 0.45, atk_t));
		float blunge = cls == 6 ? fight * bite : 0.0;
		beast_part(VERTEX, NORMAL, part, pivot, bgait, bgraze, blunge, seed / 6.2831, TIME);
	}
	if (part == 11 || part == 12) {
		vec3 kp = vec3(0.0, KNEE, 0.0);
		VERTEX = kp + rot_x(VERTEX - kp, knee);
		NORMAL = rot_x(NORMAL, knee);
	}
	if (ang != 0.0) {
		VERTEX = pivot + rot_x(VERTEX - pivot, ang);
		NORMAL = rot_x(NORMAL, ang);
	}
	// Bend forward at the waist (Golden Frontier bodies only).
	// Arms (and what they hold) always go with the upper body.
	if (gf && waist != 0.0 && part != 1 && part != 2 && part != 11 && part != 12 && (part == 3 || part == 4 || y0 > HIP2 - 0.02)) {
		vec3 hp = vec3(0.0, HIP2, 0.0);
		VERTEX = hp + rot_x(VERTEX - hp, -waist);
		NORMAL = rot_x(NORMAL, -waist);
	}
	VERTEX.y -= drop;
	if (part == 10) {
		VERTEX.z -= (1.0 - smoothstep(0.0, 0.5, atk_t)) * fight * 0.18;
	}
	if (cls == 4) {
		VERTEX.y += abs(sin(ph * 0.5)) * 0.015 * walk;
	} else if (rig) {
		beast_body(VERTEX, NORMAL, bgait, seed / 6.2831, TIME);
	} else if (rider || cls == 5) {
		float rock = sin(ph * 1.15) * 0.07 * walk;
		vec3 c = vec3(0.0, 0.6, 0.0);
		VERTEX = c + rot_x(VERTEX - c, rock);
		NORMAL = rot_x(NORMAL, rock);
		VERTEX.y += abs(sin(ph * 1.15)) * 0.06 * walk;
	} else {
		VERTEX.y += abs(sin(ph)) * mix(0.03, 0.06, speedf) * walk;
		float lean = -0.12 * speedf * walk;
		VERTEX = rot_x(VERTEX, lean);
		NORMAL = rot_x(NORMAL, lean);
	}
	VERTEX.y *= 1.0 + 0.012 * sin(TIME * 2.1 + seed) * idle;
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	// Vertex alpha 0 marks team-colored regions of the mesh.
	// Vertex alpha 0.5 marks glowing Aether parts (not team-colored).
	float glow_part = step(abs(COLOR.a - 0.5), 0.05);
	float gar_a = step(abs(COLOR.a - 0.25), 0.05);
	float gar_b = step(abs(COLOR.a - 0.75), 0.05);
	vec3 base = mix(v_team, COLOR.rgb, max(max(COLOR.a, glow_part), max(gar_a, gar_b)));
	base = mix(base, v_gar_a * COLOR.r, gar_a);
	base = mix(base, v_gar_b * COLOR.r, gar_b);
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
