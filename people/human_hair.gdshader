shader_type spatial;
render_mode cull_disabled;
// Loose hair, eyelashes and fringes: only the painted dots of the picture exist.
#include "res://people/human.gdshaderinc"

void vertex() {
	random = 0.5;
	if (crowd) {
		mat4 m = pose(INSTANCE_CUSTOM, CUSTOM0, CUSTOM1, TIME);
		VERTEX = (m * vec4(VERTEX, 1.0)).xyz;
		NORMAL = normalize(mat3(m) * NORMAL);
	}
	top = 0.0;
}

void fragment() {
	vec4 spot = texture(color, UV);
	ALBEDO = spot.rgb * mix(1.0, 0.7, wetness);
	ALPHA = spot.a;
	ALPHA_SCISSOR_THRESHOLD = 0.42;
	ROUGHNESS = mix(0.85, 0.6, wetness);
	SPECULAR = 0.18;
	NORMAL = FRONT_FACING ? NORMAL : -NORMAL;
}
