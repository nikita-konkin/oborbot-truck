shader_type spatial;
render_mode cull_disabled, depth_draw_never, shadows_disabled;
#include "res://scripts/surface.gdshaderinc"

void fragment() {
	vec2 gust = vec2(UV.x * 0.045 - TIME * 0.38, UV.y * 0.27);
	float snow = drift(gust) * 0.68 + drift(gust * vec2(0.43, 0.68) + TIME * 0.12) * 0.32;
	float veil = 1.0 - smoothstep(3.0, 9.0 + snow * 11.0, UV.y);
	ALBEDO = vec3(0.68, 0.8, 0.94);
	EMISSION = vec3(0.05, 0.082, 0.14);
	ALPHA = veil * smoothstep(0.05, 0.86, snow) * 0.75;
}
