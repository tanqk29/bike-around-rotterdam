shader_type spatial;
// Streets and pavements. The picture is laid over the world, so everything lines up.
// Wet ground is darker and shinier. Water fills the joints and low spots first, and
// puddles work like mirrors.
global uniform float wetness;
global uniform float rain;
uniform sampler2D picture : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D picture_n : filter_linear_mipmap_anisotropic, repeat_enable; // Slopes, and height in blue.
uniform sampler2D bumps : filter_linear_mipmap, repeat_enable;
uniform float metres = 4.0;
uniform float puddles = 1.0;
uniform vec3 tint : source_color = vec3(1.0);
varying vec2 place;

// Little rings where raindrops fall.
vec2 rings(vec2 p) {
	vec2 cell = floor(p);
	float luck = fract(sin(dot(cell, vec2(41.3, 289.1))) * 43758.5);
	float age = fract(TIME * 1.3 + luck);
	vec2 off = fract(p) - 0.5 - (vec2(luck, fract(luck * 57.0)) - 0.5) * 0.4;
	float far = length(off) + 0.0001;
	float ring = sin((far - age * 0.4) * 60.0) * smoothstep(0.07, 0.0, abs(far - age * 0.4)) * (1.0 - age);
	return off / far * ring;
}

void vertex() {
	place = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
}

void fragment() {
	vec3 color = texture(picture, place / metres).rgb * tint;
	vec3 shape = texture(picture_n, place / metres).rgb;
	float low = texture(bumps, place / 41.0).r * 0.62 + texture(bumps, place / 11.0 + 0.3).r * 0.38;
	float worn = texture(bumps, place / 83.0 + 0.6).r;
	low += (texture(bumps, place / 3.1 + 0.7).r - 0.5) * 0.05; // Ragged edges.
	// From dry to wet: damp stone, then a thin shiny film around the puddles, then a puddle like a mirror.
	float water = smoothstep(mix(0.37, 0.43, wetness * wetness), 0.27, low) * 1.5 * puddles * smoothstep(0.1, 0.7, wetness) - shape.b * 0.75;
	float film = smoothstep(-0.55, 0.1, water);
	float puddle = smoothstep(0.0, 0.6, water);
	float wet = max(wetness * mix(0.6, 0.95, film), puddle);
	ALBEDO = color * mix(0.82, 1.14, worn) * mix(1.0, 0.42, wet) * mix(1.0, 0.72, film * wetness); // The rim of a puddle is the darkest part.
	ROUGHNESS = mix(mix(0.95, mix(0.62, 0.34, film) + 0.12 * shape.b, wetness), 0.09, puddle); // Smoother than this, and lamps become white balls.
	SPECULAR = mix(0.35, 0.45, wet);
	vec2 push = (shape.xy * 2.0 - 1.0) * (1.0 - puddle) * mix(1.0, 0.55, wetness);
	float distance_away = length(VERTEX);
	if (rain > 0.01 && distance_away < 30.0) {
		push += (rings(place * 3.1) + rings(place * 4.7 + 9.0)) * rain * mix(0.08, 0.3, puddle) * smoothstep(30.0, 8.0, distance_away);
	}
	NORMAL = normalize(NORMAL + (VIEW_MATRIX * vec4(push.x, 0.0, push.y, 0.0)).xyz);
}
