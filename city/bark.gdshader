shader_type spatial;
// Bark: long dark grooves that run up the trunk, and some green on the wet side.
global uniform float wetness;
uniform sampler2D bumps : filter_linear_mipmap, repeat_enable;

void fragment() {
	float groove = texture(bumps, UV * vec2(9.0, 1.6)).r * 0.6 + texture(bumps, UV * vec2(21.0, 5.0)).r * 0.4;
	float moss = smoothstep(0.5, 0.75, texture(bumps, UV * 1.3 + 0.4).r) * 0.5;
	vec3 color = mix(vec3(0.03, 0.023, 0.018), vec3(0.17, 0.135, 0.105), smoothstep(0.3, 0.66, groove));
	ALBEDO = mix(color, vec3(0.06, 0.08, 0.025), moss) * mix(1.0, 0.6, wetness);
	ROUGHNESS = mix(0.95, 0.6, wetness);
	NORMAL = normalize(NORMAL + dFdx(groove) * normalize(dFdx(VERTEX)) * -6.0 + dFdy(groove) * normalize(dFdy(VERTEX)) * -6.0);
	SPECULAR = 0.3;
}
