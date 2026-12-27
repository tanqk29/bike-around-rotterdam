shader_type spatial;
uniform sampler2D flat_roof : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D tiles : source_color, filter_linear_mipmap_anisotropic, repeat_enable;

void fragment() {
	vec2 at = vec2(UV.x, -UV.y);
	ALBEDO = mix(texture(flat_roof, at).rgb, texture(tiles, at).rgb, step(0.002, COLOR.a)) * COLOR.rgb;
	ROUGHNESS = 0.9;
	SPECULAR = 0.2;
}
