shader_type spatial;
// The river: two slowly sliding pictures and a sheen of sky at a low angle.
uniform sampler2D picture : source_color, filter_linear_mipmap, repeat_enable;
uniform vec3 sky : source_color = vec3(0.32, 0.37, 0.36);
varying vec2 place;

void vertex() {
	place = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
}

void fragment() {
	float usual = textureLod(picture, vec2(0.5), 9.0).g;
	float a = texture(picture, place / 23.0 + TIME * vec2(0.012, 0.004)).g / usual;
	float b = texture(picture, place / 9.0 - TIME * vec2(0.009, 0.013)).g / usual;
	float ripple = smoothstep(1.75, 2.35, a + b);
	vec3 up = normalize(VIEW_MATRIX * vec4((a - 1.0) * 0.35, 1.0, (b - 1.0) * 0.35, 0.0)).xyz;
	NORMAL = up;
	float low_angle = pow(1.0 - clamp(dot(up, VIEW), 0.0, 1.0), 3.0);
	ALBEDO = mix(texture(picture, place / 40.0).rgb * mix(0.4, 1.1, ripple), sky, low_angle * mix(0.25, 0.75, ripple));
	ROUGHNESS = 0.4;
	SPECULAR = 0.3;
}
