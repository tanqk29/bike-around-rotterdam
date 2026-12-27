shader_type spatial;
render_mode cull_disabled;
// Twigs with leaves. The low sun shines through them.
global uniform float rain;
global uniform float wetness;
uniform sampler2D picture : source_color, filter_linear_mipmap_anisotropic, repeat_disable;

void vertex() {
	float gust = sin(TIME * 1.3 + MODEL_MATRIX[3].x * 0.2 + MODEL_MATRIX[3].z * 0.13 + VERTEX.y * 0.5);
	float flutter = sin(TIME * 5.0 + VERTEX.x * 9.0 + VERTEX.z * 7.0) * UV.y;
	VERTEX.x += gust * mix(0.02, 0.05, rain) * max(VERTEX.y - 2.5, 0.0) + flutter * mix(0.006, 0.02, rain);
}

void fragment() {
	vec4 c = texture(picture, UV);
	ALBEDO = c.rgb * COLOR.rgb * mix(0.9, 0.7, wetness);
	// Far away the leaves melt together. Without this they would disappear.
	ALPHA = c.a * (1.0 + textureQueryLod(picture, UV).x * 0.22);
	ALPHA_SCISSOR_THRESHOLD = 0.45;
	if (!FRONT_FACING) NORMAL = -NORMAL; // Godot turns the light around on the back. The whole crown must stay one ball.
	NORMAL = normalize(mix(NORMAL, (VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz, 0.3));
	BACKLIGHT = c.rgb * COLOR.rgb * 0.75;
	ROUGHNESS = mix(0.75, 0.42, wetness); // Rain makes leaves shine.
	SPECULAR = 0.3;
}
