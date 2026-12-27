shader_type spatial;
// Parked cars (see car.gd). The colour of a part says what it is made of, and its
// see-through part (alpha) says which paint this car has.
global uniform float wetness;
global uniform float rain;
global uniform float night;
uniform vec3 paints[8] : source_color;
varying flat int number;
varying flat float luck;
varying vec3 place;
varying vec3 up;

void vertex() {
	number = clamp(int(round(COLOR.a * 16.0)) - 1, 0, 7);
	luck = fract(sin(dot(MODEL_MATRIX[3].xz, vec2(12.99, 78.23))) * 4375.5);
	place = VERTEX;
	up = NORMAL;
}

void fragment() {
	bool red = COLOR.r > 0.99; bool green = COLOR.g > 0.99; bool blue = COLOR.b > 0.99;
	SPECULAR = 0.5;
	if (red && green && blue) { // Paint under a layer of varnish.
		float dirt = smoothstep(0.75, 0.2, place.y) * 0.45;
		ALBEDO = mix(paints[number], vec3(0.09, 0.08, 0.07), dirt);
		METALLIC = 0.35 * (1.0 - dirt);
		ROUGHNESS = mix(0.32, 0.6, dirt);
		CLEARCOAT = 1.0 - dirt;
		CLEARCOAT_ROUGHNESS = mix(0.1, 0.04, wetness);
	} else if (!red && !green && blue) { // Glass.
		ALBEDO = vec3(0.012, 0.016, 0.02);
		ROUGHNESS = 0.17; // Smoother glass turns every lamp into a blinding spot.
		METALLIC = 0.1;
		SPECULAR = 0.45;
	} else if (!red && green && blue) { // Rims.
		ALBEDO = vec3(0.42, 0.43, 0.45);
		METALLIC = 0.85;
		ROUGHNESS = 0.3;
	} else if (red && green) { // Headlights.
		ALBEDO = vec3(0.5, 0.52, 0.54);
		METALLIC = 0.6;
		ROUGHNESS = 0.12;
		EMISSION = vec3(1.0, 0.75, 0.45) * step(0.9, luck) * night * 1.2;
	} else if (red && COLOR.g < 0.01) { // Tail lights.
		ALBEDO = vec3(0.3, 0.008, 0.01);
		ROUGHNESS = 0.12;
		EMISSION = vec3(1.0, 0.05, 0.03) * mix(0.03, 1.4, step(0.9, luck)) * night;
	} else { // Tyres, plastic and number plates.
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
