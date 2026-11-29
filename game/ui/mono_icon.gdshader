// Renders icon art as a two-tone engraving: dark bronze to pale gold, by
// brightness. Keeps the alpha of the original strokes.
shader_type canvas_item;

uniform vec4 lo : source_color = vec4(0.47, 0.36, 0.17, 1.0);
uniform vec4 hi : source_color = vec4(0.96, 0.86, 0.6, 1.0);

void fragment() {
	float l = dot(COLOR.rgb, vec3(0.3, 0.59, 0.11));
	COLOR = vec4(mix(lo.rgb, hi.rgb, smoothstep(0.12, 0.8, l)), COLOR.a);
}
