// Moves the people of the crowd. "moves" is a picture made by tools/people/build_people.gd:
// every row is one moment, every three dots say where one bone is at that moment.
uniform bool crowd = false; // Off: a skeleton moves this person.
uniform sampler2D moves : filter_nearest, repeat_disable, hint_default_white;
uniform sampler2D color : source_color, filter_linear_mipmap_anisotropic;
global uniform float wetness;
varying flat float random;
varying float top; // How much a spot faces the rain.

const int WALK = 32; // Pictures of one full step.
const int STAND = 50; // Pictures of one standing move, ten per second.

mat4 bone_at(int bone, int row) {
	vec4 x = texelFetch(moves, ivec2(bone * 3, row), 0);
	vec4 y = texelFetch(moves, ivec2(bone * 3 + 1, row), 0);
	vec4 z = texelFetch(moves, ivec2(bone * 3 + 2, row), 0);
	return mat4(vec4(x.x, y.x, z.x, 0.0), vec4(x.y, y.y, z.y, 0.0), vec4(x.z, y.z, z.z, 0.0), vec4(x.w, y.w, z.w, 1.0));
}

// data = which part of a step (0 to 1, or -1 = standing), random number, which standing move, umbrella.
mat4 pose(vec4 data, vec4 bones, vec4 weights, float time) {
	bool wet_hand = data.a > 0.4;
	int first = wet_hand ? WALK : 0;
	int size = WALK;
	float at = data.r * float(WALK);
	if (data.r < 0.0) {
		first = WALK * 2 + STAND * (wet_hand ? 2 : int(data.b + 0.5));
		size = STAND;
		at = fract(time / 5.0 * (0.85 + data.g * 0.3) + data.g * 7.0) * float(STAND);
	}
	int now = int(at) % size;
	int next = (now + 1) % size;
	float between = fract(at);
	mat4 sum = mat4(0.0);
	weights /= weights.x + weights.y + weights.z + weights.w;
	for (int i = 0; i < 4; i++) {
		if (weights[i] > 0.01) {
			int bone = int(bones[i] * 255.0 + 0.5);
			sum += (bone_at(bone, first + now) * (1.0 - between) + bone_at(bone, first + next) * between) * weights[i];
		}
	}
	return sum;
}
