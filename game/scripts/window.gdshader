shader_type spatial;

#include "res://scripts/surface.gdshaderinc"

varying flat float light;

void vertex() {
	float pane = floor((UV.x + 0.1) / 4.0);
	UV.x -= pane * 4.0;
	light = hash(floor(MODEL_MATRIX[3].xz) + vec2(pane * 37.0, pane));
}

void fragment() {
	vec2 at = vec2(UV.x, 1.0 - UV.y);
	float fold = smoothstep(0.1, 0.22, at.x + 0.08 * sin(at.y * 3.0));
	float curtain = mix(0.15 + 0.10 * cos(at.x * 54.0), 0.48 + 0.14 * cos(at.x * 18.0), fold);
	float bulb = smoothstep(0.5, 0.0, distance(at, vec2(0.48, 0.85)));
	ALBEDO = vec3(0.024, 0.046, 0.075);
	ROUGHNESS = 0.18;
	EMISSION = step(0.37, light) * vec3(1.0, 0.38 + 0.26 * light, 0.16) * (curtain + bulb * 0.93);
}
