shader_type spatial;
// Fronts of buildings. One picture holds 4 x 4 windows; UV counts windows and floors.
// Vertex colour = the tint of the building; its alpha says which picture to use.
// In the pictures, alpha says what a spot is: 0 glass, 0.5 frame or door, 1 bare wall.
global uniform float wetness;
global uniform float night;
uniform sampler2DArray fronts : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2DArray fronts_n : filter_linear_mipmap, repeat_enable;
uniform sampler2DArray walls : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2DArray walls_n : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D bumps : filter_linear_mipmap, repeat_enable;
const int WALL[8] = {0, 1, 3, 3, 4, 0, 2, 5}; // Which wall belongs to which style.
varying flat float layer;
varying flat float house;
varying float height;

float dice(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5);
}

// A simple room behind the glass: finds where your view hits a wall, floor or ceiling.
vec3 room(vec2 at, vec3 view, vec2 window) {
	vec3 from = vec3(fract(at), 0.0);
	vec3 way = view + vec3(0.0001);
	vec3 far = (vec3(step(0.0, way.x), step(0.0, way.y), 1.1) - from) / way;
	float reach = min(min(far.x, far.y), far.z);
	vec3 hit = from + way * reach;
	vec3 paint = mix(vec3(0.75, 0.68, 0.58), vec3(0.45, 0.5, 0.48), dice(window + 5.0));
	if (far.y <= reach) paint = way.y > 0.0 ? vec3(0.8) : vec3(0.3, 0.2, 0.13);
	if (far.z <= reach) { // Something against the back wall: a cupboard or a picture.
		vec2 thing = abs(hit.xy - vec2(0.25 + 0.5 * dice(window + 2.0), 0.35 + 0.3 * dice(window + 9.0))) - vec2(0.16, 0.12 + 0.2 * dice(window + 4.0));
		if (max(thing.x, thing.y) < 0.0) paint *= vec3(0.35, 0.28, 0.25);
	}
	vec3 lamp = hit - vec3(0.5, 0.86, 0.55);
	float bright = 0.18 + 1.0 / (1.0 + 7.0 * dot(lamp, lamp));
	// Something just behind the window: curtains, a plant or a blind.
	vec2 near = from.xy + way.xy * 0.12 / way.z;
	float kind = dice(window + 13.0);
	if (kind < 0.4 && abs(near.x - 0.5) > 0.36 - 0.16 * dice(window + 15.0)) {
		paint = mix(vec3(0.7, 0.62, 0.5), vec3(0.42, 0.22, 0.18), dice(window + 17.0)) * (0.75 + 0.25 * sin(near.x * 110.0));
		bright = 0.55;
	} else if (kind > 0.4 && kind < 0.72) {
		vec2 plant = near - vec2(0.25 + 0.5 * dice(window + 19.0), 0.3);
		float leaves = 0.13 + 0.05 * sin(atan(plant.y, plant.x) * 9.0 + kind * 40.0);
		if (length(plant * vec2(1.0, 0.75)) < leaves) { paint = vec3(0.13, 0.22, 0.09); bright = 0.5; }
		if (abs(plant.x) < 0.06 && plant.y < -0.1) { paint = vec3(0.5, 0.26, 0.16); bright = 0.45; }
	} else if (kind > 0.8 && near.y > 0.35 + 0.4 * dice(window + 21.0)) {
		paint = vec3(0.72, 0.68, 0.6) * (0.7 + 0.3 * step(0.25, fract(near.y * 22.0)));
		bright = 0.6;
	}
	return paint * bright;
}

void vertex() {
	layer = round(COLOR.a * 255.0);
	house = fract(sin(dot(COLOR.rgb, vec3(12.9, 78.2, 37.7))) * 4375.5);
	height = (MODEL_MATRIX * vec4(VERTEX, 1.0)).y;
}

