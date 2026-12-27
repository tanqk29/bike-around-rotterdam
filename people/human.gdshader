shader_type spatial;
// Skin and clothes of real-looking people.
#include "res://people/human.gdshaderinc"
uniform sampler2D bumps : hint_normal, filter_linear_mipmap_anisotropic;
uniform bool clothes = true; // Off for heads.
global uniform float night;
instance uniform float cut_near = 0.0; // Only for your own body: hides what almost touches your eyes.

void vertex() {
	random = 0.5;
	if (crowd) {
		mat4 m = pose(INSTANCE_CUSTOM, CUSTOM0, CUSTOM1, TIME);
		VERTEX = (m * vec4(VERTEX, 1.0)).xyz;
		NORMAL = normalize(mat3(m) * NORMAL);
		TANGENT = normalize(mat3(m) * TANGENT);
		BINORMAL = normalize(mat3(m) * BINORMAL);
		random = INSTANCE_CUSTOM.g;
	}
	top = (MODEL_NORMAL_MATRIX * NORMAL).y;
}

void fragment() {
	if (cut_near > 0.0 && length(VERTEX) < cut_near) {
		discard;
	}
	vec3 spot = texture(color, UV).rgb;
	// Skin is more red than green, and more green than blue.
	float skin = clothes ? smoothstep(0.2, 0.36, (spot.r - spot.b) / (spot.r + 0.001)) * smoothstep(0.03, 0.12, spot.r) * step(spot.g, spot.r * 0.86) : 1.0;
	spot = mix(spot, vec3(dot(spot, vec3(0.3, 0.6, 0.1))), 0.22 * skin); // The photos were taken in warm light.
	if (crowd && clothes) { // The same person twice wears another shade.
		float light = dot(spot, vec3(0.3, 0.6, 0.1));
		vec3 other = mix(vec3(light), spot, 0.55 + random * 0.7) * mix(0.55, 1.25, fract(random * 7.3));
		other *= 1.0 + 0.16 * vec3(sin(random * 40.0), sin(random * 40.0 + 2.1), sin(random * 40.0 + 4.2));
		spot = mix(other, spot, skin);
	}
	if (cut_near > 0.0) spot *= mix(1.0, mix(1.0, 0.7, night), skin); // Your own hands are so close that lamps would make them glow.
	float wet = wetness * smoothstep(-0.2, 0.8, top) * (clothes ? 1.0 - skin : 0.35);
	ALBEDO = min(spot, vec3(0.55)) * (1.0 - 0.35 * wet); // No real cloth is whiter than this.
	// On a head everything dark or grey is hair: that shines less than skin.
	float hair = clothes ? 0.0 : 1.0 - smoothstep(0.05, 0.16, spot.r - spot.b * 0.6);
	ROUGHNESS = mix(mix(mix(0.9, 0.52, skin), 0.85, hair), 0.32, wet * 0.8 * (1.0 - hair * 0.6));
	SPECULAR = mix(0.25, 0.45, max(skin, wet)) * (1.0 - 0.6 * hair);
	NORMAL_MAP = texture(bumps, UV).rgb;
	BACKLIGHT = vec3(0.07, 0.018, 0.01) * skin; // Light shines through ears and fingers.
}
