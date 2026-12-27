shader_type spatial;
// The stone edge between a road and the pavement, and the gutter next to it.
// UV.x = metres along the street, UV.y = metres from the outer edge towards the road.
global uniform float wetness;
uniform sampler2D picture : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D bumps : filter_linear_mipmap, repeat_enable;
uniform float stone = 0.15; // How wide the kerb stones are. The rest is gutter.
varying vec2 place;

void vertex() {
	place = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
}

float dice(float p) { return fract(sin(p * 127.1) * 43758.5); }

void fragment() {
	float soft = fwidth(UV.x) + 0.0005;
	float each = UV.x / 0.95;
	float joint = smoothstep(0.012 + soft, 0.01, (0.5 - abs(fract(each) - 0.5)) * 0.95); // 1 between two stones.
	float gutter = smoothstep(stone - 0.004, stone + 0.004, UV.y);
	float face = smoothstep(stone - 0.035, stone - 0.012, UV.y) * (1.0 - gutter); // The side that faces the road.
	float grime = texture(bumps, place / 1.7).r * 0.6 + texture(bumps, place / 0.37).r * 0.4;
	vec3 grain = vec3(dot(texture(picture, place / 1.3).rgb, vec3(0.33))) * vec3(1.03, 1.0, 0.95);
	vec3 rock = grain * mix(4.0, 5.6, dice(floor(each))) * mix(0.75, 1.15, grime);
	rock *= 1.0 - 0.6 * joint;
	rock *= mix(1.0, 0.42, face);
	vec3 dirt = mix(vec3(0.05, 0.045, 0.038), grain * 0.9, smoothstep(0.35, 0.75, grime));
	dirt = mix(dirt, vec3(0.12, 0.085, 0.03), smoothstep(0.66, 0.74, texture(bumps, place / 0.21 + 0.4).r) * 0.7); // Bits of leaves.
	dirt *= mix(0.45, 1.0, smoothstep(stone, stone + 0.05, UV.y)); // Shade of the kerb.
	ALBEDO = mix(rock, dirt, gutter) * mix(1.0, 0.55, wetness);
	ROUGHNESS = mix(0.9, mix(0.5, 0.2, gutter * smoothstep(0.6, 0.4, grime)), wetness);
	SPECULAR = 0.4;
	// A rounded edge: it catches the light on top.
	vec2 across = vec2(dFdx(UV.y), dFdy(UV.y));
	vec3 way = normalize(dFdx(VERTEX) * across.x + dFdy(VERTEX) * across.y + 0.000001);
	float round_edge = smoothstep(stone - 0.07, stone - 0.012, UV.y) * (1.0 - gutter);
	NORMAL = normalize(NORMAL + way * round_edge * 0.9);
}
