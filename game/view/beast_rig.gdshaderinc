// Four-legged (and two-legged) animal rig, shared by the unit shader (wolves,
// bears, guardians, cavalry horses) and the beast shader (game animals).
//
// Mesh parts (see BeastKit): 20 front-left, 21 front-right, 22 hind-left,
// 23 hind-right leg, each rotating about its shoulder or hip (the pivot) with
// the knee or hock bending halfway down; 24 neck and head (pivot at the neck's
// base); 25 tail (pivot at its root). Everything else is the body.
//
// gait: 0 standing, 0..1 walk, 1..2 trot, 2..3 gallop.
// graze: 0..1 head lowered to the ground. lunge: 0..1 a bite or a butt.

vec3 br_rot_x(vec3 v, float a) {
	float c = cos(a);
	float s = sin(a);
	return vec3(v.x, v.y * c - v.z * s, v.y * s + v.z * c);
}

vec3 br_rot_y(vec3 v, float a) {
	float c = cos(a);
	float s = sin(a);
	return vec3(v.x * c + v.z * s, v.y, -v.x * s + v.z * c);
}

// Strides per second and how far a leg swings, per gait.
float br_freq(float gait) {
	return gait < 1.0 ? 1.25 : (gait < 2.0 ? 2.0 : 2.7);
}

float br_cycle(float gait, float seed, float t) {
	return fract(t * br_freq(gait) + seed);
}

// When in the stride cycle each leg moves (0..1): a four-beat walk, a
// diagonal trot, and a bounding gallop (front pair, then hind pair).
float br_leg_offset(int part, float gait) {
	if (gait < 1.0) {
		return part == 20 ? 0.25 : (part == 21 ? 0.75 : (part == 22 ? 0.0 : 0.5));
	}
	if (gait < 2.0) {
		return part == 20 ? 0.0 : (part == 21 ? 0.5 : (part == 22 ? 0.5 : 0.0));
	}
	return part == 20 ? 0.0 : (part == 21 ? 0.12 : (part == 22 ? 0.5 : 0.62));
}

// Moves one limb, the head or the tail.
void beast_part(inout vec3 v, inout vec3 n, int part, vec3 pivot, float gait, float graze, float lunge, float seed, float t) {
	float moving = clamp(gait * 4.0, 0.0, 1.0);
	float cyc = br_cycle(gait, seed, t);
	if (part >= 20 && part <= 23) {
		float amp = (gait < 1.0 ? 0.34 : (gait < 2.0 ? 0.5 : 0.72)) * moving;
		float a = 6.2832 * (cyc + br_leg_offset(part, gait));
		float hip = amp * sin(a);
		// The leg folds while it swings forward, then plants straight.
		float lift = max(0.0, -cos(a)) * moving * (gait < 1.0 ? 0.75 : 1.15);
		bool front = part <= 21;
		float knee_y = pivot.y * 0.5;
		if (v.y < knee_y) {
			vec3 kp = vec3(0.0, knee_y, pivot.z);
			float k = front ? lift : -lift * 0.8;
			v = kp + br_rot_x(v - kp, k);
			n = br_rot_x(n, k);
		}
		v = pivot + br_rot_x(v - pivot, hip);
		n = br_rot_x(n, hip);
	} else if (part == 24) {
		// Head down to graze, a nod with each stride, stretched out at a
		// gallop, a quick thrust to bite or butt.
		float nod = sin(6.2832 * cyc * 2.0) * 0.07 * moving;
		float stretch = gait > 2.0 ? -0.18 : 0.0;
		float ang = graze * 1.05 + nod + stretch + lunge * 0.4;
		v = pivot + br_rot_x(v - pivot, ang);
		n = br_rot_x(n, ang);
		v.z += lunge * 0.12;
	} else if (part == 25) {
		float sw = sin(t * (2.2 + moving * 2.5) + seed * 6.2832) * (0.3 + 0.2 * moving);
		v = pivot + br_rot_y(v - pivot, sw);
		n = br_rot_y(n, sw);
	}
}

// Moves the whole animal with its stride: a bob at the walk and trot, a
// rocking pitch at the gallop.
void beast_body(inout vec3 v, inout vec3 n, float gait, float seed, float t) {
	float moving = clamp(gait * 4.0, 0.0, 1.0);
	float cyc = br_cycle(gait, seed, t);
	if (gait < 2.0) {
		v.y += abs(sin(6.2832 * cyc * 2.0)) * (gait < 1.0 ? 0.018 : 0.035) * moving;
	} else {
		float p = sin(6.2832 * cyc) * 0.08;
		vec3 c = vec3(0.0, 0.5, 0.0);
		v = c + br_rot_x(v - c, p);
		n = br_rot_x(n, p);
		v.y += max(0.0, sin(6.2832 * cyc)) * 0.06;
	}
}
