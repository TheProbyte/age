// Selection marker over a unit: a brass chevron pointing down at it, always
// facing the camera and bobbing a little. Instance colour tints it.
shader_type spatial;
render_mode unshaded, depth_test_disabled, cull_disabled, shadows_disabled;

varying vec4 v_col;

void vertex() {
	v_col = COLOR;
	float s = length(MODEL_MATRIX[0].xyz);
	vec4 origin = MODEL_MATRIX[3];
	origin.y += sin(TIME * 4.0 + origin.x * 1.7 + origin.z) * 0.06;
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0] * s, INV_VIEW_MATRIX[1] * s, INV_VIEW_MATRIX[2], origin);
}

float seg(vec2 p, vec2 a, vec2 b) {
	vec2 pa = p - a;
	vec2 ba = b - a;
	float h = clamp(dot(pa, ba) / dot(ba, ba), 0.0, 1.0);
	return length(pa - ba * h);
}

void fragment() {
	vec2 p = UV;
	float d = min(seg(p, vec2(0.14, 0.26), vec2(0.5, 0.7)), seg(p, vec2(0.86, 0.26), vec2(0.5, 0.7))) - 0.12;
	if (d > 0.06) {
		discard;
	}
	vec3 hi = mix(v_col.rgb, vec3(1.0, 0.97, 0.85), 0.3);
	vec3 col = mix(hi, v_col.rgb * vec3(0.78, 0.6, 0.35), smoothstep(0.2, 0.75, p.y));
	ALBEDO = d < 0.0 ? col : vec3(0.08, 0.05, 0.03);
	ALPHA = 1.0;
}
