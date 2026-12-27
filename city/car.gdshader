shader_type spatial;
// Parked cars (see car.gd). The colour of a part says what it is made of, and its
// see-through part (alpha) says which paint this car has. Seams, window rubber, lamps and
// seats are drawn here, measured in metres on the car itself, so they stay sharp.
global uniform float wetness;
global uniform float night;
uniform vec3 paints[8] : source_color;
uniform sampler2D plates : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform vec4 doors; // Where the door seams are along the car, and the post between the windows.
uniform vec4 glass; // Side windows: front, back, bottom, top.
uniform vec4 shape; // Lower edge of the doors, end of the bonnet, height of the plate in front, and behind.
varying flat int number;
varying flat float luck;
varying vec3 place;
varying vec3 up;
varying vec3 eye;

void vertex() {
	number = clamp(int(round(COLOR.a * 16.0)) - 1, 0, 7);
	luck = fract(sin(dot(MODEL_MATRIX[3].xz, vec2(12.99, 78.23))) * 4375.5);
	place = VERTEX;
	up = NORMAL;
	eye = (inverse(MODEL_MATRIX) * vec4(CAMERA_POSITION_WORLD, 1.0)).xyz;
}

// A thin line where d is 0, never thinner than a pixel but then fainter.
float line(float d, float wide) {
	float soft = fwidth(d);
	return (1.0 - smoothstep(wide * 0.5, wide * 0.5 + soft, abs(d))) * min(1.0, wide / max(soft, 0.0001));
}

float inside(float v, float low, float high) { return step(low, v) * step(v, high); }

// What you see through the windows: seats, and daylight through the window on the other side.
vec3 cabin(vec3 way) {
	float side = sign(way.x) * 0.66;
	float far = (side - place.x) / way.x;
	vec3 p = place + way * far;
	float light = inside(p.y, glass.z + 0.04, glass.w - 0.07) * inside(p.z, glass.x + 0.1, glass.y - 0.05);
	float ends = way.z > 0.0 ? (glass.y + 0.35 - place.z) / way.z : (glass.x - 0.1 - place.z) / way.z;
	if (ends < far) { p = place + way * ends; light = inside(p.y, glass.z + 0.08, glass.w - 0.12); }
	for (int i = 0; i < 2; i++) { // The front seats and the back seat, seen from the side and from the front.
		float row = i == 0 ? doors.w - 0.22 : doors.w + 0.72;
		vec3 a = place + way * ((sign(way.x) * -0.36 - place.x) / way.x);
		vec3 b = place + way * ((row - place.z) / way.z);
		float back = abs(a.z - row - (a.y - glass.z) * 0.25);
		if ((back < 0.09 && a.y < glass.z + 0.12) || (back < 0.05 && a.y < glass.z + 0.3)) light = 0.0;
		float seat = abs(abs(b.x) - 0.36);
		if (abs(b.x) < 0.7 && (b.y < glass.z + 0.12 && seat < 0.24 || seat < 0.12 && b.y < glass.z + 0.3)) light = 0.0;
	}
	return mix(vec3(0.012), vec3(0.2, 0.21, 0.22), light);
}

