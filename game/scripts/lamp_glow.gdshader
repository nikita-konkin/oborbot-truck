shader_type spatial;
render_mode blend_add, unshaded, shadows_disabled, depth_draw_never, fog_disabled;

uniform vec3 mount;
uniform vec3 end_point;
uniform vec3 tint : source_color;
uniform float energy;
uniform bool beacon = false;
uniform bool dedicated = false;
varying vec3 local_position;

void vertex() {
	local_position = VERTEX;
}

void fragment() {
	// Some GLB surfaces also contain mirrors, reflectors and licence plate details.
	vec3 p = vec3(abs(local_position.x), local_position.yz);
	vec3 strip = end_point - mount;
	float t = clamp(dot(p - mount, strip) / max(dot(strip, strip), 0.00001), 0.0, 1.0);
	float d = distance(p, mount + strip * t);
	float core = 1.0 - smoothstep(0.025, 0.135, d);
	float rim = 1.0 - smoothstep(0.15, 0.235, d);
	float intensity = 0.30 * rim + 0.70 * core;
	float power = beacon ? 5.0 * pow(max(0.0, cos(TIME * 10.0)), 4.0) : energy;
	ALBEDO = tint * power * (dedicated ? 0.64 + 0.36 * intensity : intensity);
}
