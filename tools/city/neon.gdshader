shader_type spatial;
// Letters of light. Brighter at night, and one in a while flickers.
global uniform float night;
uniform vec3 color : source_color = vec3(1.0, 0.3, 0.5);
uniform float strength = 1.0;

void fragment() {
	float luck = fract(NODE_POSITION_WORLD.x * 0.37 + NODE_POSITION_WORLD.z * 0.73);
	float flicker = luck > 0.93 ? step(0.12, fract(TIME * 0.7 + luck)) * 0.6 + 0.4 : 1.0;
	ALBEDO = color * 0.3;
	EMISSION = (color + 0.12 * strength) * mix(1.5, 2.7, night) * flicker * strength;
}
