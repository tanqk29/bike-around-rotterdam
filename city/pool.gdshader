shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, shadows_disabled, fog_disabled;
// A spot of lamp light on the street. Only for lamps far away: near you there are
// real lights (see scripts/street_lights.gd).
global uniform float night;
uniform bool always = false; // Small lamps have no real light, so they always need their spot.

void fragment() {
	float middle = 1.0 - clamp(length(UV - 0.5) * 2.0, 0.0, 1.0);
	float far = (always ? 1.0 : smoothstep(24.0, 48.0, length(VERTEX))) * smoothstep(240.0, 140.0, length(VERTEX));
	ALBEDO = vec3(1.0, 0.55, 0.22) * middle * middle * 0.32 * far * night;
}
