shader_type spatial;
// Fronts of buildings. One picture holds 4 x 4 windows; UV counts windows and floors.
// The vertex colour holds the building's tint, and its alpha says which picture to use.
uniform sampler2DArray fronts : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
varying flat float layer;
varying flat float street_row;
varying float height;

void vertex() {
	layer = round(COLOR.a * 255.0);
	street_row = floor(fract(sin(dot(COLOR.rgb, vec3(12.9, 78.2, 37.7))) * 4375.5) * 4.0);
	height = (MODEL_MATRIX * vec4(VERTEX, 1.0)).y;
}

void fragment() {
	vec2 at = vec2(UV.x / 4.0, -UV.y / 4.0);
	vec2 dx = dFdx(at);
	vec2 dy = dFdy(at);
	float picture = layer;
	if (mod(layer, 3.0) < 0.5 && UV.y < 1.0) { // Street level: doors, shops, garages.
		picture += 1.0;
		at.y = (street_row + 1.0 - clamp(UV.y, 0.004, 0.996)) / 4.0;
	}
	vec3 color = textureGrad(fronts, vec3(at, picture), dx, dy).rgb;
	float dirt = mix(0.66, 1.0, smoothstep(0.0, 2.2, height));
	ALBEDO = color * COLOR.rgb * dirt;
	ROUGHNESS = 0.85;
	SPECULAR = 0.25;
}
