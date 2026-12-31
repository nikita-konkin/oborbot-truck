shader_type spatial;
render_mode unshaded, fog_disabled, blend_add, depth_draw_never, cull_disabled;

#include "res://scripts/clouds.gdshaderinc"

varying flat vec3 radiance;
varying flat float spread;

void vertex() {
	vec3 ray = mat3(MODEL_MATRIX) * VERTEX;
	vec4 clip = PROJECTION_MATRIX * vec4(mat3(VIEW_MATRIX) * ray, 0.0);
	POSITION = vec4(0.0, 0.0, -1.0, 1.0);
	radiance = vec3(0.0);
	spread = 0.0;
	if (clip.w > 0.0 && ray.y > 0.035 && all(lessThan(abs(clip.xy), vec2(clip.w * 1.04)))) {
		Air air = atmosphere(MODEL_MATRIX[3].xyz - CAMERA_POSITION_WORLD, ray);
		float brilliance = COLOR.a;
		float amplitude = 0.14 * exp2(6.7 * brilliance);
		float shimmer = 1.0 + 0.042 * (1.0 - smoothstep(0.06, 0.39, ray.y)) * sin(TIME * 2.7 + VERTEX.x * 537.0);
		float glare = 1.0 - smoothstep(0.14, 0.80, air.cover) * (1.0 - brilliance);
		radiance = COLOR.rgb * amplitude * gain * air.clear * glare * shimmer;
		float scale = max(0.95, pow(VIEWPORT_SIZE.y / 1080.0, 0.68));
		float radius = (5.0 + 4.4 * brilliance) * scale;
		spread = brilliance * brilliance;
		POSITION = vec4(clip.xy + UV * (2.0 * radius / VIEWPORT_SIZE) * clip.w, 0.0, clip.w);
	}
}

void fragment() {
	float r = dot(UV, UV);
	ALBEDO = radiance * (exp(-34.0 * r) + spread * 0.048 * exp(-4.8 * r));
	ALPHA = 1.0;
}
