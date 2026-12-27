shader_type spatial;
global uniform float wetness;
uniform sampler2D flat_roof : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D bumps : filter_linear_mipmap, repeat_enable;
uniform sampler2D tiles_n : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D tiles : source_color, filter_linear_mipmap_anisotropic, repeat_enable;

void fragment() {
	vec2 at = vec2(UV.x, -UV.y);
	float flat_part = 1.0 - step(0.002, COLOR.a);
	float puddle = flat_part * wetness * smoothstep(0.5, 0.36, texture(bumps, at / 5.0).r * 0.7 + texture(bumps, at / 1.3).r * 0.3);
	ALBEDO = mix(texture(flat_roof, at).rgb, texture(tiles, at).rgb, step(0.002, COLOR.a)) * COLOR.rgb * mix(1.0, 0.65, wetness) * (1.0 - 0.4 * puddle);
	ROUGHNESS = mix(mix(0.9, 0.5, wetness), 0.08, puddle);
	SPECULAR = 0.3;
	// Which way is sideways and up on this roof? The tiles need it to catch the light.
	vec3 px = dFdx(VERTEX);
	vec3 py = dFdy(VERTEX);
	vec2 ux = dFdx(at);
	vec2 uy = dFdy(at);
	float turn = sign(ux.x * uy.y - uy.x * ux.y);
	vec2 slope = (texture(tiles_n, at).xy - 0.5) * 1.6 * step(0.002, COLOR.a);
	NORMAL = normalize(NORMAL + normalize((px * uy.y - py * ux.y) * turn + 0.000001) * slope.x + normalize((py * ux.x - px * uy.x) * turn + 0.000001) * slope.y);
}
