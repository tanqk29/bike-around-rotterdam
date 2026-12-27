shader_type canvas_item;
// The round map in the corner. It turns, so the way you face is always up.
uniform sampler2D map : source_color, filter_linear, repeat_disable;
uniform vec2 map_size = vec2(1781.0, 2148.0); // In metres.
uniform vec2 here = vec2(0.0); // Metres from the top left corner of the map.
uniform float yaw = 0.0;
uniform float reach = 130.0; // Metres from the middle to the edge.
uniform vec4 amber : source_color = vec4(1.0, 0.72, 0.2, 1.0);

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	vec2 turned = vec2(cos(yaw) * p.x + sin(yaw) * p.y, -sin(yaw) * p.x + cos(yaw) * p.y);
	vec3 color = texture(map, (here + turned * reach) / map_size).rgb * 1.25;
	color = mix(color, amber.rgb, smoothstep(0.955, 0.97, r));
	COLOR = vec4(color, (1.0 - smoothstep(0.985, 1.0, r)) * 0.92);
}