void fragment() {
	bool red = COLOR.r > 0.99; bool green = COLOR.g > 0.99; bool blue = COLOR.b > 0.99;
	float day = 1.0 - night * 0.93;
	SPECULAR = 0.5;
	if (red && green && blue) { // Paint under a layer of varnish.
		float dirt = smoothstep(0.8, 0.2, place.y + sin(place.z * 9.0) * 0.03) * mix(0.35, 0.75, luck);
		float is_side = smoothstep(0.45, 0.65, abs(up.x));
		float low = inside(place.y, shape.x, glass.w - 0.02);
		float seam = 0.0;
		for (int i = 0; i < 3; i++) seam = max(seam, line(place.z - doors[i] - max(place.y - glass.z, 0.0) * 0.1, 0.007) * low);
		seam = max(seam, line(place.y - shape.x, 0.007) * inside(place.z, doors.x, doors.z));
		seam *= is_side;
		if (up.y > 0.4 && place.z < shape.y) seam = max(seam, max(line(abs(place.x) - 0.69, 0.007), line(place.z - shape.y + 0.03 + place.x * place.x * 0.12, 0.012))); // The bonnet.
		if (up.z > 0.35 && place.z > glass.y) seam = max(seam, max(line(abs(place.x) - 0.63, 0.007) * step(shape.w - 0.12, place.y), line(place.y - shape.w + 0.12, 0.007) * step(abs(place.x), 0.63))); // The boot.
		vec2 cap = abs(vec2(place.z - doors.z - 0.24, place.y - glass.z + 0.17)) - 0.055; // The petrol cap, on one side only.
		if (place.x > 0.0) seam = max(seam, line(length(max(cap, 0.0)) - 0.025, 0.006) * is_side);
		// A fold in the metal, that catches the light along the whole car.
		float fold = place.y - glass.z + 0.13 - place.z * 0.012;
		vec3 bent = vec3(0.0, (smoothstep(-0.05, 0.0, fold) * smoothstep(0.03, 0.0, fold)) * -0.4 * is_side, 0.0);
		NORMAL = normalize(NORMAL + (VIEW_MATRIX * vec4(bent, 0.0)).xyz);
		ALBEDO = mix(mix(paints[number], vec3(0.1, 0.088, 0.075), dirt * 0.6), vec3(0.004), seam);
		METALLIC = 0.3 * (1.0 - dirt) * (1.0 - seam);
		ROUGHNESS = mix(0.3, 0.7, dirt);
		CLEARCOAT = (1.0 - dirt) * (1.0 - seam);
		CLEARCOAT_ROUGHNESS = mix(0.07, 0.03, wetness);
	} else if (!red && !green && blue) { // Glass, with black rubber around it.
		float rubber = max(line(place.y - glass.z, 0.045), 0.0);
		if (abs(up.x) > 0.55) rubber = max(rubber, max(max(line(place.z - glass.x, 0.06), line(place.z - glass.y, 0.05)), max(line(place.z - doors.w, 0.07), line(place.y - glass.w + 0.05, 0.05))));
		ALBEDO = vec3(0.008);
		EMISSION = cabin(normalize(place - eye)) * day * (1.0 - rubber);
		ROUGHNESS = mix(0.05, 0.6, rubber);
		SPECULAR = mix(0.6, 0.2, rubber);
	} else if (!red && green && blue) { // Rims.
		ALBEDO = vec3(0.36, 0.37, 0.39) * mix(1.0, 0.65, luck);
		METALLIC = 0.8;
		ROUGHNESS = 0.32;
	} else if (red && green) { // Headlights behind glass: a dark house with one round lens, and a white strip below it.
		vec2 at = vec2(abs(place.x) + (place.z - glass.x) * 0.25, place.y - COLOR.b * 2.0);
		float lens = length(vec2((fract(at.x / 0.24) - 0.5) * 0.24, at.y - 0.008));
		float ring = smoothstep(0.041, 0.037, lens);
		float strip = line(at.y + 0.047, 0.012);
		ALBEDO = mix(vec3(0.07, 0.072, 0.078), vec3(0.28, 0.3, 0.32), ring * smoothstep(0.02, 0.036, lens));
		ALBEDO = mix(ALBEDO, vec3(0.55, 0.57, 0.6), strip);
		METALLIC = 0.6;
		ROUGHNESS = 0.06;
		EMISSION = vec3(1.0, 0.86, 0.68) * step(0.93, luck) * night * (ring + strip) * 1.6;
	} else if (red && COLOR.g < 0.01) { // Tail lights.
		float bars = 0.5 + 0.5 * step(0.35, fract(place.y * 24.0)); float white = inside(fract(abs(place.x) * 5.0 + 0.2), 0.0, 0.16) * step(0.5, up.z);
		ALBEDO = mix(vec3(0.34, 0.006, 0.01) * bars, vec3(0.45), white);
		ROUGHNESS = 0.05;
		EMISSION = vec3(1.0, 0.05, 0.03) * mix(0.02, 1.2, step(0.93, luck)) * night * bars * (1.0 - white);
	} else if (red) { // Number plates.
		float high = up.z > 0.0 ? shape.w : shape.z;
		vec2 uv = vec2(place.x / 0.52 * sign(up.z), -(place.y - high) / 0.11) + 0.5;
		ALBEDO = texture(plates, vec2(uv.x, (clamp(uv.y, 0.0, 1.0) + floor(luck * 16.0)) / 16.0)).rgb;
		ROUGHNESS = 0.35;
	} else { // Tyres and plastic.
		ALBEDO = pow(COLOR.rgb, vec3(2.2)) + 0.004;
		ROUGHNESS = mix(0.85, 0.5, wetness);
	}
	// Raindrops lying on everything that faces up.
	if (wetness > 0.4 && up.y > 0.35 && length(VERTEX) < 9.0) {
		vec2 cell = place.xz * 60.0;
		float dice = fract(sin(dot(floor(cell), vec2(41.3, 289.1))) * 43758.5);
		vec2 off = fract(cell) - 0.5 - (vec2(dice, fract(dice * 57.0)) - 0.5) * 0.4;
		float size = 0.14 + 0.2 * fract(dice * 91.0);
		if (dice > 0.45 && length(off) < size) {
			NORMAL = normalize(NORMAL + (VIEW_MATRIX * vec4(off.x, 0.0, off.y, 0.0)).xyz * 1.3);
			ROUGHNESS = 0.05;
		}
	}
}
