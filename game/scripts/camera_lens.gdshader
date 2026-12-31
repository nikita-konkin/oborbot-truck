shader_type spatial;
render_mode unshaded;

instance uniform float exposure = 0.0;
varying vec2 lens;

void vertex() {
	lens = vec2(abs(VERTEX.x) - 0.2, VERTEX.y - 4.55) / 0.124;
}

void fragment() {
	float radius = length(lens);
	float rim = smoothstep(0.7, 0.94, radius) * (1.0 - smoothstep(0.94, 1.0, radius));
	vec2 offset = lens - vec2(0.2, 0.26);
	float reflection = exp(-dot(offset, offset) * 55.0);
	vec3 glass = vec3(0.006, 0.025, 0.052) + vec3(0.035, 0.21, 0.32) * rim;
	ALBEDO = glass + reflection * vec3(0.44, 0.8, 1.0) + exposure * vec3(1.0, 0.91, 0.79);
}
