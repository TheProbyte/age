// Stylized unit shader: toon lighting, team color from per-instance custom
// data (rgb = team color, a = selected), and a soft rim light.
shader_type spatial;
render_mode diffuse_toon, specular_disabled;

varying vec4 v_custom;

void vertex() {
	v_custom = INSTANCE_CUSTOM;
}

void fragment() {
	// Vertex alpha 0 marks team-colored regions of the mesh.
	vec3 base = mix(v_custom.rgb, COLOR.rgb, COLOR.a);
	ALBEDO = base;
	ROUGHNESS = 1.0;
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	// Selected units get a soft warm lift; the ground ring does the rest.
	EMISSION = base * rim * 0.3 + base * v_custom.a * 0.35;
}
