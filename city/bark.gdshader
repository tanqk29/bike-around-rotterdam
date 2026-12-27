shader_type spatial;
// Bark: a photo that runs up the trunk, with some green on the wet side.
global uniform float wetness;
uniform sampler2D picture : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D picture_n : filter_linear_mipmap, repeat_enable; // Slopes, and height in blue.
uniform sampler2D bumps : filter_linear_mipmap, repeat_enable;

void fragment() {
	vec2 at = UV * vec2(2.0, 1.0);
	vec3 shape = texture(picture_n, at).rgb;
	float moss = smoothstep(0.52, 0.8, texture(bumps, UV * 1.3 + 0.4).r) * 0.4;
	vec3 color = texture(picture, at).rgb * mix(0.55, 1.1, shape.b);
	ALBEDO = mix(color, color * vec3(0.75, 1.0, 0.4), moss) * mix(1.0, 0.6, wetness);
	ROUGHNESS = mix(0.95, 0.6, wetness);
	SPECULAR = 0.3;
	vec2 push = shape.xy * 2.0 - 1.0;
	NORMAL = normalize(NORMAL + normalize(dFdx(VERTEX)) * sign(dFdx(UV.x)) * push.x + normalize(dFdy(VERTEX)) * push.y * 0.6);
}
