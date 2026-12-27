shader_type spatial;
// One shader for everybody. UV2.x says what a spot is made of (0 skin, 1 jacket,
// 2 trousers, 3 hair, 4 shoes, 5 face, 6 bag, scarf or hat), UV2.y which limb it
// belongs to (0 = no limb).
uniform sampler2D picture : source_color, filter_linear_mipmap_anisotropic;
uniform vec3 jacket : source_color = vec3(0.3, 0.35, 0.4);
uniform vec3 trousers : source_color = vec3(0.2, 0.24, 0.32);
uniform vec3 skin : source_color = vec3(0.8, 0.6, 0.48);
uniform vec3 hair : source_color = vec3(0.15, 0.1, 0.07);
uniform vec3 shoes : source_color = vec3(0.12, 0.12, 0.12);
uniform vec3 accent : source_color = vec3(0.35, 0.16, 0.12);
uniform int face = 0; // Which of the four faces.
// The crowd gets its colours and its steps from the MultiMesh in crowd.gd.
uniform bool crowd = false;
uniform float step_size = 1.0; // Smaller under a long coat or a skirt.
uniform bool umbrella = false; // Light shines through an umbrella.
global uniform float wetness;
varying flat vec3 dye;
varying flat float stuff;
varying float top; // How much a spot faces the rain.

const vec3 SKINS[6] = {vec3(0.78, 0.52, 0.41), vec3(0.7, 0.44, 0.32), vec3(0.56, 0.34, 0.22), vec3(0.36, 0.19, 0.11), vec3(0.2, 0.1, 0.06), vec3(0.11, 0.055, 0.035)};
const vec3 HAIRS[6] = {vec3(0.012, 0.009, 0.008), vec3(0.03, 0.017, 0.01), vec3(0.09, 0.045, 0.02), vec3(0.4, 0.26, 0.11), vec3(0.22, 0.07, 0.025), vec3(0.42, 0.41, 0.4)};
const vec3 PANTS[6] = {vec3(0.035, 0.05, 0.09), vec3(0.015, 0.015, 0.018), vec3(0.1, 0.14, 0.22), vec3(0.24, 0.19, 0.12), vec3(0.09, 0.09, 0.095), vec3(0.06, 0.07, 0.045)};
const vec3 ACCENTS[7] = {vec3(0.36, 0.05, 0.04), vec3(0.5, 0.28, 0.03), vec3(0.03, 0.1, 0.18), vec3(0.45, 0.4, 0.33), vec3(0.03, 0.03, 0.035), vec3(0.05, 0.16, 0.1), vec3(0.3, 0.12, 0.2)};

// Turns a point (or a direction, with pivot 0) forwards around a joint.
vec3 swing(vec3 p, float pivot, float angle) {
	float c = cos(angle);
	float s = sin(angle);
	p.y -= pivot;
	return vec3(p.x, c * p.y - s * p.z + pivot, s * p.y + c * p.z);
}

