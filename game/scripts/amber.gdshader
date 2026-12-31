shader_type spatial;

void fragment() {
	vec2 at = vec2(UV.x, 1.0 - UV.y);
	float glow = 1.0 - smoothstep(0.0, 0.86, length(vec2(mod(at.x + 0.85, 1.7) - 0.85, at.y - 2.26)));
	float curtain = 0.34 + 0.075 * cos(at.x * 36.0 + sin(at.y * 5.0));
	ALBEDO = vec3(0.04, 0.05, 0.065);
	ROUGHNESS = 0.18;
	EMISSION = vec3(1.0, 0.49, 0.18) * (curtain + glow * 1.1);
}
