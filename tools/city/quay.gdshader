shader_type spatial;
// Quay walls. Just above the river they are always wet, dark and a bit green.
global uniform float wetness;
uniform sampler2D picture : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D picture_n : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D bumps : filter_linear_mipmap, repeat_enable;
varying vec3 place;

void vertex() {
	place = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 shape = texture(picture_n, UV).rgb;
	float edge = texture(bumps, vec2(UV.x * 0.7, 0.3)).r * 0.6 + texture(bumps, UV * 3.0).r * 0.35;
	float tide = smoothstep(-0.75, -1.35, place.y - (edge - 0.45));
	vec3 color = texture(picture, UV).rgb * COLOR.rgb * mix(1.0, 0.65, wetness);
	color = mix(color, color * vec3(0.3, 0.36, 0.2) + vec3(0.004, 0.007, 0.001), tide);
	ALBEDO = color * mix(0.7, 1.15, edge * 1.4);
	ROUGHNESS = mix(mix(0.9, 0.5, wetness), 0.2, tide);
	SPECULAR = 0.4;
	vec3 side = normalize(cross(vec3(0.0, 1.0, 0.0), (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz));
	vec2 push = shape.xy * 2.0 - 1.0;
	NORMAL = normalize(NORMAL + (VIEW_MATRIX * vec4(side * push.x + vec3(0.0, push.y, 0.0), 0.0)).xyz * 0.9);
}