void vertex() {
	stuff = UV2.x;
	int kind = int(UV2.x + 0.5);
	vec3 colors[7] = {skin, jacket, trousers, hair, shoes, skin, accent};
	int which_face = face;
	if (crowd) {
		float random = INSTANCE_CUSTOM.g;
		int tone = int(INSTANCE_CUSTOM.b * 5.99);
		colors[0] = SKINS[tone];
		colors[5] = SKINS[tone];
		colors[1] = COLOR.rgb;
		colors[2] = PANTS[int(fract(random * 13.0) * 5.99)];
		// Dark skin goes with dark hair, or grey when somebody is old.
		int hair_color = int(fract(random * 7.0) * 5.99);
		colors[3] = HAIRS[tone > 2 && hair_color > 1 && hair_color < 5 ? 0 : hair_color];
		colors[4] = fract(random * 17.0) > 0.7 ? vec3(0.5, 0.49, 0.46) : vec3(0.03, 0.025, 0.022);
		colors[6] = ACCENTS[int(fract(random * 23.0) * 6.99)];
		which_face = int(fract(random * 31.0) * 3.99);
		int limb = int(UV2.y + 0.5);
		float stride = COLOR.a; // 0 = standing still.
		if (limb > 0) {
			bool is_right = limb % 2 == 0;
			float beat = INSTANCE_CUSTOM.r + (is_right ? 3.1416 : 0.0);
			float shoulder = -sin(beat) * 0.34 * stride + 0.04;
			float elbow = 0.28 + 0.14 * max(0.0, -sin(beat)) * stride;
			if (is_right) { // This arm holds the umbrella.
				shoulder = mix(shoulder, 0.25, INSTANCE_CUSTOM.a);
				elbow = mix(elbow, 1.9, INSTANCE_CUSTOM.a);
			}
			float knee = -max(0.0, sin(beat + 1.9)) * 0.8 * stride * step_size;
			float hip = sin(beat) * 0.38 * stride * step_size;
			if (limb >= 7) { VERTEX = swing(VERTEX, 0.48, knee); NORMAL = swing(NORMAL, 0.0, knee); }
			if (limb >= 5) { VERTEX = swing(VERTEX, 0.92, hip); NORMAL = swing(NORMAL, 0.0, hip); }
			if (limb == 3 || limb == 4) { VERTEX = swing(VERTEX, 1.095, elbow); NORMAL = swing(NORMAL, 0.0, elbow); }
			if (limb <= 4) { VERTEX = swing(VERTEX, 1.37, shoulder); NORMAL = swing(NORMAL, 0.0, shoulder); }
		}
		// The hips sway to the leg that stands, and the shoulders turn against the legs.
		float beat = INSTANCE_CUSTOM.r;
		float high = smoothstep(0.85, 1.35, VERTEX.y);
		float turn = sin(beat) * 0.11 * stride * mix(-0.6, 1.0, high);
		VERTEX.xz = mat2(vec2(cos(turn), sin(turn)), vec2(-sin(turn), cos(turn))) * VERTEX.xz;
		VERTEX.x += cos(beat) * 0.016 * stride * smoothstep(0.1, 0.9, VERTEX.y);
		VERTEX.z -= 0.03 * stride * high; // Leaning forward a little.
		VERTEX.y += abs(cos(beat)) * 0.03 * stride;
	}
	if (kind == 5) {
		UV.x += float(which_face) * 0.25;
	}
	dye = colors[kind];
	top = NORMAL.y;
}

void fragment() {
	vec4 spot = texture(picture, UV);
	bool is_skin = stuff < 0.5 || (stuff > 4.5 && stuff < 5.5);
	// Eyes and lips are a bit see-through in the picture: they keep their own colour.
	float own = clamp((1.0 - spot.a) / 0.7, 0.0, 1.0);
	ALBEDO = mix(spot.rgb * dye * 1.15, spot.rgb * 0.8, own);
	// Rain makes shoulders, hoods and umbrellas darker and shinier.
	float wet = is_skin ? 0.0 : wetness * smoothstep(0.1, 0.8, top + spot.g * 0.3);
	ALBEDO *= 1.0 - 0.35 * wet;
	ROUGHNESS = is_skin ? mix(0.5, 0.45, own) : mix(0.88, 0.34, wet);
	SPECULAR = is_skin ? 0.4 : mix(0.25, 0.5, wet);
	BACKLIGHT = umbrella ? ALBEDO * 0.6 : is_skin ? vec3(0.09, 0.02, 0.012) : vec3(0.0);
	// Folds and seams: the light and dark of the picture also work as a height.
	if (length(VERTEX) < 12.0 && !umbrella) {
		vec3 px = dFdx(VERTEX);
		vec3 py = dFdy(VERTEX);
		float here = spot.g;
		float right = texture(picture, UV + dFdx(UV)).g - here;
		float down = texture(picture, UV + dFdy(UV)).g - here;
		vec3 a = cross(py, NORMAL);
		vec3 b = cross(NORMAL, px);
		float area = dot(px, a);
		vec3 slope = sign(area) * (right * a + down * b) * (is_skin ? 0.004 : 0.012);
		NORMAL = normalize(max(abs(area), 1e-9) * NORMAL - slope);
	}
	RIM = is_skin ? 0.1 : 0.2;
	RIM_TINT = 0.6;
}
