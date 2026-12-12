shader_type spatial;
render_mode diffuse_lambert, specular_disabled;
// Boden mit Farbflecken aus Rauschen (Wiese oder Erde), in Weltkoordinaten
uniform sampler2D noise : filter_linear_mipmap, repeat_enable;
uniform vec3 c1 : source_color = vec3(0.36, 0.62, 0.24);
uniform vec3 c2 : source_color = vec3(0.50, 0.74, 0.30);
uniform vec3 c3 : source_color = vec3(0.30, 0.52, 0.20);
uniform float scale = 0.06;
uniform float furrows = 0.0;
varying vec3 wp;
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	float n = texture(noise, wp.xz * scale).r;
	float m = texture(noise, wp.xz * scale * 6.0 + 0.37).r;
	vec3 col = mix(c1, c2, smoothstep(0.3, 0.75, n));
	col = mix(col, c3, smoothstep(0.5, 0.85, m) * 0.6);
	if (furrows > 0.0) {
		float f = abs(sin(wp.z * 3.14159 * 4.0));
		col *= mix(0.78, 1.05, smoothstep(0.0, 0.6, f));
	}
	ALBEDO = col;
	ROUGHNESS = 0.95;
}
