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
varying float v_cloud; // cloud shadow, per vertex (clouds are large)

vec3 rot_x(vec3 v, float a) {
	float c = cos(a);
	float s = sin(a);
	return vec3(v.x, v.y * c - v.z * s, v.y * s + v.z * c);
}

vec3 rot_y(vec3 v, float a) {
	float c = cos(a);
	float s = sin(a);
	return vec3(v.x * c + v.z * s, v.y, -v.x * s + v.z * c);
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
	float x0 = VERTEX.x;
	if (tool > 0 && float(tool) != active_tool) {
		VERTEX = vec3(0.0); // a tool that isn't in use
	}
	if (vmask > 0 && ((vmask >> variant) & 1) == 0) {
		VERTEX = vec3(0.0); // a hat, hairstyle or garment of another look
	}
	vec3 v_rest = VERTEX;
	vec3 n_rest = NORMAL;
	// 6 = rigged animal, 7/8 = rider (ranged/melee) on a rigged horse,
	// 9 = field gun with a crew of two.
	bool rig = cls >= 6 && cls <= 8;
	bool rider = cls == 2 || cls == 3 || cls == 7 || cls == 8;
	bool crewed = cls == 9;
	int part = int(UV.x + 0.5);
	bool crew = crewed && (part == 15 || part == 1 || part == 2 || part == 3 || part == 4 || part == 11 || part == 12);
	bool crew_a = x0 > 0.0; // the rammer (right of the gun); the gunner is on the left
	float walk = (st > 0.5 && st < 1.995) ? 1.0 : 0.0;
	float speedf = walk * clamp(st - 1.0, 0.0, 1.0);
	float work = (st > 1.995 && st < 2.995) ? 1.0 : 0.0;
	int job = int((st - 2.0) * 10.0 + 0.5) * int(work);
	float wp = fract(cd.g); // work-cycle phase, driven by the CPU
	// Fighting: 3..4 a shot and its reload (3 + the share of the reload
	// done; 3.99 holds the aim), 4..5 a blow in melee (4.99 on guard).
	float fight = st >= 2.995 ? 1.0 : 0.0;
	bool hand = st >= 3.995;
	float atk_t = hand ? clamp(st - 4.0, 0.0, 1.0) : clamp(st - 3.0, 0.0, 1.0);
	float shot = (fight > 0.5 && !hand) ? 1.0 - smoothstep(0.0, 0.06, atk_t) : 0.0;
	// Soldiers' "tool": 8 = bow, 9 = charging cavalry.
	bool bow = active_tool > 7.5 && active_tool < 8.5;
	bool charging = active_tool > 8.5;
	float idle = st < 0.5 ? 1.0 : 0.0;
	float seed = fract(cd.g) * 6.2831;
	float freq = mix(8.5, 13.5, speedf);
	float ph = TIME * freq + seed;
	float amp = mix(0.5, 0.85, speedf);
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
	// Arms: swing with the stride, sway at rest, or follow the job.
	float ar = sin(ph) * 0.3 * walk * (rider ? 0.3 : 1.0) + sin(TIME * 1.7 + seed) * 0.05 * idle;
	float al = -sin(ph) * 0.45 * walk * (rider ? 0.3 : 1.0) + sin(TIME * 1.7 + seed + 1.3) * 0.05 * idle;
	if (job > 0) {
		ar = jr;
		al = jl;
	} else if (work > 0.5) {
		ar += sin(TIME * 8.0 + seed) * 0.75 - 0.55;
		al += sin(TIME * 8.0 + seed) * 0.4 - 0.5;
	}
	float load = 0.0;   // the musket stood upright in front for loading
	float yaw_l = 0.0;  // left arm reaching across to steady it
	float lunge = 0.0;  // a thrust: arms and weapon drive forward
	float legs_step = walk;
	float recoil = 0.0;
	if (charging) {
		ar = -1.75; // sabre or lance levelled at the gallop
	}
	if (fight > 0.5 && crewed) {
		// The gun leaps back, the crew run it up again, the rammer sponges
		// and rams, and the gunner crouches with the linstock to fire.
		float c = atk_t;
		recoil = hand ? 0.0 : smoothstep(0.0, 0.02, c) * (1.0 - smoothstep(0.06, 0.36, c));
		if (crew) {
			float push = hand ? 0.0 : smoothstep(0.08, 0.14, c) * (1.0 - smoothstep(0.34, 0.42, c));
			float rm = hand ? 0.0 : smoothstep(0.42, 0.48, c) * (1.0 - smoothstep(0.7, 0.76, c));
			float ready = hand ? 1.0 : smoothstep(0.76, 0.86, c);
			float flinch = shot;
			float pump = 0.5 + 0.5 * sin(c * 6.2831 * 7.0);
			legs_step = max(walk, push);
			if (crew_a) {
				ar = mix(mix(-0.25, -1.4, push), -1.35 - 0.4 * pump, rm);
				al = mix(mix(-0.2, -1.35, push), -1.25 - 0.4 * pump, rm);
				waist = 0.35 * push + 0.2 * rm - 0.18 * flinch;
			} else {
				ar = mix(mix(-0.2, -1.4, push), -1.0, ready);
				al = mix(mix(-0.15, -1.35, push), -0.35, ready);
				waist = 0.35 * push + 0.3 * ready - 0.18 * flinch;
				drop = 0.09 * ready;
			}
		}
	} else if (fight > 0.5 && cls != 4 && cls != 6) {
		float c = atk_t;
		if (hand && cls == 0) {
			// Bayonet or pike: draw back, then thrust and recover.
			float draw = smoothstep(0.0, 0.12, c) * (1.0 - smoothstep(0.12, 0.2, c));
			float thrust = smoothstep(0.12, 0.2, c) * (1.0 - smoothstep(0.32, 0.8, c));
			ar = -1.35 + 0.08 * thrust;
			al = -1.15 + 0.08 * thrust;
			lunge = 0.2 * thrust - 0.07 * draw;
			waist = 0.24 * thrust;
		} else if (hand) {
			// Sabres and tools: wind up, cut down, recover.
			float wind = smoothstep(0.0, 0.08, c);
			float strike = smoothstep(0.08, 0.22, c);
			float recover = smoothstep(0.3, 1.0, c);
			float a = mix(-1.9, -2.6, wind);
			a = mix(a, -0.35, strike);
			ar = mix(a, -1.9, recover);
			al = -0.5 + 0.2 * strike;
		} else if (bow) {
			// Bow: lower it, reach back to the quiver, nock, draw and aim.
			float low = smoothstep(0.06, 0.16, c) * (1.0 - smoothstep(0.7, 0.84, c));
			float back = smoothstep(0.16, 0.28, c) * (1.0 - smoothstep(0.38, 0.5, c));
			float nk = smoothstep(0.45, 0.55, c) * (1.0 - smoothstep(0.66, 0.8, c));
			ar = mix(-1.3 - 0.25 * shot, -0.55, low);
			al = mix(mix(mix(-1.1 - 0.4 * shot, -0.5, low), 2.4, back), -0.9, nk);
		} else {
			// Musket: the kick, then stand it upright, ram the charge home,
			// and bring it back up to the aim.
			load = smoothstep(0.06, 0.16, c) * (1.0 - smoothstep(0.74, 0.88, c));
			float ram = smoothstep(0.22, 0.28, c) * (1.0 - smoothstep(0.62, 0.68, c));
			float pump = 0.5 + 0.5 * sin(c * 6.2831 * 8.0);
			float aim_r = -1.3 - 0.3 * shot;
			ar = mix(aim_r, mix(-0.65, -2.35 - 0.35 * pump, ram), load);
			al = mix(-1.1 - 0.2 * shot, -0.85, load);
			yaw_l = 0.55 * load;
			waist = rider ? 0.0 : 0.12 * load;
			lunge = -0.04 * shot;
		}
	}
	// The musket rides in the right hand except while it's being loaded.
	float gun_a = (load > 0.0) ? mix(-1.3 - 0.3 * shot, -0.45, load) : ar;
	if (part == 1 || part == 11) {
		ang = sin(ph) * amp * legs_step;
		knee = max(0.0, -cos(ph)) * 1.1 * amp * legs_step;
		if (job == 4) { ang = -1.3; knee = 1.5; }
	} else if (part == 2 || part == 12) {
		ang = -sin(ph) * amp * legs_step;
		knee = max(0.0, cos(ph)) * 1.1 * amp * legs_step;
		if (job == 4) { ang = 0.25; knee = 1.9; }
	} else if (part == 3) {
		ang = al;
	} else if (part == 4) {
		ang = ar;
	} else if (part == 13) {
		ang = gun_a;
	} else if (part == 6) {
		ang = sin(ph * 1.15) * 0.8 * walk;
	} else if (part == 7) {
		ang = -sin(ph * 1.15) * 0.8 * walk;
	} else if (part == 9) {
		ang = -TIME * 7.0 * walk + recoil * 1.1;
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
		vec3 kp = vec3(0.0, KNEE, pivot.z);
		VERTEX = kp + rot_x(VERTEX - kp, knee);
		NORMAL = rot_x(NORMAL, knee);
	}
	if (ang != 0.0) {
		VERTEX = pivot + rot_x(VERTEX - pivot, ang);
		NORMAL = rot_x(NORMAL, ang);
	}
	if (part == 3 && yaw_l != 0.0) {
		vec3 sp = vec3(-0.172, pivot.y, pivot.z);
		VERTEX = sp + rot_y(VERTEX - sp, yaw_l);
		NORMAL = rot_y(NORMAL, yaw_l);
	}
	if (part == 13 && load > 0.0) {
		// Stood upright in front of the body for loading.
		float k = smoothstep(0.15, 0.85, load);
		VERTEX = mix(VERTEX, v_rest + vec3(-0.1, -0.1, 0.2), k);
		NORMAL = normalize(mix(NORMAL, n_rest, k));
	}
	if (part == 3 || part == 4 || part == 13) {
		VERTEX.z += lunge;
	}
	// Bend forward at the waist (Golden Frontier bodies only).
	// Arms (and what they hold) always go with the upper body.
	bool upper = part == 3 || part == 4 || part == 13 || part == 15 || (!crewed && y0 > HIP2 - 0.02);
	if (gf && waist != 0.0 && part != 1 && part != 2 && part != 11 && part != 12 && upper) {
		vec3 hp = vec3(0.0, HIP2, pivot.z);
		VERTEX = hp + rot_x(VERTEX - hp, -waist);
		NORMAL = rot_x(NORMAL, -waist);
	}
	if (!crewed || (crew && !crew_a)) {
		VERTEX.y -= drop;
	}
	if (part == 10) {
		// The barrel slides back in its cradle as it fires.
		VERTEX.z -= shot * (crewed ? 0.08 : 0.18);
	}
	if (crewed && !crew) {
		VERTEX.z -= 0.32 * recoil;
	}
	if (cls == 4 || (crewed && !crew)) {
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
		VERTEX.z += lunge * 0.35;
	}
	VERTEX.y *= 1.0 + 0.012 * sin(TIME * 2.1 + seed) * idle;
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_cloud = cloud_shade(wpos.xz, TIME);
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
		base *= v_cloud;
	}
	base = ink_edges(base, NORMAL, VIEW);
	base = apply_fog(base, f);
	ALBEDO = base;
	ROUGHNESS = 1.0;
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	EMISSION = base * rim * 0.3 + base * max(v_sel, 0.0) * 0.35 + vec3(1.0, 0.95, 0.85) * v_flash * 0.9
		+ COLOR.rgb * glow_part * (1.1 + 0.35 * sin(TIME * 4.0 + wpos.x));
}
