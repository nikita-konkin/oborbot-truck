shader_type spatial;

uniform bool glazed;
uniform sampler2D masonry : source_color, filter_linear_mipmap;
varying vec2 pane;
varying vec3 ray;

void vertex() {
	vec3 side = cross(vec3(0.0, 1.0, 0.0), NORMAL);
	vec3 eye = (inverse(MODELVIEW_MATRIX) * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	vec3 path = VERTEX - eye;
	pane = vec2(dot(VERTEX, side), VERTEX.y);
	ray = vec3(dot(path, side), path.y, -dot(path, NORMAL));
}

void fragment() {
	vec2 slope = ray.xy / max(ray.z, 0.25);
	vec2 back = pane + slope * 6.0;
	vec2 frame = pane + slope * 2.0;
	vec2 grid = abs(fract(back / vec2(1.0, 0.85)) - 0.5);
	float clerestory = smoothstep(3.3, 3.5, back.y) * (1.0 - smoothstep(5.8, 6.0, back.y));
	float panes = 1.0 - smoothstep(0.42, 0.49, max(grid.x, grid.y));
	float post = abs(mod(frame.x, 6.0) - 3.0);
	float brace = abs(post - abs(frame.y - 3.0));
	float shade = smoothstep(0.12, 0.18, post) * smoothstep(0.05, 0.09, brace) * smoothstep(0.08, 0.13, abs(frame.y - 5.2));
	vec3 room = texture(masonry, back / 3.0).rgb * vec3(0.16, 0.23, 0.32);
	room += vec3(0.037, 0.064, 0.098) * clerestory * panes;
	ALBEDO = glazed ? vec3(0.045, 0.085, 0.12) * COLOR.rgb : vec3(0.01);
	EMISSION = room * mix(0.08, 1.0, shade) * (glazed ? 0.32 : 1.0);
	ROUGHNESS = glazed ? 0.22 : 0.95;
}
