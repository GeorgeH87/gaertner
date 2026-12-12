shader_type spatial;
render_mode cull_disabled, diffuse_lambert, specular_disabled;
// Grashalme im Wind (MultiMesh). COLOR = Farbe pro Büschel.
uniform sampler2D noise : filter_linear_mipmap, repeat_enable;
uniform vec3 base_col : source_color = vec3(0.22, 0.45, 0.16);
varying float h;
varying vec3 tint;
void vertex() {
	vec3 wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	h = clamp(VERTEX.y / 0.3, 0.0, 1.0);
	float gust = textureLod(noise, wp.xz * 0.04 + vec2(TIME * 0.05, TIME * 0.02), 0.0).r;
	float w = sin(TIME * 2.0 + wp.x * 0.8 + wp.z * 0.6) * 0.35 + (gust - 0.5) * 1.6;
	VERTEX.x += w * h * h * 0.12;
	VERTEX.z += w * h * h * 0.05;
	NORMAL = vec3(0.0, 1.0, 0.0);
	tint = COLOR.rgb;
}
void fragment() {
	ALBEDO = mix(base_col, tint, h);
	ROUGHNESS = 0.9;
}
