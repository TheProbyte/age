// Selection for buildings and resources: four brass corner brackets laid on
// the ground around the footprint. Instance colour tints them.
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never, depth_test_disabled;

varying vec4 v_col;
varying float v_size;

void vertex() {
	v_col = COLOR;
	v_size = length(MODEL_MATRIX[0].xyz);
}

void fragment() {
	vec2 p = UV;
	// Line width and arm length in world units, whatever the footprint.
	float w = 0.2 / v_size;
	float arm = min(1.0 / v_size, 0.3);
	float pulse = 0.85 + 0.15 * sin(TIME * 3.0);
	vec2 e = min(p, 1.0 - p); // distance to the nearest edges
	bool near_corner = (e.x < arm && e.y < arm);
	float d = min(e.x, e.y);
	if (!near_corner || d > w + 0.05 / v_size) {
		discard;
	}
	ALBEDO = d < w ? v_col.rgb * pulse : vec3(0.08, 0.05, 0.03);
	ALPHA = 1.0;
}
