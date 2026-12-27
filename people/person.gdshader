shader_type spatial;
// One shader for everybody. UV2.x says what a spot is made of (0 skin, 1 jacket,
// 2 trousers, 3 hair, 4 shoes), UV2.y which limb it belongs to (0 = no limb).
uniform sampler2D picture : source_color, filter_linear_mipmap_anisotropic;
uniform vec3 jacket : source_color = vec3(0.3, 0.35, 0.4);
uniform vec3 trousers : source_color = vec3(0.2, 0.24, 0.32);
uniform vec3 skin : source_color = vec3(0.8, 0.6, 0.48);
uniform vec3 hair : source_color = vec3(0.15, 0.1, 0.07);
uniform vec3 shoes : source_color = vec3(0.12, 0.12, 0.12);
// The crowd gets its colours and its steps from the MultiMesh in crowd.gd.
uniform bool crowd = false;
varying flat vec3 dye;

vec3 swing(vec3 p, float pivot, float angle) {
	float c = cos(angle);
	float s = sin(angle);
	p.y -= pivot;
	return vec3(p.x, c * p.y - s * p.z + pivot, s * p.y + c * p.z);
}

void vertex() {
	int stuff = int(UV2.x + 0.5);
	vec3 colors[5] = {skin, jacket, trousers, hair, shoes};
	if (crowd) {
		float tone = INSTANCE_CUSTOM.b;
		colors[0] = mix(vec3(0.75, 0.5, 0.38), vec3(0.16, 0.08, 0.05), tone * tone);
		colors[1] = COLOR.rgb;
		colors[2] = mix(vec3(0.03, 0.035, 0.05), vec3(0.2, 0.19, 0.17), INSTANCE_CUSTOM.g * INSTANCE_CUSTOM.g);
		colors[3] = mix(vec3(0.02, 0.013, 0.01), vec3(0.32, 0.2, 0.09), fract(INSTANCE_CUSTOM.g * 7.0) * (1.0 - tone));
		int limb = int(UV2.y + 0.5);
		if (limb > 0) {
			float right = mod(float(limb), 2.0) < 0.5 ? 3.1416 : 0.0;
			float step_now = INSTANCE_CUSTOM.r + right;
			float stride = COLOR.a; // 0 = standing still.
			if (limb >= 7) { VERTEX = swing(VERTEX, 0.48, -max(0.0, sin(step_now + 1.9)) * 0.75 * stride); NORMAL = swing(NORMAL, 0.0, -max(0.0, sin(step_now + 1.9)) * 0.75 * stride); }
			if (limb >= 5) { VERTEX = swing(VERTEX, 0.9, sin(step_now) * 0.37 * stride); NORMAL = swing(NORMAL, 0.0, sin(step_now) * 0.37 * stride); }
			if (limb == 3 || limb == 4) { VERTEX = swing(VERTEX, 1.12, 0.35); }
			if (limb <= 4) { VERTEX = swing(VERTEX, 1.4, -sin(step_now) * 0.32 * stride); NORMAL = swing(NORMAL, 0.0, -sin(step_now) * 0.32 * stride); }
		}
		VERTEX.y += abs(cos(INSTANCE_CUSTOM.r)) * 0.03 * COLOR.a;
	}
	dye = colors[stuff];
}

void fragment() {
	ALBEDO = texture(picture, UV).rgb * dye * 1.12;
	ROUGHNESS = 0.85;
	SPECULAR = 0.2;
}
