shader_type sky;
// The evening colours come from a photo of a real sunset; scripts/weather.gd does the rest.
uniform sampler2D evening : filter_linear, repeat_enable; // The sun is in the middle, the horizon at the bottom.
uniform float evening_light = 0.5;
uniform float dark = 0.0; // 0 = the evening photo, 1 = the night colours below.
uniform sampler2D clouds : filter_linear, repeat_enable;
uniform vec3 top : source_color = vec3(0.35, 0.32, 0.5);
uniform vec3 middle : source_color = vec3(0.7, 0.45, 0.5);
uniform vec3 horizon : source_color = vec3(0.95, 0.65, 0.45);
uniform vec3 sun_glow : source_color = vec3(1.0, 0.6, 0.25);
uniform vec3 cloud_color : source_color = vec3(1.0, 0.6, 0.5);
uniform vec3 sun_direction = vec3(-1.0, 0.15, 0.0);
uniform float cloud_amount = 0.6;

void sky() {
	float up = clamp(asin(clamp(EYEDIR.y, -1.0, 1.0)) / 1.5708, 0.0, 1.0);
	vec3 color = mix(horizon, middle, smoothstep(0.0, 0.2, up));
	color = mix(color, top, smoothstep(0.12, 0.65, up));
	float from_sun = (atan(EYEDIR.x, -EYEDIR.z) - atan(sun_direction.x, -sun_direction.z)) / 6.28318 + 0.5;
	color = mix(textureLod(evening, vec2(from_sun, clamp(1.0 - sqrt(up), 0.004, 0.996)), 0.0).rgb * evening_light, color, dark);
	vec2 cloud = textureLod(clouds, vec2(atan(EYEDIR.x, -EYEDIR.z) / 6.28318, clamp(1.0 - pow(up, 0.8), 0.004, 0.994)), 0.0).rg;
	float to_sun = max(dot(EYEDIR, normalize(sun_direction)), 0.0);
	vec3 lit = cloud_color * mix(0.65, 1.25, cloud.g) + sun_glow * pow(to_sun, 4.0) * 0.35;
	color = mix(color, lit, cloud.r * cloud_amount * smoothstep(0.02, 0.16, up));
	// A second, thin and stretched layer of clouds, high above the first one.
	vec2 flat_sky = EYEDIR.xz / (abs(EYEDIR.y) + 0.12);
	float veil = textureLod(clouds, flat_sky * vec2(0.05, 0.16) + 0.3, 0.0).r;
	color = mix(color, lit * 1.05, veil * veil * (1.0 - cloud.r) * 0.4 * cloud_amount * smoothstep(0.03, 0.3, up));
	color += sun_glow * pow(to_sun, 6.0) * 0.4;
	// The sun itself stays out of the mirror picture: puddles behind a house would show it too.
	if (!AT_CUBEMAP_PASS) color += sun_glow * (pow(to_sun, 60.0) * 0.7 + smoothstep(0.9994, 0.9997, to_sun) * 3.0);
	COLOR = color;
}
