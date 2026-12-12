shader_type spatial;
// Holzmaserung (mode 0) oder Dachziegel (mode 1) in Weltkoordinaten
uniform sampler2D noise : filter_linear_mipmap, repeat_enable;
uniform vec3 albedo : source_color = vec3(0.55, 0.36, 0.2);
uniform int mode = 0;
varying vec3 wp;
varying vec3 lp;
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; lp = VERTEX; }
void fragment() {
	vec3 col = albedo;
	if (mode == 0) {
		float g = texture(noise, vec2(wp.x * 0.4 + wp.z * 0.4, wp.y * 6.0)).r;
		float g2 = texture(noise, vec2(wp.y * 0.4, (wp.x + wp.z) * 6.0)).r;
		col *= mix(0.8, 1.12, mix(g, g2, 0.5));
		ROUGHNESS = 0.85;
	} else {
		float row = fract(wp.y * 5.0);
		float col_off = fract((wp.x + wp.z) * 3.0 + floor(wp.y * 5.0) * 0.5);
		float line = smoothstep(0.0, 0.12, row) * smoothstep(0.0, 0.08, col_off) * smoothstep(1.0, 0.92, col_off);
		float n = texture(noise, wp.xz * 2.0).r;
		col *= mix(0.72, 1.0, line) * mix(0.9, 1.08, n);
		ROUGHNESS = 0.7;
	}
	ALBEDO = col;
}
