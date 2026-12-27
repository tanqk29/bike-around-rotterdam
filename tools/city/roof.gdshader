shader_type spatial;
global uniform float wetness;
uniform sampler2D flat_roof : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D bumps : filter_linear_mipmap, repeat_enable;
uniform sampler2D tiles : source_color, filter_linear_mipmap_anisotropic, repeat_enable;

void fragment() {
	vec2 at = vec2(UV.x, -UV.y);
	float flat_part = 1.0 - step(0.002, COLOR.a);
	float puddle = flat_part * wetness * smoothstep(0.5, 0.36, texture(bumps, at / 5.0).r * 0.7 + texture(bumps, at / 1.3).r * 0.3);
	ALBEDO = mix(texture(flat_roof, at).rgb, texture(tiles, at).rgb, step(0.002, COLOR.a)) * COLOR.rgb * mix(1.0, 0.65, wetness) * (1.0 - 0.4 * puddle);
	ROUGHNESS = mix(mix(0.9, 0.5, wetness), 0.08, puddle);
	SPECULAR = 0.3;
}
