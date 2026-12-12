shader_type spatial;
render_mode cull_disabled;
// Teich: bewegte Wellen, Spiegelung des Himmels über Specular
uniform sampler2D noise : filter_linear_mipmap, repeat_enable;
uniform vec3 deep : source_color = vec3(0.10, 0.38, 0.55);
uniform vec3 shallow : source_color = vec3(0.36, 0.72, 0.82);
varying vec3 wp;
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	float n1 = texture(noise, wp.xz * 0.35 + TIME * vec2(0.03, 0.015)).r;
	float n2 = texture(noise, wp.xz * 0.6 - TIME * vec2(0.02, 0.035)).r;
	float n = (n1 + n2) * 0.5;
	ALBEDO = mix(deep, shallow, smoothstep(0.35, 0.75, n));
	NORMAL_MAP = normalize(vec3(0.5 + (n1 - 0.5) * 0.9, 0.5 + (n2 - 0.5) * 0.9, 1.0));
	ROUGHNESS = 0.05;
	SPECULAR = 0.9;
	ALPHA = 0.9;
}
