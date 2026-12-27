shader_type spatial;
// The river: a dark mirror with two layers of slowly sliding ripples.
global uniform float rain;
uniform sampler2D bumps : filter_linear_mipmap, repeat_enable;
uniform vec3 deep : source_color = vec3(0.07, 0.12, 0.16);
varying vec2 place;

void vertex() {
	place = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
}

vec2 slope(vec2 at) {
	float here = texture(bumps, at).r;
	return vec2(texture(bumps, at + vec2(0.006, 0.0)).r - here, texture(bumps, at + vec2(0.0, 0.006)).r - here);
}

void fragment() {
	float distance_away = length(VERTEX);
	vec2 push = slope(place / 19.0 + TIME * vec2(0.012, 0.004)) + slope(place / 6.0 - TIME * vec2(0.02, 0.03)) * 0.7;
	push *= mix(1.0, 1.8, rain) * mix(1.5, 0.35, smoothstep(10.0, 250.0, distance_away));
	NORMAL = normalize((VIEW_MATRIX * vec4(push.x, 1.0, push.y, 0.0)).xyz);
	ALBEDO = deep;
	ROUGHNESS = mix(0.08, 0.26, smoothstep(10.0, 300.0, distance_away));
	SPECULAR = 0.6;
}
