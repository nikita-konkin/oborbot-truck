shader_type spatial;

// Local grain follows the component. Vertex alpha marks rolled edges.
uniform bool enamel;
varying vec3 local_position;
void vertex() {
	local_position = VERTEX;
}

float grain(vec3 p) {
	vec3 q = fract(floor(p) * vec3(0.1031, 0.1030, 0.0973));
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

void fragment() {
	float detail = 1.0 - smoothstep(0.001, 0.004, length(fwidth(local_position)));
	float fine = grain(local_position * 520.0) - 0.5;
	float edge = 1.0 - COLOR.a;
	float rub = grain(local_position * 107.0);
	vec3 paint = pow(COLOR.rgb, vec3(2.2));
	ALBEDO = paint * (1.0 + fine * detail * 0.26 + edge * 0.22);
	ROUGHNESS = (enamel ? 0.47 : 0.66) + fine * detail * 0.15;
	if (enamel) {
		float chips = smoothstep(0.69, 0.99, rub + fine * 0.32) * edge;
		ALBEDO = mix(ALBEDO, vec3(0.18,0.115,0.061), chips);
		METALLIC = 0.13 + chips * 0.45;
	}
}
