shader_type spatial;
render_mode unshaded, fog_disabled, blend_add, depth_draw_never, cull_disabled;

#include "res://scripts/surface.gdshaderinc"

uniform float gain = 1.0;
varying flat vec3 tint;
varying flat float lamp;
varying flat vec2 seed;

void vertex() {
	vec3 center = MODEL_MATRIX[3].xyz;
	vec2 line = center.xz - CAMERA_POSITION_WORLD.xz;
	float distance_m = length(line);
	vec2 side = vec2(-line.y, line.x) / max(distance_m, 0.01);
	float fade = smoothstep(450.0, 1430.0, distance_m) * (1.0 - smoothstep(8200.0, 10500.0, distance_m));
	tint = mix(vec3(1.0, 0.47, 0.14), vec3(0.76, 0.84, 1.0), INSTANCE_CUSTOM.b) * INSTANCE_CUSTOM.g * gain * fade;
	seed = center.xz * 0.01;
	lamp = INSTANCE_CUSTOM.a;
	float pixel = 2.0 * distance_m / (VIEWPORT_SIZE.y * PROJECTION_MATRIX[1][1]);
	vec2 size = mix(vec2(1.0, 0.37) * INSTANCE_CUSTOM.r, vec2(max(5.0, pixel * 3.2)), lamp);
	vec2 offset = VERTEX.xy * 2.0 * size * step(0.001, gain * fade);
	center.xz += side * offset.x;
	center.y += offset.y;
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(center, 1.0);
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = dot(p, p);
	if (lamp > 0.5) {
		ALBEDO = tint * (0.12 * exp(-6.0 * r) + exp(-28.0 * r));
	} else {
		float clouds = drift(seed + p * vec2(3.2, 1.8) + vec2(TIME * 0.007, 0.0));
		p.y *= mix(0.86, 1.23, clouds);
		float falloff = exp(-4.4 * dot(p, p)) * (1.0 - smoothstep(0.57, 1.0, r));
		ALBEDO = tint * falloff * (0.66 + clouds * 0.58);
	}
	ALPHA = 1.0;
}
