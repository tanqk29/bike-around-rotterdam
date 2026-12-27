shader_type spatial;
// Simple coloured things. The see-through part (alpha) says more: 0.5 is a lamp, and
// 0.8 is something big with floodlights on it, like a bridge.
global uniform float wetness;
global uniform float night;
uniform sampler2D bumps : filter_linear_mipmap, repeat_enable;

void fragment() {
	vec3 color = pow(COLOR.rgb, vec3(2.2));
	float lamp = 1.0 - step(0.65, COLOR.a);
	float flood = step(0.65, COLOR.a) * (1.0 - step(0.9, COLOR.a));
	// Rain leaves stains and streaks on everything that stands outside.
	float stain = texture(bumps, UV * vec2(1.7, 0.35)).r * 0.6 + texture(bumps, UV * 5.0).r * 0.4;
	ALBEDO = color * mix(1.0, 0.75, wetness) * mix(0.72, 1.2, stain);
	EMISSION = color * (lamp * mix(0.8, 3.5, night) + flood * night * 0.22);
	ROUGHNESS = mix(0.6, 0.3, wetness) * mix(1.25, 0.75, stain);
	METALLIC = flood * 0.35;
	SPECULAR = 0.4;
}
