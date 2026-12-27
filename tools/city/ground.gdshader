shader_type spatial;
// Streets and pavements. The picture is laid over the world, so everything lines up.
uniform sampler2D picture : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float metres = 4.0;
uniform vec3 tint : source_color = vec3(1.0);
varying vec2 place;

void vertex() {
	place = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
}

void fragment() {
	vec3 near = texture(picture, place / metres).rgb;
	float blotches = texture(picture, place / 61.0).g / max(textureLod(picture, vec2(0.5), 9.0).g, 0.05);
	ALBEDO = near * tint * mix(1.0, blotches, 0.45);
	ROUGHNESS = 0.92;
	SPECULAR = 0.2;
}
