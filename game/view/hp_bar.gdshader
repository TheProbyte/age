// Billboarded health / progress bar. Per-instance custom data:
// r = fill (0..1), g = 1 for a build-progress bar (gold) instead of health.
shader_type spatial;
render_mode unshaded, depth_test_disabled, cull_disabled, shadows_disabled;

varying vec4 v_custom;

void vertex() {
	v_custom = INSTANCE_CUSTOM;
	float sx = length(MODEL_MATRIX[0].xyz);
	float sy = length(MODEL_MATRIX[1].xyz);
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(
		INV_VIEW_MATRIX[0] * sx,
		INV_VIEW_MATRIX[1] * sy,
		INV_VIEW_MATRIX[2],
		MODEL_MATRIX[3]);
}

void fragment() {
	float fill = v_custom.r;
	vec3 hp = mix(vec3(0.85, 0.18, 0.12), vec3(0.32, 0.82, 0.28), smoothstep(0.25, 0.6, fill));
	vec3 col = v_custom.g > 0.5 ? vec3(0.95, 0.75, 0.25) : hp;
	bool border = UV.x < 0.025 || UV.x > 0.975 || UV.y < 0.2 || UV.y > 0.8;
	ALBEDO = border ? vec3(0.06, 0.05, 0.04) : (UV.x <= fill ? col : vec3(0.12, 0.1, 0.08));
}
