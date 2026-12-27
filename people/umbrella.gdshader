shader_type spatial;
render_mode cull_disabled, shadows_disabled; // The thin cloth would throw specks on itself.
// The cloth of an umbrella: light shines through it, and rain makes it shiny.
global uniform float wetness;

void fragment() {
	ALBEDO = COLOR.rgb;
	BACKLIGHT = COLOR.rgb * 0.6;
	ROUGHNESS = mix(0.75, 0.25, wetness);
	SPECULAR = mix(0.3, 0.5, wetness);
}
