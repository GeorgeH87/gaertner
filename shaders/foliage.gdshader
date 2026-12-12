shader_type spatial;
// Laub: leichtes Wiegen im Wind und gesprenkelte Farbe
uniform sampler2D noise : filter_linear_mipmap, repeat_enable;
uniform vec3 albedo : source_color = vec3(0.24, 0.6, 0.3);
varying vec3 wp;
void vertex() {
	vec3 w = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	float s = sin(TIME * 1.3 + w.x * 0.9 + w.z * 0.7);
	VERTEX.x += s * 0.03 * max(VERTEX.y + 0.5, 0.0);
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}
void fragment() {
	float n = texture(noise, wp.xz * 0.9 + wp.y * 0.6).r;
	ALBEDO = albedo * mix(0.78, 1.15, n);
	ROUGHNESS = 0.8;
}