void fragment() {
	vec2 at = vec2(UV.x / 4.0, -UV.y / 4.0);
	vec2 dx = dFdx(at);
	vec2 dy = dFdy(at);
	float picture = layer;
	// 0 = shop, 1 = front door, 2 = garage, 3 = office.
	float street_row = house < 0.42 ? 0.0 : house < 0.68 ? 1.0 : house < 0.78 ? 2.0 : 3.0;
	bool street = mod(layer, 3.0) < 0.5 && UV.y < 1.0; // Doors, shops, garages.
	if (street) {
		// Every shop picks one of 32 fronts, so neighbours are different.
		float number = floor(UV.x);
		float pick = mod(number * 11.0, 32.0); // The same one only comes back after 32 shops.
		at.x = (mod(pick, 4.0) + clamp(fract(UV.x), 0.004, 0.996)) / 4.0;
		picture = floor(pick / 4.0) * 3.0 + 1.0;
		at.y = (street_row + 1.0 - clamp(UV.y, 0.004, 0.996)) / 4.0;
	}
	vec4 seen = textureGrad(fronts, vec3(at, picture), dx, dy);
	vec3 seen_n = textureGrad(fronts_n, vec3(at, picture), dx, dy).rgb;
	float glass = 1.0 - smoothstep(0.12, 0.38, seen.a);
	float bare = smoothstep(0.62, 0.9, seen.a);
	bool shop = street && street_row < 0.5;

	// Which way is sideways and up on this wall?
	vec3 px = dFdx(VERTEX);
	vec3 py = dFdy(VERTEX);
	vec2 ux = dFdx(UV);
	vec2 uy = dFdy(UV);
	float turn = sign(ux.x * uy.y - uy.x * ux.y);
	vec3 side = normalize((px * uy.y - py * ux.y) * turn + 0.000001);
	vec3 up = normalize((py * ux.x - px * uy.x) * turn + 0.000001);

	// The wall itself: sharp bricks and stones, repeated every 2.4 metres.
	float stuff = float(WALL[int(layer / 3.0) % 8]);
	vec2 tile = vec2(UV.x, -UV.y) * 1.25;
	vec3 brick = texture(walls, vec3(tile, stuff)).rgb;
	vec3 brick_n = texture(walls_n, vec3(tile, stuff)).rgb;
	float age = texture(bumps, vec2(UV.x / 6.0, UV.y / 9.0) + house).r;
	float drip = texture(bumps, vec2(UV.x * 0.9 + house * 3.0, UV.y / 14.0)).r;
	float dirt = mix(0.72, 1.12, age) * mix(0.8, 1.06, drip) * mix(0.62, 1.0, smoothstep(0.0, 1.8, height + (age - 0.5)));
	vec3 color = mix(seen.rgb, brick, bare) * mix(vec3(1.0), COLOR.rgb, max(bare, 0.4)) * mix(dirt, 1.0, glass);
	vec2 bump = mix(seen_n.xy, brick_n.xy + (seen_n.xy - 0.5), bare) * 2.0 - 1.0;
	bump *= 1.0 - glass;
	NORMAL = normalize(NORMAL + side * bump.x - up * bump.y);

	// Every window decides for itself whether somebody is home.
	vec2 window = floor(UV) + vec2(floor(house * 977.0), layer);
	float home = shop ? 1.0 : step(dice(window), mix(0.2, 0.42, night));
	vec3 lamp = mix(vec3(1.0, 0.52, 0.2), vec3(1.0, 0.76, 0.48), dice(window + 7.0));
	lamp = dice(window + 3.0) > 0.88 ? vec3(0.28, 0.55, 0.8) : lamp; // Somebody watches TV.
	lamp = shop ? mix(lamp, vec3(1.0, 0.88, 0.7), 0.75) : lamp;
	vec3 view = normalize(VERTEX);
	vec3 inside = vec3(0.42, 0.38, 0.32);
	if (glass > 0.01 && length(VERTEX) < mix(35.0, 70.0, home)) { // Too far away to look inside.
		inside = room(UV, vec3(dot(view, side), dot(view, up), max(-dot(view, NORMAL), 0.05)), window);
	}
	float curtain = smoothstep(0.1, 0.2, dot(seen.rgb, vec3(0.33))) * (street && street_row > 2.5 ? 0.0 : 1.0);
	vec3 light = lamp * mix(inside, seen.rgb * 1.6, curtain) * glass * home * (0.5 + 0.8 * dice(window + 11.0)) * mix(0.7, 1.1, night) * (shop ? 0.95 : 1.0);

	// The sign above a shop window is a neon sign.
	float high = fract(UV.y);
	if (shop && high > 0.815 && high < 0.95 && abs(fract(UV.x) - 0.5) < 0.455) {
		float hue = dice(vec2(floor(UV.x), house * 50.0));
		vec3 neon = hue < 0.3 ? vec3(1.0, 0.12, 0.38) : hue < 0.55 ? vec3(0.08, 0.7, 0.95) : hue < 0.8 ? vec3(1.0, 0.45, 0.1) : vec3(0.5, 0.2, 1.0);
		light = neon * smoothstep(0.4, 0.6, seen.r) * mix(0.8, 3.2, night) + neon * 0.05 * night;
	}
	if (home < 0.5) color = mix(color, inside * 0.22, glass * (1.0 - curtain) * smoothstep(35.0, 25.0, length(VERTEX))); // Nobody home: a dark room.
	// The foot of the wall: a strip of dark, damp stone.
	float foot = smoothstep(0.34, 0.31, height) * bare;
	color = mix(color, vec3(0.055, 0.053, 0.052) * mix(0.7, 1.3, age), foot);
	ALBEDO = color * mix(1.0, 0.62, wetness * (1.0 - glass)) * mix(1.0, 0.35, glass * home);
	EMISSION = light;
	ROUGHNESS = mix(mix(mix(0.5, 0.92, bare), mix(0.3, 0.6, bare), wetness * (1.0 - 0.4 * foot)), 0.08, glass);
	METALLIC = glass * 0.25;
	SPECULAR = mix(0.35, 0.7, glass);
}
