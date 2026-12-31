shader_type spatial;

// Wheel-local coordinates keep the rim cover, seam and worn grips attached
// through steering and hand-over-hand animation, even on unwrapped GLBs.
uniform float rim_radius;
uniform vec3 thread_color : source_color;
uniform bool leather;
uniform bool hard_rim;
uniform bool tape;
uniform vec3 rim_color : source_color = vec3(0.11, 0.105, 0.10);
varying vec3 local;

void vertex() {
	local = VERTEX;
}

float grain(vec3 p) {
	vec3 q = fract(floor(p) * vec3(0.1031, 0.1030, 0.0973));
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

void fragment() {
	float radius = length(local.xz);
	float angle = atan(local.x, -local.z + 0.00001);
	float along = angle * rim_radius;
	float across = radius - rim_radius;
	float pixel = max(fwidth(radius), 0.0001);
	float detail = 1.0 - smoothstep(0.0015, 0.005, pixel);
	float pores = (grain(local * 590.0) - 0.5) * detail;
	vec3 hide = leather ? vec3(0.031, 0.033, 0.035) : vec3(0.019, 0.024, 0.029);
	float grips = smoothstep(0.65, 0.97, abs(local.x) / rim_radius);
	float wear = grips * (0.27 + 0.15 * grain(local * 220.0) + 0.23 * pores);
	vec3 rubbed = leather ? vec3(0.11, 0.099, 0.094) : vec3(0.083, 0.088, 0.091);
	vec3 base = mix(hide, rubbed, wear) * (1.0 + 0.34 * pores);

	// Saddle stitch along the inside edge and binding at the grip joints.
	float joint = abs(abs(angle) - 0.92) * rim_radius;
	float seam = abs(across + 0.006);
	float groove = 1.0 - smoothstep(0.001, 0.0026 + pixel, min(joint, seam));
	float dash = abs(fract((along + across * 0.35) / 0.007) - 0.5);
	float stitch = (1.0 - smoothstep(0.0002, 0.00085 + pixel * 0.55, seam))
			* (1.0 - smoothstep(0.20, 0.33, dash)) * detail;
	base *= 1.0 - 0.72 * groove;
	base = mix(base, thread_color, stitch * 0.43);
	if (!leather) {
		base = (hard_rim ? rim_color : hide) * (1.0 + pores * 0.28) + vec3(0.041 * wear);
	}
	if (tape && (angle < -0.67 || angle > 1.95)) {
		float wrap = fract(along / 0.015 + across * 14.0);
		base = vec3(0.014, 0.18, 0.32) * (0.65 + 0.35 * smoothstep(0.0, 0.15, wrap));
	}
	if (abs(across) < 0.026) {
		ALBEDO = base;
		ROUGHNESS = (hard_rim ? 0.38 : 0.64) - 0.23 * wear + 0.12 * pores;
	} else {
		ALBEDO = vec3(0.023, 0.022, 0.021) * (1.0 + 0.38 * pores);
		ROUGHNESS = 0.52;
	}
}
