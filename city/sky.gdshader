shader_type sky;
uniform sampler2D picture : source_color, filter_linear, repeat_enable;
uniform vec3 haze : source_color = vec3(0.74, 0.71, 0.61);

void sky() {
	float up = clamp(asin(clamp(EYEDIR.y, -1.0, 1.0)) / 1.5708, 0.0, 0.99);
	vec2 at = vec2(atan(EYEDIR.x, -EYEDIR.z) / 6.28318, 1.0 - pow(up, 0.8));
	vec3 clouds = textureLod(picture, vec2(at.x, clamp(at.y, 0.004, 0.994)), 0.0).rgb;
	COLOR = mix(haze, clouds, smoothstep(0.0, 0.13, up));
}
