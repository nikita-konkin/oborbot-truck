shader_type spatial;

uniform vec3 tint : source_color;
uniform bool tape;

void fragment() {
	ALBEDO = tint * COLOR.rgb;
	ROUGHNESS = tape ? 0.22 : 0.73;
}

void light() {
	float bounce = pow(max(dot(LIGHT, VIEW), 0.0), 40.0);
	float gain = LIGHT_IS_DIRECTIONAL ? 0.0 : bounce * (tape ? 5.0 : 1.2);
	DIFFUSE_LIGHT += LIGHT_COLOR * ATTENUATION * max(dot(NORMAL, LIGHT), 0.0) * (1.0 + gain) / PI;
}
