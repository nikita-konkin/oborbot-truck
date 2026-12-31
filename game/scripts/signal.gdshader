shader_type spatial;

uniform vec3 lens : source_color;
uniform int phase;
instance uniform float offset = 0.0;

void fragment() {
	float clock = mod(TIME + offset, 18.0);
	int active = clock < 9.0 ? 0 : (clock < 16.0 ? 2 : 1);
	ALBEDO = lens * 0.075;
	EMISSION = active == phase ? lens * 1.5 : vec3(0.0);
}
