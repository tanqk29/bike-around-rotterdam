shader_type spatial;
render_mode unshaded, blend_mul, depth_draw_never, shadows_disabled, fog_disabled;
// The soft dark spot under a car, a tree or a person. It makes them stand on the ground.
uniform float square = 0.0; // 0 = round, closer to 1 = a square with soft edges.
uniform float strength = 0.7;

void fragment() {
	vec2 side = max(abs(UV - 0.5) * 2.0 - square, 0.0) / (1.0 - square);
	float dark = smoothstep(1.0, 0.0, length(side)) * strength * smoothstep(110.0, 70.0, length(VERTEX));
	ALBEDO = vec3(1.0 - dark);
}
