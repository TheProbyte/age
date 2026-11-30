// Falling rain, snow or windblown seed-down around the camera. One MultiMesh;
// each instance's custom data holds four random numbers. Drops are laid out
// in world space and wrapped into a box around the camera's focus, so they
// stay put on screen while the view pans.
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, blend_mix;

uniform vec3 focus;
uniform float span = 40.0;    // width and depth of the box (meters)
uniform float height = 16.0;
uniform float amount = 0.0;   // share of the drops falling (0..1)
uniform float fall = 9.0;     // meters per second
uniform vec2 drift = vec2(1.5, 0.4); // the wind's push (meters per second)
uniform float flutter = 0.0;  // snowflakes and down sway as they fall
uniform vec4 tint : source_color = vec4(0.75, 0.8, 0.9, 0.35);

void vertex() {
	vec4 r = INSTANCE_CUSTOM;
	if (r.w > amount) {
		VERTEX = vec3(0.0);
	} else {
		float spd = fall * (0.75 + 0.5 * r.y);
		float life = height / spd;
		float ph = fract(r.z + TIME / life); // 0 at the top, 1 at the ground
		vec3 p = vec3(r.x * span, height * (1.0 - ph), fract(r.y * 7.13 + r.x * 3.7) * span);
		p.xz += drift * ph * life;
		p.x += sin(TIME * 1.7 + r.z * 40.0) * flutter;
		p.z += cos(TIME * 1.3 + r.x * 40.0) * flutter;
		p.x = focus.x + mod(p.x - focus.x + span * 0.5, span) - span * 0.5;
		p.z = focus.z + mod(p.z - focus.z + span * 0.5, span) - span * 0.5;
		p.y += focus.y;
		vec3 v = VERTEX;
		v.xz += drift / max(spd, 0.1) * v.y; // streaks lean with the wind
		VERTEX = p + v;
	}
}

void fragment() {
	ALBEDO = tint.rgb;
	ALPHA = tint.a;
}
