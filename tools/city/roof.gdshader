shader_type spatial;
global uniform float wetness;
uniform sampler2D flat_roof : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D tiles : source_color, filter_linear_mipmap_anisotropic, repeat_enable;

void fragment() {
	vec2 at = vec2(UV.x, -UV.y);
	ALBEDO = mix(texture(flat_roof, at).rgb, texture(tiles, at).rgb, step(0.002, COLOR.a)) * COLOR.rgb * mix(1.0, 0.65, wetness);
	ROUGHNESS = mix(0.9, 0.45, wetness);
	SPECULAR = 0.3;
}
