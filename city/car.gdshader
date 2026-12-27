shader_type spatial;
// Parked cars. Pure white parts get the paint of the car; lights, tyres and number
// plates keep their own colour. The see-through part (alpha) says which paint.
uniform vec3 paints[8] : source_color;
varying flat int number;

void vertex() {
	number = clamp(int(round(COLOR.a * 16.0)) - 1, 0, 7);
}

void fragment() {
	bool painted = min(COLOR.r, min(COLOR.g, COLOR.b)) > 0.97;
	ALBEDO = painted ? paints[number] : pow(COLOR.rgb, vec3(2.2));
	ROUGHNESS = painted ? 0.16 : 0.3;
	METALLIC = painted ? 0.15 : 0.0;
	SPECULAR = 0.6;
}
