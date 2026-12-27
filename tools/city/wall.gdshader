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
uniform sampler2DArray rooms : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
const vec3 ROOM = vec3(1.0, 0.875, 1.667); // Size of a room, in windows of 3 metres.
const int WALL[8] = {0, 1, 3, 3, 4, 0, 2, 5}; // Which wall belongs to which style.
varying flat float layer;
varying flat float house;
varying float height;

float dice(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5);
}

// A room behind the glass. The photo (see rooms.gd) was taken from 3 metres in front of the window.
// We find where your view hits a wall, floor or ceiling, and look up that spot in the photo.
vec3 room(vec2 at, vec3 view, float number) {
	vec3 from = vec3(fract(at.x), min(fract(at.y), ROOM.y), 0.0);
	vec3 way = view + vec3(0.0001);
	vec3 far = (vec3(step(0.0, way.x), step(0.0, way.y), 1.0) * ROOM - from) / way;
	vec3 hit = from + way * min(min(far.x, far.y), far.z);
	vec2 seen = (hit.xy - ROOM.xy * 0.5) / (1.0 + hit.z) / ROOM.xy + 0.5;
	return textureGrad(rooms, vec3(seen.x, 1.0 - seen.y, number), dFdx(at) * 0.6, dFdy(at) * 0.6).rgb;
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
	float pick = 0.0;
	// 0 = shop, 1 = front door, 2 = garage, 3 = office.
	float street_row = house < 0.42 ? 0.0 : house < 0.68 ? 1.0 : house < 0.78 ? 2.0 : 3.0;
	bool street = mod(layer, 3.0) < 0.5 && UV.y < 1.0; // Doors, shops, garages.
	if (street) {
		// Every shop picks one of 32 fronts, so neighbours are different.
		float number = floor(UV.x);
		pick = mod(number * 11.0 + floor(house * 97.0), 32.0); // The same one only comes back after 32 shops.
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
	// Rain runs down from every window sill and leaves dark streaks; at the foot the wall is damp and green.
	float streak = texture(bumps, vec2(UV.x * 1.9 + house, UV.y / 40.0)).r * 0.55 + texture(bumps, vec2(UV.x * 3.1, UV.y / 11.0 + house)).r * 0.45;
	dirt *= 1.0 - 0.3 * smoothstep(0.46, 0.75, streak) * smoothstep(0.32, 0.0, abs(fract(UV.y) - 0.02) * 1.2);
	dirt *= mix(0.6, 1.0, smoothstep(0.2, 1.3, height + (age - 0.5) * 1.6));
	vec3 color = mix(seen.rgb, brick, bare) * mix(vec3(1.0), COLOR.rgb, max(bare, 0.4)) * mix(dirt, 1.0, glass);
	vec2 bump = mix(seen_n.xy, brick_n.xy + (seen_n.xy - 0.5), bare) * 2.0 - 1.0;
	bump *= 1.0 - glass;
	NORMAL = normalize(NORMAL + side * bump.x - up * bump.y);

	// Every window decides for itself whether somebody is home.
	vec2 window = floor(UV) + vec2(floor(house * 977.0), layer);
	float home = shop ? 1.0 : step(dice(window), mix(0.2, 0.42, night));
	vec3 lamp = mix(vec3(1.0, 0.52, 0.2), vec3(1.0, 0.76, 0.48), dice(window + 7.0));
	lamp = dice(window + 3.0) > 0.88 ? vec3(0.28, 0.55, 0.8) : lamp; // Somebody watches TV.
	lamp = mix(lamp, vec3(1.0, 0.95, 0.88), shop ? 0.9 : 0.55); // The photo already has the colour of its own lamps.
	vec3 view = normalize(VERTEX);
	float photo = shop ? pick : 32.0 + floor(dice(window + 23.0) * 16.0);
	vec3 inside = room(UV, vec3(dot(view, side), dot(view, up), max(-dot(view, NORMAL), 0.05)), photo) * 1.5;
	float curtain = smoothstep(0.1, 0.2, dot(seen.rgb, vec3(0.33))) * (street && (shop || street_row > 2.5) ? 0.0 : 1.0);
	vec3 light = lamp * mix(inside, seen.rgb * 1.6, curtain) * glass * home * (0.5 + 0.8 * dice(window + 11.0)) * mix(shop ? 0.6 : 0.42, 0.95, night) * (shop ? 0.85 : 1.0);

	// The sign above a shop window: neon letters, a box with a lamp inside, or just paint.
	float high = fract(UV.y);
	if (shop && high > 0.8 && high < 0.965 && abs(fract(UV.x) - 0.5) < 0.47) {
		float kind = dice(vec2(floor(UV.x) + 3.0, house * 50.0));
		float hue = dice(vec2(floor(UV.x), house * 50.0));
		float word = high > 0.815 && high < 0.95 ? smoothstep(0.4, 0.6, seen.r) : 0.0;
		vec3 board = hue < 0.2 ? vec3(0.16, 0.02, 0.02) : hue < 0.4 ? vec3(0.02, 0.05, 0.12) : hue < 0.55 ? vec3(0.42, 0.38, 0.3) : hue < 0.7 ? vec3(0.03, 0.09, 0.06) : hue < 0.85 ? vec3(0.03) : vec3(0.36, 0.2, 0.03);
		if (kind < 0.35) { // Neon.
			vec3 neon = hue < 0.3 ? vec3(1.0, 0.12, 0.38) : hue < 0.55 ? vec3(0.08, 0.7, 0.95) : hue < 0.8 ? vec3(1.0, 0.45, 0.1) : vec3(0.5, 0.2, 1.0);
			color = mix(color, vec3(0.03), 0.7);
			light = neon * word * mix(0.8, 3.2, night) + neon * 0.05 * night;
		} else if (kind < 0.7) { // A box of milky glass.
			vec3 milk = mix(vec3(1.0, 0.93, 0.8), vec3(0.85, 0.95, 1.0), step(0.55, hue));
			color = mix(milk * 0.6, board * 0.6, word);
			light = color * mix(0.3, 0.95, night) * (0.8 + 0.4 * smoothstep(0.8, 0.88, high) * smoothstep(0.965, 0.9, high));
		} else { // Paint on wood.
			color = mix(board, dot(board, vec3(1.0)) > 0.7 ? vec3(0.04) : vec3(0.62, 0.56, 0.44), word) * dirt;
			light = vec3(0.0);
		}
	}
	if (home < 0.5) light += inside * 0.05 * (1.0 - night * 0.96) * glass * (1.0 - curtain); // Nobody home: a dark room.
	// Glass hardly has a colour of its own: you see the sky in it. No two panes hang exactly straight.
	color = mix(color, vec3(0.01), glass * (1.0 - curtain * 0.75));
	vec2 crooked = vec2(dice(floor(UV * 2.0) + house), dice(floor(UV * 2.0) + house + 3.7)) - 0.5;
	NORMAL = normalize(NORMAL + (side * crooked.x + up * crooked.y) * 0.035 * glass);
	// The foot of the wall: a strip of dark, damp stone.
	color = mix(color, color * vec3(0.75, 0.95, 0.6), smoothstep(1.1, 0.2, height + (streak - 0.5) * 2.0) * bare);
	float foot = smoothstep(0.34, 0.31, height) * bare;
	color = mix(color, vec3(0.1, 0.097, 0.094) * mix(0.7, 1.3, age), foot);
	ALBEDO = color * mix(1.0, 0.62, wetness * (1.0 - glass));
	EMISSION = light;
	ROUGHNESS = mix(mix(mix(0.5, 0.92, bare), mix(0.3, 0.6, bare), wetness * (1.0 - 0.4 * foot)), 0.08, glass);
	SPECULAR = mix(0.35, 0.85, glass);
}
