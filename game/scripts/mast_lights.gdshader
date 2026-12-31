shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled;

uniform float ground;
varying flat vec3 radiance;

void vertex() {
	vec3 center = MODEL_MATRIX[3].xyz;
	float distance_m = length(CAMERA_POSITION_WORLD - center);
	float pixel = 2.0 * distance_m / (VIEWPORT_SIZE.y * PROJECTION_MATRIX[1][1]);
	float height = center.y - ground;
	float beacon = step(143.0, height);
	float wave = pow(max(0.0, cos(TAU * (height / 144.0 - TIME / 5.0))), 9.0);
	float flash = pow(max(0.0, cos(TIME * PI)), 5.0);
	float gain = mix(0.32 + 2.0 * wave, 1.2 + 5.0 * flash, beacon);
	radiance = mix(vec3(0.16, 0.64, 1.0), vec3(1.0, 0.07, 0.018), beacon) * gain;
	radiance *= 1.0 - smoothstep(2300.0, 3200.0, distance_m);
	float span = mix(max(4.0, pixel * 4.0), max(13.0, pixel * 12.0), beacon);
	vec4 view = VIEW_MATRIX * vec4(center, 1.0);
	view.xy += VERTEX.xy * span;
	view.z += 0.38 + beacon * 0.42;
	POSITION = PROJECTION_MATRIX * view;
}

void fragment() {
	vec2 offset = UV * 2.0 - 1.0;
	float radius = dot(offset, offset);
	float falloff = exp(-radius * 6.0) * 0.23 + exp(-radius * 65.0) * 1.6;
	ALBEDO = radiance * falloff;
	ALPHA = 1.0 - smoothstep(0.72, 1.0, radius);
}
