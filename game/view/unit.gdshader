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

const float KNEE = 0.21;

void vertex() {
	vec4 cd = INSTANCE_CUSTOM;
	v_team = team_colors[clamp(int(cd.r + 0.5), 0, 5)];
	v_sel = cd.a;
	v_flash = floor(cd.g) / 7.0;
	float st = cd.b;
	// Animation class baked into the mesh (see MeshKit.ANIM_CLASS).
	int cls = int(UV2.y + 0.5);
	bool rider = cls == 2 || cls == 3;
	bool melee = cls == 1 || cls == 3;
	float walk = (st > 0.5 && st < 1.995) ? 1.0 : 0.0;
	float speedf = walk * clamp(st - 1.0, 0.0, 1.0);
	float work = (st > 1.995 && st < 2.995) ? 1.0 : 0.0;
	float fight = st >= 2.995 ? 1.0 : 0.0;
	float atk_t = clamp(st - 3.0, 0.0, 1.0);
	float shot = fight * (1.0 - smoothstep(0.0, 0.3, atk_t));
	float idle = st < 0.5 ? 1.0 : 0.0;
	float seed = fract(cd.g) * 6.2831;
	// Stride tempo and size follow the unit's speed, so feet don't slide.
	float freq = mix(8.5, 13.5, speedf);
	float ph = TIME * freq + seed;
	float amp = mix(0.5, 0.85, speedf);
	int part = int(UV.x + 0.5);
	vec3 pivot = vec3(0.0, UV.y, UV2.x);
	float ang = 0.0;
	float knee = 0.0;
	if (part == 1 || part == 11) {
		ang = sin(ph) * amp * walk;
		knee = max(0.0, -cos(ph)) * 1.1 * amp * walk;
	} else if (part == 2 || part == 12) {
		ang = -sin(ph) * amp * walk;
		knee = max(0.0, cos(ph)) * 1.1 * amp * walk;
	} else if (part == 3 || part == 4) {
		bool right = part == 4;
		float swing = right ? sin(ph) * 0.3 : -sin(ph) * 0.45;
		ang = swing * walk * (rider ? 0.3 : 1.0);
		ang += sin(TIME * 1.7 + seed + (right ? 0.0 : 1.3)) * 0.05 * idle;
		if (right) {
			ang += (sin(TIME * 8.0 + seed) * 0.75 - 0.55) * work;
		} else {
			ang += (sin(TIME * 8.0 + seed) * 0.4 - 0.5) * work;
		}
		if (fight > 0.5) {
			if (melee) {
				// Guard high, wind up, strike down, recover.
				float wind = smoothstep(0.0, 0.08, atk_t);
				float strike = smoothstep(0.08, 0.22, atk_t);
				float recover = smoothstep(0.3, 1.0, atk_t);
				float a = mix(-1.9, -2.6, wind);
				a = mix(a, -0.35, strike);
				a = mix(a, -1.9, recover);
				ang = right ? a : -0.5 + 0.2 * strike;
			} else {
				// Shoulder the weapon and aim; kick back on each shot.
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
	if (part == 11 || part == 12) {
		// Bend at the knee first, then swing the whole leg from the hip.
		vec3 kp = vec3(0.0, KNEE, 0.0);
		VERTEX = kp + rot_x(VERTEX - kp, knee);
		NORMAL = rot_x(NORMAL, knee);
	}
	if (ang != 0.0) {
		VERTEX = pivot + rot_x(VERTEX - pivot, ang);
		NORMAL = rot_x(NORMAL, ang);
	}
	if (part == 10) {
		VERTEX.z -= (1.0 - smoothstep(0.0, 0.5, atk_t)) * fight * 0.18;
	}
	// Whole-body motion: a step bob for walkers, a rocking gallop for
	// mounts and animals, gentle breathing when idle.
	if (cls == 4) {
		VERTEX.y += abs(sin(ph * 0.5)) * 0.015 * walk;
	} else if (rider || cls == 5) {
		float rock = sin(ph * 1.15) * 0.07 * walk;
		vec3 c = vec3(0.0, 0.6, 0.0);
		VERTEX = c + rot_x(VERTEX - c, rock);
		NORMAL = rot_x(NORMAL, rock);
		VERTEX.y += abs(sin(ph * 1.15)) * 0.06 * walk;
	} else {
		VERTEX.y += abs(sin(ph)) * mix(0.03, 0.06, speedf) * walk;
		// Lean into the run.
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
