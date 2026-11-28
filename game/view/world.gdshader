// Shared material for terrain, scenery and buildings: vertex-colored toon
// shading, darkened by the fog of war.
shader_type spatial;
render_mode diffuse_toon, specular_disabled;

global uniform sampler2D fog_tex : filter_linear, repeat_disable;
global uniform vec2 fog_size;
instance uniform float glow = 0.0;

varying vec3 wpos;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float f = texture(fog_tex, wpos.xz / fog_size).r;
	float k = mix(0.2, 1.0, f);
	ALBEDO = COLOR.rgb * k;
	ROUGHNESS = 1.0;
	EMISSION = COLOR.rgb * glow * k;
}
