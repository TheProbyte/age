// Stylized unit shader: toon lighting, team color from per-instance custom
// data (rgb = team color, a = selected), and a soft rim light.
shader_type spatial;
render_mode diffuse_toon, specular_disabled;

global uniform sampler2D fog_tex : filter_linear, repeat_disable;
global uniform vec2 fog_size;

varying vec4 v_custom;
varying vec3 wpos;

void vertex() {
	v_custom = INSTANCE_CUSTOM;
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	// Vertex alpha 0 marks team-colored regions of the mesh.
	vec3 base = mix(v_custom.rgb, COLOR.rgb, COLOR.a);
	// Custom alpha < 0 means "ignore fog" (portraits).
	float f = v_custom.a < -0.5 ? 1.0 : texture(fog_tex, wpos.xz / fog_size).r;
	base *= mix(0.2, 1.0, f);
	ALBEDO = base;
	ROUGHNESS = 1.0;
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	// Selected units get a soft warm lift; the ground ring does the rest.
	EMISSION = base * rim * 0.3 + base * max(v_custom.a, 0.0) * 0.35;
}
