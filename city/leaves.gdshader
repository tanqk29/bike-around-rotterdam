shader_type spatial;
render_mode cull_disabled;
// Tufts of leaves. The low sun shines through them.
global uniform float rain;
global uniform float wetness;
uniform sampler2D picture : source_color, filter_linear_mipmap;

void vertex() {
	float gust = sin(TIME * 1.3 + MODEL_MATRIX[3].x * 0.2 + MODEL_MATRIX[3].z * 0.13 + VERTEX.y * 0.5);
	VERTEX.x += gust * mix(0.03, 0.07, rain) * max(VERTEX.y - 2.5, 0.0);
}

void fragment() {
	vec4 c = texture(picture, UV);
	ALBEDO = c.rgb * COLOR.rgb;
	ALPHA = c.a;
	ALPHA_SCISSOR_THRESHOLD = 0.4;
	NORMAL = normalize(mix(NORMAL, (VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz, 0.4));
	BACKLIGHT = c.rgb * COLOR.rgb * 0.7;
	ROUGHNESS = mix(0.75, 0.42, wetness); // Rain makes leaves shine.
	SPECULAR = 0.35;
}
